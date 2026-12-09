/* pockette-padkeys: the R36S pad as a virtual keyboard, for a game that reads only keys (Ren'Py: PortMaster's build has its controller
 * module switched off, so no gamepad event reaches it). Reads the pad's evdev node and writes key events to /dev/uinput.
 *   pockette-padkeys [--pad /dev/input/eventN] [--out /dev/uinput | --raw FILE]
 * --raw writes the struct input_event records to a plain file instead (the test). It exits when the pad goes away or on SIGTERM.
 * Keys: A Enter, B Escape, X H (hide), Y Tab (skip on/off), L1 Page Up (roll back), R1 Left Ctrl (skip while held), Select Page Down,
 * Start Escape, D-pad and the left stick the arrows. The pad's codes are the stock kernel's (docs/RUNTIMES.md "The pad"). MIT. */
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/input.h>
#include <linux/uinput.h>
#include <poll.h>
#include <signal.h>
#include <sys/ioctl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static const struct { int pad, key; } MAP[] = {
	{ BTN_EAST, KEY_ENTER }, { BTN_SOUTH, KEY_ESC }, { BTN_NORTH, KEY_H }, { BTN_WEST, KEY_TAB },
	{ BTN_TL, KEY_PAGEUP }, { BTN_TR, KEY_LEFTCTRL }, { BTN_TRIGGER_HAPPY1, KEY_PAGEDOWN }, { BTN_TRIGGER_HAPPY2, KEY_ESC },
	{ BTN_DPAD_UP, KEY_UP }, { BTN_DPAD_DOWN, KEY_DOWN }, { BTN_DPAD_LEFT, KEY_LEFT }, { BTN_DPAD_RIGHT, KEY_RIGHT },
};
#define NMAP ((int)(sizeof MAP / sizeof MAP[0]))
#define ON 900   /* the stick's range is -1800..1800: a press past half, let go below a quarter */
#define OFF 450

static volatile sig_atomic_t stop;
static void onsig(int s) { (void)s; stop = 1; }

static int outfd = -1, raw;
static int held[KEY_MAX + 1];   /* how many pad inputs hold each key: Escape comes from B and Start */

static void emit(int type, int code, int value)
{
	struct input_event e;
	memset(&e, 0, sizeof e);
	e.type = (unsigned short)type; e.code = (unsigned short)code; e.value = value;
	if (write(outfd, &e, sizeof e) < 0) { /* the reader is gone: nothing to do */ }
}

static void key(int k, int down)
{
	if (down) { if (held[k]++ == 0) { emit(EV_KEY, k, 1); emit(EV_SYN, SYN_REPORT, 0); } }
	else if (held[k] > 0 && --held[k] == 0) { emit(EV_KEY, k, 0); emit(EV_SYN, SYN_REPORT, 0); }
}

static int find_pad(char *path, size_t n)
{
	DIR *d = opendir("/sys/class/input");
	struct dirent *e;
	if (!d) return -1;
	while ((e = readdir(d))) {
		char f[300], name[128] = "";
		FILE *fp;
		if (strncmp(e->d_name, "event", 5)) continue;
		snprintf(f, sizeof f, "/sys/class/input/%.100s/device/name", e->d_name);
		if ((fp = fopen(f, "r"))) { if (!fgets(name, sizeof name, fp)) name[0] = 0; fclose(fp); }
		if (strstr(name, "Gamepad") || strstr(name, "joypad")) { snprintf(path, n, "/dev/input/%.100s", e->d_name); closedir(d); return 0; }
	}
	closedir(d);
	return -1;
}

static int open_uinput(const char *dev)
{
	struct uinput_setup us;
	int fd = open(dev, O_WRONLY | O_NONBLOCK), i;
	if (fd < 0) return -1;
	if (ioctl(fd, UI_SET_EVBIT, EV_KEY) < 0 || ioctl(fd, UI_SET_EVBIT, EV_SYN) < 0) { close(fd); return -1; }
	for (i = 0; i < NMAP; i++) ioctl(fd, UI_SET_KEYBIT, MAP[i].key);
	memset(&us, 0, sizeof us);
	us.id.bustype = BUS_VIRTUAL; us.id.vendor = 0x1209; us.id.product = 0x0001; us.id.version = 1;
	snprintf(us.name, UINPUT_MAX_NAME_SIZE, "pockette-padkeys keyboard");
	if (ioctl(fd, UI_DEV_SETUP, &us) < 0 || ioctl(fd, UI_DEV_CREATE) < 0) { close(fd); return -1; }
	return fd;
}

