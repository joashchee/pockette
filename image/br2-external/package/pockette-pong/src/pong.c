/* pockette-pong: a small Pong that tests the pad and logs performance (docs/PONG.md). MIT, part of Pockette.
 *
 * Draws on the framebuffer (/dev/fb0, the kernel's DRM fbdev emulation) and reads the pad straight from evdev: no SDL, no GPU,
 * nothing the bare image does not already have. Under the court a diagram of the pad lights each control while it is held and keeps
 * it dimly lit once it has been seen, so a run doubles as the button test. Every second a row of figures (frame time, blit, late
 * frames, input latency, CPU, clock, temperature, battery draw) goes to the result file, then a summary with percentiles and the
 * list of controls never pressed.
 *
 * Tests feed it a fake framebuffer file and recorded input_event files on a simulated clock (--fake-fb, --replay; tests/test_pong.sh).
 * Left paddle: D-pad up/down or the left stick. Right paddle: X/B or the right stick; the computer plays it after 5 s without input.
 * Start + Select together quit. */
#define _GNU_SOURCE
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/fb.h>
#include <linux/input.h>
#include <linux/kd.h>
#include <math.h>
#include <signal.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#define HZ 60
#define PERIOD (1.0 / HZ)
static double period = PERIOD;   /* the frame period: the panel's when paced by vblank (77.378 Hz stated for the R36S), else 1/60 s */
#define NHIST 1000 /* 0.1 ms buckets: 0 to 100 ms, the last one is "100 ms or more" */

static const char *root = "";
static volatile sig_atomic_t quit_sig;
static int sim;           /* simulated clock (tests): frame N is at N/60 s and nothing sleeps */
static long frame_no;

static double mono(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }
static double t0_real;
static double now_s(void) { return sim ? frame_no * PERIOD : mono() - t0_real; }

static void die(const char *fmt, ...) {
  va_list a; va_start(a, fmt); fprintf(stderr, "pockette-pong: "); vfprintf(stderr, fmt, a); fprintf(stderr, "\n"); va_end(a); exit(1);
}
static void rootpath(char *out, size_t n, const char *p) { snprintf(out, n, "%s%s", root, p); }

/* ---- the controls ---------------------------------------------------------------------------------------------------------- */
enum { B_UP, B_DOWN, B_LEFT, B_RIGHT, B_A, B_B, B_X, B_Y, B_L1, B_R1, B_L2, B_R2, B_SELECT, B_START, B_MODE, B_L3, B_R3, B_VOLUP, B_VOLDN, NB };
static const struct { int code; const char *name; } BTN[NB] = {
  {BTN_DPAD_UP, "up"}, {BTN_DPAD_DOWN, "down"}, {BTN_DPAD_LEFT, "left"}, {BTN_DPAD_RIGHT, "right"},
  {BTN_EAST, "A"}, {BTN_SOUTH, "B"}, {BTN_NORTH, "X"}, {BTN_WEST, "Y"},
  {BTN_TL, "L1"}, {BTN_TR, "R1"}, {BTN_TL2, "L2"}, {BTN_TR2, "R2"},
  {BTN_TRIGGER_HAPPY1, "select"}, {BTN_TRIGGER_HAPPY2, "start"}, {BTN_TRIGGER_HAPPY5, "F"}, {BTN_TRIGGER_HAPPY3, "L3"}, {BTN_TRIGGER_HAPPY4, "R3"},
  {KEY_VOLUMEUP, "vol+"}, {KEY_VOLUMEDOWN, "vol-"},
};
static int held[NB], seen[NB];
static unsigned presses[NB];
static int other_keys[16], n_other_keys;   /* key codes the table does not know: logged, so a surprise mapping shows */

enum { AX_LX, AX_LY, AX_RX, AX_RY, NAX };
static struct { int code; const char *name; int min, max, flat, val, smin, smax, have; } AX[NAX] = {
  {ABS_X, "ABS_X", 0, 0, 0, 0, 0, 0, 0}, {ABS_Y, "ABS_Y", 0, 0, 0, 0, 0, 0, 0},
  {ABS_RX, "ABS_RX", 0, 0, 0, 0, 0, 0, 0}, {ABS_RY, "ABS_RY", 0, 0, 0, 0, 0, 0, 0},
};
static int other_abs[16], n_other_abs;

static float axis_norm(int i) {   /* -1..1 with the driver's flat (or 15 percent) as the dead zone */
  if (!AX[i].have || AX[i].max <= AX[i].min) return 0;
  float mid = (AX[i].min + AX[i].max) / 2.0f, half = (AX[i].max - AX[i].min) / 2.0f;
  float v = (AX[i].val - mid) / half;
  float dz = AX[i].flat > 0 ? AX[i].flat / half : 0.15f;
  if (dz < 0.15f) dz = 0.15f;
  if (fabsf(v) < dz) return 0;
  v = (v > 0 ? v - dz : v + dz) / (1 - dz);
  return v > 1 ? 1 : v < -1 ? -1 : v;
}

/* ---- input sources: live evdev nodes or recorded files ---------------------------------------------------------------------- */
struct src { int fd; int replay; int grabbed; int clock_ok; char node[96]; char name[96]; struct input_event pend; int has_pend; };
static struct src SRC[4];
static int nsrc;