int main(int argc, char **argv)
{
	char pad[200] = "", *out = "/dev/uinput", *rawfile = NULL;
	int fd, i, axis_dir[2] = { 0, 0 };   /* x, y: -1, 0, 1 */
	struct sigaction sa;

	for (i = 1; i < argc; i++) {
		if (!strcmp(argv[i], "--pad") && i + 1 < argc) snprintf(pad, sizeof pad, "%s", argv[++i]);
		else if (!strcmp(argv[i], "--out") && i + 1 < argc) out = argv[++i];
		else if (!strcmp(argv[i], "--raw") && i + 1 < argc) rawfile = argv[++i];
		else { fprintf(stderr, "usage: pockette-padkeys [--pad EVENT] [--out /dev/uinput | --raw FILE]\n"); return 2; }
	}
	memset(&sa, 0, sizeof sa); sa.sa_handler = onsig; sigaction(SIGTERM, &sa, NULL); sigaction(SIGINT, &sa, NULL);
	if (!pad[0] && find_pad(pad, sizeof pad) < 0) { fprintf(stderr, "pockette-padkeys: no pad found\n"); return 1; }
	fd = open(pad, O_RDONLY);
	if (fd < 0) { fprintf(stderr, "pockette-padkeys: cannot open %s: %s\n", pad, strerror(errno)); return 1; }
	if (rawfile) { raw = 1; outfd = open(rawfile, O_WRONLY | O_CREAT | O_TRUNC, 0644); }
	else outfd = open_uinput(out);
	if (outfd < 0) { fprintf(stderr, "pockette-padkeys: cannot make the keyboard (%s): %s\n", rawfile ? rawfile : out, strerror(errno)); return 1; }
	(void)raw;
	fprintf(stderr, "pockette-padkeys: %s as a keyboard\n", pad);

	while (!stop) {
		struct input_event ev[16];
		struct pollfd p = { fd, POLLIN, 0 };
		ssize_t n;
		int r = poll(&p, 1, 500), j;
		if (r < 0) { if (errno == EINTR) continue; break; }
		if (r == 0) continue;
		n = read(fd, ev, sizeof ev);
		if (n < 0) { if (errno == EINTR || errno == EAGAIN) continue; break; }   /* ENODEV: the pad is gone */
		if (n == 0) break;
		for (j = 0; j < (int)(n / (ssize_t)sizeof ev[0]); j++) {
			if (ev[j].type == EV_KEY && ev[j].value != 2) {
				for (i = 0; i < NMAP; i++) if (MAP[i].pad == ev[j].code) key(MAP[i].key, ev[j].value);
			} else if (ev[j].type == EV_ABS && (ev[j].code == ABS_X || ev[j].code == ABS_Y)) {
				int a = ev[j].code == ABS_X ? 0 : 1, v = ev[j].value, d = axis_dir[a];
				int kneg = a ? KEY_UP : KEY_LEFT, kpos = a ? KEY_DOWN : KEY_RIGHT, nd = d;
				if (v >= ON) nd = 1; else if (v <= -ON) nd = -1; else if (v > -OFF && v < OFF) nd = 0;
				if (nd != d) {
					if (d) key(d < 0 ? kneg : kpos, 0);
					if (nd) key(nd < 0 ? kneg : kpos, 1);
					axis_dir[a] = nd;
				}
			}
		}
	}
	for (i = 0; i <= KEY_MAX; i++) if (held[i]) { emit(EV_KEY, i, 0); emit(EV_SYN, SYN_REPORT, 0); held[i] = 0; }
	if (!rawfile) ioctl(outfd, UI_DEV_DESTROY);
	return 0;
}