static void add_live(const char *node, int grab) {
  if (nsrc == 4) return;
  int fd = open(node, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
  if (fd < 0) return;
  struct src *s = &SRC[nsrc++];
  memset(s, 0, sizeof *s);
  s->fd = fd;
  snprintf(s->node, sizeof s->node, "%s", node);
  if (ioctl(fd, EVIOCGNAME(sizeof s->name - 1), s->name) < 0) strcpy(s->name, "?");
  int clk = CLOCK_MONOTONIC;
  s->clock_ok = ioctl(fd, EVIOCSCLOCKID, &clk) == 0;
  /* the pad is ours while the game runs: the menu's own reader gets nothing, so no key queues up behind it */
  if (grab) s->grabbed = ioctl(fd, EVIOCGRAB, (void *)1) == 0;
  for (int i = 0; i < NAX; i++) {
    struct input_absinfo ai;
    if (ioctl(fd, EVIOCGABS(AX[i].code), &ai) == 0 && ai.maximum > ai.minimum && !AX[i].have) {
      AX[i].have = 1; AX[i].min = ai.minimum; AX[i].max = ai.maximum; AX[i].flat = ai.flat; AX[i].val = ai.value;
      AX[i].smin = AX[i].smax = ai.value;
    }
  }
}
static void add_replay(const char *path) {
  if (nsrc == 4) return;
  int fd = open(path, O_RDONLY | O_CLOEXEC);
  if (fd < 0) die("cannot open %s: %s", path, strerror(errno));
  struct src *s = &SRC[nsrc++];
  memset(s, 0, sizeof *s);
  s->fd = fd; s->replay = 1; s->clock_ok = 1;
  snprintf(s->node, sizeof s->node, "%s", path);
  strcpy(s->name, "replay");
  for (int i = 0; i < NAX; i++) if (!AX[i].have) { AX[i].have = 1; AX[i].min = -1800; AX[i].max = 1800; AX[i].flat = 0; }
}
static int name_match(const char *name, const char *a, const char *b) { return strcasestr(name, a) || (b && strcasestr(name, b)); }
static void find_devices(void) {   /* the pad (grabbed) and the volume keys (shared with pockette-hotplug, only watched) */
  char path[256];
  for (int pass = 0; pass < 2; pass++)
    for (int i = 0; i < 32; i++) {
      char rel[32]; snprintf(rel, sizeof rel, "/dev/input/event%d", i);
      rootpath(path, sizeof path, rel);
      int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
      if (fd < 0) continue;
      char name[96] = "";
      ioctl(fd, EVIOCGNAME(sizeof name - 1), name);
      close(fd);
      if (pass == 0 && name_match(name, "gamepad", "joypad")) add_live(path, 1);
      if (pass == 1 && name_match(name, "gpio-keys-vol", NULL)) add_live(path, 0);
    }
}

/* key latency: each press waits here until the frame that shows it is on the framebuffer */
static double lat_pending[64];
static int n_lat_pending;
static unsigned events_sec, events_total;

static void handle(const struct input_event *e) {
  double te = e->input_event_sec + e->input_event_usec / 1e6 - (sim ? 0 : t0_real);
  if (e->type == EV_KEY) {
    events_sec++; events_total++;
    int b = -1;
    for (int i = 0; i < NB; i++) if (BTN[i].code == e->code) { b = i; break; }
    if (b < 0) {
      int k; for (k = 0; k < n_other_keys && other_keys[k] != e->code; k++) {}
      if (k == n_other_keys && n_other_keys < 16) other_keys[n_other_keys++] = e->code;
      return;
    }
    if (e->value == 1) { held[b] = 1; seen[b] = 1; presses[b]++; if (n_lat_pending < 64) lat_pending[n_lat_pending++] = te; }
    else if (e->value == 0) held[b] = 0;
  } else if (e->type == EV_ABS) {
    events_sec++; events_total++;
    for (int i = 0; i < NAX; i++) if (AX[i].code == e->code) {
      AX[i].val = e->value;
      if (e->value < AX[i].smin) AX[i].smin = e->value;
      if (e->value > AX[i].smax) AX[i].smax = e->value;
      return;
    }
    int k; for (k = 0; k < n_other_abs && other_abs[k] != e->code; k++) {}
    if (k == n_other_abs && n_other_abs < 16) other_abs[n_other_abs++] = e->code;
  }
}
static void poll_input(double t) {
  for (int i = 0; i < nsrc; i++) {
    struct src *s = &SRC[i];
    if (s->fd < 0) continue;
    if (s->replay) {   /* recorded events carry their time from the start of the run */
      for (;;) {
        if (!s->has_pend) {
          if (read(s->fd, &s->pend, sizeof s->pend) != (ssize_t)sizeof s->pend) { close(s->fd); s->fd = -1; break; }
          s->has_pend = 1;
        }
        if (s->pend.input_event_sec + s->pend.input_event_usec / 1e6 > t + 1e-9) break;
        handle(&s->pend); s->has_pend = 0;
      }
      continue;
    }
    struct input_event ev[64];
    for (;;) {
      ssize_t n = read(s->fd, ev, sizeof ev);
      if (n <= 0) { if (n < 0 && errno == ENODEV) { close(s->fd); s->fd = -1; } break; }
      for (ssize_t k = 0; k < n / (ssize_t)sizeof ev[0]; k++) handle(&ev[k]);
    }
  }
}

/* ---- the framebuffer ------------------------------------------------------------------------------------------------------- */
static int fbfd = -1;
static struct fb_var_screeninfo vi;
static struct fb_fix_screeninfo fi;
static uint8_t *fbmem, *back;
static size_t fbsize;
static int W, H, BPP, LINE;
static int ttyfd = -1, tty_graphics;

static void console_text(void) { if (tty_graphics) { ioctl(ttyfd, KDSETMODE, KD_TEXT); tty_graphics = 0; } }
static void on_fatal(int sig) { console_text(); signal(sig, SIG_DFL); raise(sig); }
static void on_quit(int sig) { (void)sig; quit_sig = 1; }

static void open_fb(const char *path, const char *fake) {
  if (fake) {   /* WxHxBPP: a plain file stands for the framebuffer (tests) */
    int w, h, b;
    if (sscanf(fake, "%dx%dx%d", &w, &h, &b) != 3 || (b != 16 && b != 32) || w < 160 || h < 120) die("--fake-fb wants WxHx16 or WxHx32");
    memset(&vi, 0, sizeof vi); memset(&fi, 0, sizeof fi);
    vi.xres = vi.xres_virtual = w; vi.yres = vi.yres_virtual = h; vi.bits_per_pixel = b;
    if (b == 32) { vi.red.offset = 16; vi.green.offset = 8; vi.blue.offset = 0; vi.red.length = vi.green.length = vi.blue.length = 8; }
    else { vi.red.offset = 11; vi.red.length = 5; vi.green.offset = 5; vi.green.length = 6; vi.blue.offset = 0; vi.blue.length = 5; }
    fi.line_length = w * b / 8; strcpy(fi.id, "fake");
    fbsize = (size_t)fi.line_length * h;
    fbfd = open(path, O_RDWR | O_CREAT | O_TRUNC | O_CLOEXEC, 0644);
    if (fbfd < 0 || ftruncate(fbfd, fbsize) < 0) die("cannot make %s", path);
  } else {
    fbfd = open(path, O_RDWR | O_CLOEXEC);
    if (fbfd < 0) die("cannot open %s: %s", path, strerror(errno));
    if (ioctl(fbfd, FBIOGET_VSCREENINFO, &vi) < 0 || ioctl(fbfd, FBIOGET_FSCREENINFO, &fi) < 0) die("%s is not a framebuffer", path);
    if (vi.bits_per_pixel != 16 && vi.bits_per_pixel != 32) die("%u bits per pixel is not handled", vi.bits_per_pixel);
    fbsize = (size_t)fi.line_length * vi.yres;
  }
  W = vi.xres; H = vi.yres; BPP = vi.bits_per_pixel; LINE = fi.line_length;
  fbmem = mmap(NULL, fbsize, PROT_READ | PROT_WRITE, MAP_SHARED, fbfd, 0);
  if (fbmem == MAP_FAILED) die("cannot map the framebuffer: %s", strerror(errno));
  back = malloc(fbsize);
  if (!back) die("out of memory");
}
static uint32_t rgb(uint32_t c) {
  uint32_t r = c >> 16 & 255, g = c >> 8 & 255, b = c & 255;
  return (r >> (8 - vi.red.length)) << vi.red.offset | (g >> (8 - vi.green.length)) << vi.green.offset | (b >> (8 - vi.blue.length)) << vi.blue.offset;
}
static void rect(int x, int y, int w, int h, uint32_t col) {
  if (x < 0) { w += x; x = 0; }
  if (y < 0) { h += y; y = 0; }
  if (x + w > W) w = W - x;
  if (y + h > H) h = H - y;
  if (w <= 0 || h <= 0) return;
  for (int j = y; j < y + h; j++) {
    uint8_t *row = back + (size_t)j * LINE;
    if (BPP == 32) { uint32_t *p = (uint32_t *)row + x; for (int i = 0; i < w; i++) p[i] = col; }
    else { uint16_t *p = (uint16_t *)row + x; for (int i = 0; i < w; i++) p[i] = (uint16_t)col; }
  }
}
static void frame_rect(int x, int y, int w, int h, int t, uint32_t col) {
  rect(x, y, w, t, col); rect(x, y + h - t, w, t, col); rect(x, y, t, h, col); rect(x + w - t, y, t, h, col);
}
static void digit(int x, int y, int s, int d, uint32_t col) {   /* a seven-segment digit, s wide and 2s tall */
  static const uint8_t SEG[10] = {0x3f, 0x06, 0x5b, 0x4f, 0x66, 0x6d, 0x7d, 0x07, 0x7f, 0x6f};
  int t = s / 5 > 2 ? s / 5 : 2, m = SEG[d % 10];
  if (m & 1) rect(x, y, s, t, col);
  if (m & 2) rect(x + s - t, y, t, s, col);
  if (m & 4) rect(x + s - t, y + s, t, s, col);
  if (m & 8) rect(x, y + 2 * s - t, s, t, col);
  if (m & 16) rect(x, y + s, t, s, col);
  if (m & 32) rect(x, y, t, s, col);
  if (m & 64) rect(x, y + s - t / 2, s, t, col);
}
static void number(int x, int y, int s, int n, int right_align, uint32_t col) {
  n %= 100;
  int nd = n >= 10 ? 2 : 1, adv = s + s / 2, w = nd * adv - s / 2;
  if (right_align) x -= w;
  if (nd == 2) { digit(x, y, s, n / 10, col); x += adv; }
  digit(x, y, s, n % 10, col);
}

/* ---- the game -------------------------------------------------------------------------------------------------------------- */
static int CH;   /* court height; the pad diagram is under it */
static struct { float y; int ai; double last; } P[2];
static float PH, PW, BR, bx, by, vx, vy, speed0;
static int score[2];
static double serve_at;

static void serve(int toward, double t) {
  bx = W / 2.0f; by = CH / 2.0f;
  float a = ((frame_no * 7919) % 100 / 100.0f - 0.5f) * 0.9f;   /* a varied but repeatable angle */
  vx = speed0 * cosf(a) * (toward ? 1 : -1); vy = speed0 * sinf(a);
  serve_at = t + 1.0;
}
static void game_init(void) {
  CH = H * 72 / 100;
  PH = CH * 0.2f; PW = W / 64.0f; BR = W / 128.0f; speed0 = W * 0.55f;
  P[0].y = P[1].y = (CH - PH) / 2; P[1].ai = 1; P[1].last = -100;
  serve(1, 0);
}
static void move_paddle(int i, float dir, float dt) {
  P[i].y += dir * CH * 1.3f * dt;
  if (P[i].y < 2) P[i].y = 2;
  if (P[i].y > CH - PH - 2) P[i].y = CH - PH - 2;
}
static void update(double t, float dt) {
  float d0 = axis_norm(AX_LY);
  if (d0 == 0) d0 = (float)(held[B_DOWN] - held[B_UP]);
  move_paddle(0, d0, dt);
  float d1 = axis_norm(AX_RY);
  if (d1 == 0) d1 = (float)(held[B_B] - held[B_X]);
  if (d1 != 0) { P[1].last = t; P[1].ai = 0; } else if (t - P[1].last > 5) P[1].ai = 1;
  if (P[1].ai) {   /* the computer: follows the ball when it comes its way, a little slower than a person may */
    float target = vx > 0 ? by : CH / 2.0f, c = P[1].y + PH / 2;
    d1 = fabsf(target - c) < PH * 0.15f ? 0 : target > c ? 0.7f : -0.7f;
  }
  move_paddle(1, d1, dt);
  if (t < serve_at) return;
  bx += vx * dt; by += vy * dt;
  if (by - BR < 0) { by = BR; vy = fabsf(vy); }
  if (by + BR > CH) { by = CH - BR; vy = -fabsf(vy); }
  float lx = PW * 2, rx = W - PW * 3;
  for (int i = 0; i < 2; i++) {
    int hit = i == 0 ? (vx < 0 && bx - BR <= lx + PW && bx + BR >= lx) : (vx > 0 && bx + BR >= rx && bx - BR <= rx + PW);
    if (hit && by + BR >= P[i].y && by - BR <= P[i].y + PH) {
      float off = (by - (P[i].y + PH / 2)) / (PH / 2), sp = sqrtf(vx * vx + vy * vy) * 1.05f;
      if (sp > W * 1.6f) sp = W * 1.6f;
      vx = sp * cosf(off * 0.9f) * (i == 0 ? 1 : -1); vy = sp * sinf(off * 0.9f);
      bx = i == 0 ? lx + PW + BR : rx - BR;
    }
  }
  if (bx < -BR * 2) { score[1]++; serve(0, t); }
  if (bx > W + BR * 2) { score[0]++; serve(1, t); }
}

/* colours: a control never pressed, seen once, held now */
#define C_BG 0x101418
#define C_PANEL 0x181d24
#define C_LINE 0x3a4250
#define C_FG 0xe8eef5
#define C_BALL 0xffd23f
#define C_NEVER 0x3a3f47
#define C_SEEN 0x2e7d4f
#define C_HELD 0x40e0ff
static uint32_t c_bg, c_panel, c_line, c_fg, c_dim, c_ball, c_never, c_seen, c_held, c_dot;
static void colours(void) {
  c_bg = rgb(C_BG); c_panel = rgb(C_PANEL); c_line = rgb(C_LINE); c_fg = rgb(C_FG); c_dim = rgb(0x8a94a3); c_ball = rgb(C_BALL);
  c_never = rgb(C_NEVER); c_seen = rgb(C_SEEN); c_held = rgb(C_HELD); c_dot = rgb(0xffffff);
}
static uint32_t ctl(int b) { return held[b] ? c_held : seen[b] ? c_seen : c_never; }
static void stick(int cx, int cy, int s, int ax, int ay, int click) {
  frame_rect(cx - s / 2, cy - s / 2, s, s, s / 16 > 2 ? s / 16 : 2, ctl(click));
  int moved = AX[ax].have && AX[ay].have && (AX[ax].smax - AX[ax].smin > (AX[ax].max - AX[ax].min) / 4 || AX[ay].smax - AX[ay].smin > (AX[ay].max - AX[ay].min) / 4);
  float nx = 0, ny = 0;
  if (AX[ax].have && AX[ax].max > AX[ax].min) nx = (AX[ax].val - AX[ax].min) / (float)(AX[ax].max - AX[ax].min) * 2 - 1;
  if (AX[ay].have && AX[ay].max > AX[ay].min) ny = (AX[ay].val - AX[ay].min) / (float)(AX[ay].max - AX[ay].min) * 2 - 1;
  int d = s / 6, r = s / 2 - d;
  rect(cx + (int)(nx * r) - d / 2, cy + (int)(ny * r) - d / 2, d, d, moved ? c_dot : c_never);
}
static void cross(int cx, int cy, int k, int up, int right, int down, int left) {   /* four squares of side k around a centre */
  rect(cx - k / 2, cy - k * 3 / 2, k, k, ctl(up)); rect(cx + k / 2, cy - k / 2, k, k, ctl(right));
  rect(cx - k / 2, cy + k / 2, k, k, ctl(down)); rect(cx - k * 3 / 2, cy - k / 2, k, k, ctl(left));
}
static void render(void) {
  rect(0, 0, W, CH, c_bg);
  rect(0, 0, W, 2, c_line); rect(0, CH - 2, W, 2, c_line);
  for (int y = 8; y < CH - 8; y += CH / 16) rect(W / 2 - 1, y, 3, CH / 32, c_line);
  int s = CH / 14;
  number(W / 2 - s, s / 2, s, score[0], 1, c_fg);
  number(W / 2 + s, s / 2, s, score[1], 0, c_fg);
  rect((int)(PW * 2), (int)P[0].y, (int)PW, (int)PH, c_fg);
  rect((int)(W - PW * 3), (int)P[1].y, (int)PW, (int)PH, P[1].ai ? c_dim : c_fg);
  rect((int)(bx - BR), (int)(by - BR), (int)(BR * 2), (int)(BR * 2), c_ball);
  /* the pad, as seen from the front */
  rect(0, CH, W, H - CH, c_panel);
  int u = (H - CH) / 8, cy = CH + u * 9 / 2, k = u * 8 / 5, cx = W / 2;
  rect(u, CH + u / 2, 4 * u, u * 4 / 5, ctl(B_L2)); rect(u * 11 / 2, CH + u / 2, 4 * u, u * 4 / 5, ctl(B_L1));
  rect(W - u * 19 / 2, CH + u / 2, 4 * u, u * 4 / 5, ctl(B_R1)); rect(W - 5 * u, CH + u / 2, 4 * u, u * 4 / 5, ctl(B_R2));
  cross(4 * u, cy, k, B_UP, B_RIGHT, B_DOWN, B_LEFT);
  cross(W - 4 * u, cy, k, B_X, B_A, B_B, B_Y);
  stick(11 * u, cy, 5 * u, AX_LX, AX_LY, B_L3);
  stick(W - 11 * u, cy, 5 * u, AX_RX, AX_RY, B_R3);
  rect(cx - 4 * u, cy - u, u * 5 / 2, u, ctl(B_SELECT)); rect(cx - u * 5 / 4, cy - u, u * 5 / 2, u, ctl(B_MODE));
  rect(cx + u * 3 / 2, cy - u, u * 5 / 2, u, ctl(B_START));
  rect(cx - u * 11 / 4, cy + u, u * 5 / 2, u * 2 / 3, ctl(B_VOLDN)); rect(cx + u / 4, cy + u, u * 5 / 2, u * 2 / 3, ctl(B_VOLUP));
}

/* ---- the figures ----------------------------------------------------------------------------------------------------------- */
static unsigned hist_work[NHIST], hist_lat[NHIST], hist_int[NHIST];
static void hist_add(unsigned *h, double sec) { long b = lround(sec * 1e4); h[b < 0 ? 0 : b >= NHIST ? NHIST - 1 : b]++; }
static double hist_pct(const unsigned *h, double p) {
  unsigned long n = 0, c = 0; for (int i = 0; i < NHIST; i++) n += h[i];
  if (!n) return -1;
  for (int i = 0; i < NHIST; i++) { c += h[i]; if (c >= p * n) return i / 10.0; }
  return (NHIST - 1) / 10.0;
}
static FILE *out;
static char out_path[512];
static int read_long(const char *rel, long *v) {
  char p[256]; rootpath(p, sizeof p, rel);
  FILE *f = fopen(p, "r"); if (!f) return 0;
  int ok = fscanf(f, "%ld", v) == 1; fclose(f); return ok;
}
static char battery[320];
static void find_battery(void) {
  char p[256]; rootpath(p, sizeof p, "/sys/class/power_supply");
  DIR *d = opendir(p); struct dirent *e;
  if (!d) return;
  while ((e = readdir(d))) {
    if (e->d_name[0] == '.') continue;
    char t[600], ty[32] = ""; snprintf(t, sizeof t, "%s/%s/type", p, e->d_name);
    FILE *f = fopen(t, "r"); if (!f) continue;
    if (fscanf(f, "%31s", ty) == 1 && !strcmp(ty, "Battery")) snprintf(battery, sizeof battery, "/sys/class/power_supply/%s", e->d_name);
    fclose(f);
    if (battery[0]) break;
  }
  closedir(d);
}
static int sys_busy(double *pct) {   /* the whole system's busy share since the last call, from /proc/stat */
  static unsigned long long lb, lt;
  char p[256]; rootpath(p, sizeof p, "/proc/stat");
  FILE *f = fopen(p, "r"); if (!f) return 0;
  unsigned long long v[8] = {0};
  int n = fscanf(f, "cpu %llu %llu %llu %llu %llu %llu %llu %llu", &v[0], &v[1], &v[2], &v[3], &v[4], &v[5], &v[6], &v[7]);
  fclose(f);
  if (n < 5) return 0;
  unsigned long long tot = 0; for (int i = 0; i < 8; i++) tot += v[i];
  unsigned long long busy = tot - v[3] - v[4];
  int ok = lt && tot > lt;
  if (ok) *pct = 100.0 * (busy - lb) / (tot - lt);
  lb = busy; lt = tot; return ok;
}
static double cpu_self(void) { struct rusage r; getrusage(RUSAGE_SELF, &r); return r.ru_utime.tv_sec + r.ru_utime.tv_usec / 1e6 + r.ru_stime.tv_sec + r.ru_stime.tv_usec / 1e6; }

static struct { int frames, late; double work_sum, work_max, blit_sum, int_max, lat_sum, lat_max; int lat_n; } S;
static unsigned long late_total, lat_total;
static double cpu_last, wall_last, mw_sum; static int mw_n;
static void row(int sec) {
  char mhz[24] = "-", temp[24] = "-", mw[24] = "-", busy[24] = "-", lat[48] = "-\t-";
  long v, a;
  if (read_long("/sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq", &v)) snprintf(mhz, sizeof mhz, "%ld", v / 1000);
  if (read_long("/sys/class/thermal/thermal_zone0/temp", &v)) snprintf(temp, sizeof temp, "%.1f", v / 1000.0);
  if (battery[0]) {
    char pv[400], pa[400]; snprintf(pv, sizeof pv, "%s/voltage_now", battery); snprintf(pa, sizeof pa, "%s/current_now", battery);
    if (read_long(pv, &v) && read_long(pa, &a)) { double m = fabs((double)v * a) / 1e9; snprintf(mw, sizeof mw, "%.0f", m); mw_sum += m; mw_n++; }
  }
  double b; if (sys_busy(&b)) snprintf(busy, sizeof busy, "%.1f", b);
  double c = cpu_self(), w = mono(), cpu = w > wall_last ? 100 * (c - cpu_last) / (w - wall_last) : 0;
  cpu_last = c; wall_last = w;
  if (S.lat_n) snprintf(lat, sizeof lat, "%.1f\t%.1f", 1e3 * S.lat_sum / S.lat_n, 1e3 * S.lat_max);
  fprintf(out, "%d\t%d\t%d\t%.2f\t%.2f\t%.2f\t%.1f\t%u\t%d\t%s\t%.1f\t%s\t%s\t%s\t%s\n", sec, S.frames, S.late,
          S.frames ? 1e3 * S.work_sum / S.frames : 0, 1e3 * S.work_max, S.frames ? 1e3 * S.blit_sum / S.frames : 0, 1e3 * S.int_max,
          events_sec, S.lat_n, lat, cpu, busy, mhz, temp, mw);
  fflush(out);
  if (sec % 10 == 0) fsync(fileno(out));   /* a pulled battery loses at most ten seconds of rows */
  memset(&S, 0, sizeof S); events_sec = 0;
}
static void open_out(const char *dir) {
  char p[512];
  for (int n = 1; n < 10000; n++) {
    snprintf(p, sizeof p, "%s/pong-%d.txt", dir, n);
    if (access(p, F_OK) != 0) {
      out = fopen(p, "w");
      if (!out) die("cannot write %s: %s", p, strerror(errno));
      snprintf(out_path, sizeof out_path, "%s", p);
      char kr[128] = "?"; FILE *f = fopen("/proc/sys/kernel/osrelease", "r");
      if (f) { if (!fgets(kr, sizeof kr, f)) strcpy(kr, "?"); kr[strcspn(kr, "\n")] = 0; fclose(f); }
      fprintf(out, "# pockette pong %d, kernel %s\n", n, kr);
      return;
    }
  }
  die("no free result name in %s", dir);
}

/* ---- pacing: the panel's vblank when the driver gives one, a timer otherwise -------------------------------------------- */
static int use_vsync;
static void probe_vsync(void) {
  if (sim) return;
  unsigned z = 0;
  /* the first wait only lines up with a vblank (we start part way through a frame); the period is the median of the whole frames after it,
     so one interval stretched by the scheduler does not count */
  double d[9], t = 0;
  for (int i = 0; i <= 9; i++) {
    if (ioctl(fbfd, FBIO_WAITFORVSYNC, &z) < 0) return;
    double n = mono();
    if (i) {
      int j = i - 1;
      for (; j > 0 && d[j - 1] > n - t; j--) d[j] = d[j - 1];
      d[j] = n - t;
    }
    t = n;
  }
  double per = d[4];
  use_vsync = per > 0.008 && per < 0.034;
  if (use_vsync) period = per;   /* returned at once (a stub) or far too slowly: not a usable vblank */
  fprintf(out, "INFO pacing: %s (vblank probe %.2f ms a frame, %.2f Hz)\n", use_vsync ? "vblank (FBIO_WAITFORVSYNC)" : "timer, 60 Hz", per * 1e3,
          per > 0 ? 1 / per : 0);
}

static void usage(void) {
  fprintf(stderr, "usage: pockette-pong [--out DIR] [--fb DEV] [--seconds N] [--frames N] [--root DIR]\n"
                  "       tests: --fake-fb WxHxBPP --replay FILE [--replay FILE] --frames N [--snapshot FILE]\n");
  exit(2);
}

int main(int argc, char **argv) {
  const char *fbpath = NULL, *fake = NULL, *outdir = ".", *replay[4], *snapshot = NULL;
  int nreplay = 0; long max_frames = 0; double max_secs = 0;
  for (int i = 1; i < argc; i++) {
    const char *a = argv[i], *v = i + 1 < argc ? argv[i + 1] : NULL;
    if (!strcmp(a, "--out") && v) { outdir = v; i++; }
    else if (!strcmp(a, "--fb") && v) { fbpath = v; i++; }
    else if (!strcmp(a, "--fake-fb") && v) { fake = v; i++; }
    else if (!strcmp(a, "--replay") && v && nreplay < 4) { replay[nreplay++] = v; i++; }
    else if (!strcmp(a, "--frames") && v) { max_frames = atol(v); i++; }
    else if (!strcmp(a, "--seconds") && v) { max_secs = atof(v); i++; }
    else if (!strcmp(a, "--root") && v) { root = v; i++; }
    else if (!strcmp(a, "--snapshot") && v) { snapshot = v; i++; }
    else usage();
  }
  sim = nreplay > 0;
  if (fake && !fbpath) usage();
  if (sim && !max_frames && !max_secs) max_frames = 600;
  t0_real = mono();
  char fbdef[256]; rootpath(fbdef, sizeof fbdef, "/dev/fb0");
  open_fb(fbpath ? fbpath : fbdef, fake);
  open_out(outdir);
  if (sim) for (int i = 0; i < nreplay; i++) add_replay(replay[i]); else find_devices();
  find_battery();

  struct sigaction sa; memset(&sa, 0, sizeof sa); sa.sa_handler = on_quit;
  sigaction(SIGTERM, &sa, NULL); sigaction(SIGINT, &sa, NULL); sigaction(SIGHUP, &sa, NULL);
  signal(SIGSEGV, on_fatal); signal(SIGBUS, on_fatal); signal(SIGABRT, on_fatal);
  /* the console stops drawing its cursor and text over us; given back on every way out */
  if (!fake && isatty(0) && ioctl(0, KDSETMODE, KD_GRAPHICS) == 0) { ttyfd = 0; tty_graphics = 1; }

  fprintf(out, "INFO fb: %s, %dx%d, %d bpp, line %d bytes, virtual %ux%u, console %s\n", fi.id, W, H, BPP, LINE, vi.xres_virtual,
          vi.yres_virtual, tty_graphics ? "in graphics mode" : "left as it is");
  int have_pad = 0;
  for (int i = 0; i < nsrc; i++) {
    fprintf(out, "INFO input: %s (%s)%s%s\n", SRC[i].name, SRC[i].node, SRC[i].grabbed ? ", grabbed" : "",
            SRC[i].clock_ok ? "" : ", event times not on the monotonic clock: no latency");
    if (SRC[i].replay || name_match(SRC[i].name, "gamepad", "joypad")) have_pad = 1;
  }
  for (int i = 0; i < NAX; i++)
    if (AX[i].have) fprintf(out, "INFO axis %s: %d to %d, flat %d\n", AX[i].name, AX[i].min, AX[i].max, AX[i].flat);
  if (!have_pad) fprintf(out, "FAIL input: no device named like a gamepad or joypad\n");
  fprintf(out, "INFO battery: %s\n", battery[0] ? battery : "none found (no power figures)");
  probe_vsync();
  if (!use_vsync && !sim) fprintf(out, "INFO pacing: timer, 60 Hz\n");
  colours(); game_init();
  fprintf(out, "\n== per second ==\n"
               "sec\tframes\tlate\twork_ms\twork_max\tblit_ms\tgap_max\tevents\tpresses\tlat_ms\tlat_max\tcpu_pct\tsys_pct\tmhz\ttemp_c\tmw\n");
  cpu_last = cpu_self(); wall_last = mono();
  { double b; sys_busy(&b); }

  double next = mono(), last_present = -1, quit_held = -1;
  int last_sec = 0;
  long frames = 0;
  while (!quit_sig) {
    double t = now_s();
    if (max_frames && frames >= max_frames) break;
    if (max_secs && t >= max_secs) break;
    double w0 = mono();
    poll_input(t);
    if (held[B_START] && held[B_SELECT]) { if (quit_held < 0) quit_held = t; if (t - quit_held >= 0.5) break; } else quit_held = -1;
    update(t, (float)period);
    render();
    double w1 = mono();
    if (use_vsync) { unsigned z = 0; ioctl(fbfd, FBIO_WAITFORVSYNC, &z); }
    double b0 = mono();
    memcpy(fbmem, back, fbsize);
    double b1 = mono();
    double tp = sim ? t : now_s();
    for (int i = 0; i < n_lat_pending; i++) {
      double l = tp - lat_pending[i]; if (l < 0) l = 0;
      hist_add(hist_lat, l); S.lat_sum += l; S.lat_n++; lat_total++; if (l > S.lat_max) S.lat_max = l;
    }
    n_lat_pending = 0;
    double work = (w1 - w0) + (b1 - b0);
    S.frames++; S.work_sum += work; S.blit_sum += b1 - b0; if (work > S.work_max) S.work_max = work;
    hist_add(hist_work, work);
    if (last_present >= 0) {
      double gap = tp - last_present;
      hist_add(hist_int, gap);
      if (gap > S.int_max) S.int_max = gap;
      if (gap > period * 1.5) { S.late++; late_total++; }
    }
    last_present = tp;
    frames++; frame_no++;
    int sec = (int)now_s();
    if (sec > last_sec) { row(sec); last_sec = sec; }
    if (!sim && !use_vsync) {   /* sleep to the next 60 Hz tick; a long stall restarts the schedule rather than racing to catch up */
      next += period;
      double n = mono();
      if (next < n - period * 2) next = n;
      struct timespec ts = {(time_t)next, (long)((next - (time_t)next) * 1e9)};
      while (clock_nanosleep(CLOCK_MONOTONIC, TIMER_ABSTIME, &ts, NULL) == EINTR && !quit_sig) {}
    }
  }
  if (S.frames) row(last_sec + 1);

  double secs = now_s();
  struct rusage ru; getrusage(RUSAGE_SELF, &ru);
  fprintf(out, "\n== summary ==\n");
  fprintf(out, "INFO frames: %ld in %.1f s, %.1f a second (target %.1f)\n", frames, secs, secs > 0 ? frames / secs : 0, 1 / period);
  fprintf(out, "%s late frames: %lu (%.1f%%; a gap over %.1f ms)\n", late_total * 100 > (unsigned long)frames ? "WARN" : "INFO", late_total,
          frames ? 100.0 * late_total / frames : 0, period * 1.5e3);
  fprintf(out, "INFO frame work ms (input, game, draw, blit): p50 %.1f, p99 %.1f, max %.1f\n", hist_pct(hist_work, .5), hist_pct(hist_work, .99), hist_pct(hist_work, 1));
  if (hist_pct(hist_int, .5) >= 0)
    fprintf(out, "INFO frame gap ms: p50 %.1f, p99 %.1f, max %.1f\n", hist_pct(hist_int, .5), hist_pct(hist_int, .99), hist_pct(hist_int, 1));
  if (lat_total)
    fprintf(out, "INFO press to framebuffer ms: %lu presses, p50 %.1f, p99 %.1f, max %.1f (the panel's scan-out comes after this)\n", lat_total,
            hist_pct(hist_lat, .5), hist_pct(hist_lat, .99), hist_pct(hist_lat, 1));
  else fprintf(out, "INFO press to framebuffer ms: no presses measured\n");
  fprintf(out, "INFO input events: %u\n", events_total);
  if (mw_n) fprintf(out, "INFO battery draw: mean %.0f mW over %d readings\n", mw_sum / mw_n, mw_n);
  fprintf(out, "INFO peak memory: %ld kB\n", ru.ru_maxrss);
  fprintf(out, "INFO score: %d to %d\n", score[0], score[1]);
  char list[400] = "", miss[400] = "";
  int nseen = 0;
  for (int i = 0; i < NB; i++) {
    char one[40]; snprintf(one, sizeof one, "%s%s x%u", seen[i] ? (nseen ? ", " : "") : "", BTN[i].name, presses[i]);
    if (seen[i]) { strncat(list, one, sizeof list - strlen(list) - 1); nseen++; }
    else { if (miss[0]) strncat(miss, ", ", sizeof miss - strlen(miss) - 1); strncat(miss, BTN[i].name, sizeof miss - strlen(miss) - 1); }
  }
  fprintf(out, "%s controls pressed: %d of %d%s%s\n", nseen == NB ? "PASS" : "INFO", nseen, NB, nseen ? ": " : "", list);
  if (miss[0]) fprintf(out, "INFO controls never pressed: %s\n", miss);
  for (int i = 0; i < NAX; i++)
    if (AX[i].have) {
      int span = AX[i].max - AX[i].min, moved = AX[i].smax - AX[i].smin;
      fprintf(out, "%s axis %s: seen %d to %d of %d to %d (%d%% of the range)\n", moved * 10 >= span * 9 ? "PASS" : "INFO", AX[i].name,
              AX[i].smin, AX[i].smax, AX[i].min, AX[i].max, span ? 100 * moved / span : 0);
    }
  for (int i = 0; i < n_other_keys; i++) fprintf(out, "WARN unknown key code: %d\n", other_keys[i]);
  for (int i = 0; i < n_other_abs; i++) fprintf(out, "WARN unknown axis code: %d\n", other_abs[i]);
  fprintf(out, "end\n");
  fflush(out); fsync(fileno(out)); fclose(out);

  for (int i = 0; i < nsrc; i++) if (SRC[i].fd >= 0) { if (SRC[i].grabbed) ioctl(SRC[i].fd, EVIOCGRAB, (void *)0); close(SRC[i].fd); }
  if (snapshot) {   /* the last frame, raw, before the screen is blanked (tests) */
    FILE *f = fopen(snapshot, "wb");
    if (!f || fwrite(back, 1, fbsize, f) != fbsize) die("cannot write %s", snapshot);
    fclose(f);
  }
  memset(fbmem, 0, fbsize);
  console_text();
  printf("%s\n", out_path);
  return 0;
}
