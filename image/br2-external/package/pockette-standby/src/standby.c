/* pockette-standby: automatic sleep (docs/STANDBY.md). When for N minutes nobody touched the unit, nothing sounded, the screen stood still and no
 * work was under way, it says so for 15 s and then runs `pockette-sleep auto`. N is the number in pockette/standby-minutes on BOOT (0 or "off": never;
 * no file: 10), read at every look, so a change in the menu counts at once.
 * It wakes once every 10 s and reads small files. Button presses wait in the kernel's own buffer until the next look; the sticks' stream of positions
 * is masked out and their position compared instead, so playing costs nothing here and a stick that rests off centre keeps nothing awake.
 * What it saw last is in /run/pockette/standby. MIT.
 * Tests: PK_ROOT is a copy of /; PK_STANDBY_LOOK_MS, PK_STANDBY_WARN_MS and PK_STANDBY_MINUTE_MS shorten the times. */
#include <ctype.h>
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <glob.h>
#include <linux/input.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#define DEFAULT_MIN 10
#define MAX_MIN 240
#define GPU_JOBS 12      /* a second: a picture is about two, so up to about 6 pictures a second (a blinking cursor, a pulsing battery) is a still screen */
#define MIDI_BYTES 5     /* a second: more than the "I am here" a keyboard sends by itself (3 a second) */
#define CARD_KB 100      /* a second, read and written: a copy, a download, an unpacking */
#define CPU_CORES 1.0    /* cores busy: a conversion, a check */
#define NDEV 32
#define NABS 8

static char root[200];
static volatile sig_atomic_t stop;
static void onsig(int s) { (void)s; stop = 1; }

static const char *P(const char *path)   /* the path under PK_ROOT; four at a time */
{
	static char b[4][512];
	static int n;
	n = (n + 1) & 3;
	snprintf(b[n], sizeof b[n], "%s%s", root, path);
	return b[n];
}
static long long now_ms(void)   /* this clock stands still while the unit sleeps */
{
	struct timespec t;
	clock_gettime(CLOCK_MONOTONIC, &t);
	return t.tv_sec * 1000LL + t.tv_nsec / 1000000;
}
static void nap_ms(long long ms)
{
	struct timespec t = { ms / 1000, (ms % 1000) * 1000000L };
	nanosleep(&t, NULL);
}
static long envl(const char *n, long d) { const char *v = getenv(n); return v && *v ? atol(v) : d; }
static int slurp(const char *path, char *b, size_t n)   /* a small file as a string; its length, 0 when there is none */
{
	int fd = open(path, O_RDONLY | O_CLOEXEC);
	size_t got = 0;
	ssize_t r;
	b[0] = 0;
	if (fd < 0) return 0;
	while (got < n - 1 && (r = read(fd, b + got, n - 1 - got)) > 0) got += (size_t)r;
	close(fd);
	b[got] = 0;
	return (int)got;
}

/* ---- the buttons, sticks, keys and mice ---- */
static struct dev { char name[24]; int fd, nabs; int code[NABS], range[NABS], at[NABS]; } devs[NDEV];

static void dev_open(const char *name)
{
	static const int axes[NABS] = { ABS_X, ABS_Y, ABS_Z, ABS_RX, ABS_RY, ABS_RZ, ABS_HAT0X, ABS_HAT0Y };
	struct dev *d = NULL;
	struct input_mask m;
	char path[64];
	int i;
	for (i = 0; i < NDEV; i++) {
		if (devs[i].fd >= 0 && !strcmp(devs[i].name, name)) return;
		if (devs[i].fd < 0 && !d) d = &devs[i];
	}
	if (!d) return;
	snprintf(path, sizeof path, "/dev/input/%.23s", name);
	d->fd = open(P(path), O_RDONLY | O_NONBLOCK | O_CLOEXEC);
	if (d->fd < 0) return;
	snprintf(d->name, sizeof d->name, "%.23s", name);
	memset(&m, 0, sizeof m);
	m.type = EV_ABS;   /* no codes: none of them is wanted */
	ioctl(d->fd, EVIOCSMASK, &m);
	d->nabs = 0;
	for (i = 0; i < NABS; i++) {
		struct input_absinfo a;
		if (ioctl(d->fd, EVIOCGABS(axes[i]), &a) < 0 || a.maximum <= a.minimum) continue;
		d->code[d->nabs] = axes[i]; d->range[d->nabs] = a.maximum - a.minimum; d->at[d->nabs++] = a.value;
	}
}
static int touched(void)
{
	struct dirent *e;
	DIR *dir = opendir(P("/dev/input"));
	int i, j, yes = 0;
	if (dir) { while ((e = readdir(dir))) if (!strncmp(e->d_name, "event", 5)) dev_open(e->d_name); closedir(dir); }
	for (i = 0; i < NDEV; i++) {
		struct dev *d = &devs[i];
		struct input_event ev[32];
		unsigned char keys[KEY_MAX / 8 + 1];
		ssize_t n;
		if (d->fd < 0) continue;
		while ((n = read(d->fd, ev, sizeof ev)) > 0)
			for (j = 0; j < (int)(n / (ssize_t)sizeof ev[0]); j++)
				if (ev[j].type != EV_SYN || ev[j].code == SYN_DROPPED) yes = 1;
		if (n < 0 && errno != EAGAIN && errno != EINTR) { close(d->fd); d->fd = -1; continue; }   /* unplugged */
		memset(keys, 0, sizeof keys);
		if (ioctl(d->fd, EVIOCGKEY(sizeof keys), keys) >= 0)   /* one held down sends nothing more by itself */
			for (j = 0; j < (int)sizeof keys; j++) if (keys[j]) yes = 1;
		for (j = 0; j < d->nabs; j++) {
			struct input_absinfo a;
			if (ioctl(d->fd, EVIOCGABS(d->code[j]), &a) < 0) continue;
			if (abs(a.value - d->at[j]) > d->range[j] / 10) { yes = 1; d->at[j] = a.value; }
		}
	}
	return yes;
}

/* ---- sound and MIDI ---- */
static int is_silent(const char *status)   /* the program that has the stream says that what it plays is silence (docs/APPS.md) */
{
	const char *o = strstr(status, "owner_pid");
	char path[64], b[2048], *t;
	int pid;
	if (!o || !(o = strchr(o, ':')) || (pid = atoi(o + 1)) <= 0) return 0;
	snprintf(path, sizeof path, "/proc/%d/status", pid);   /* the owner is a thread: its process is the Tgid */
	if (slurp(P(path), b, sizeof b) && (t = strstr(b, "Tgid:"))) pid = atoi(t + 5);
	snprintf(path, sizeof path, "/run/pockette/silent/%d", pid);
	return access(P(path), F_OK) == 0;
}
static int sounding(void)
{
	glob_t g;
	size_t i;
	int yes = 0;
	if (!glob(P("/proc/asound/card*/pcm*/sub*/status"), 0, NULL, &g)) {
		for (i = 0; i < g.gl_pathc && !yes; i++) {
			char b[600];
			slurp(g.gl_pathv[i], b, sizeof b);
			if ((strstr(b, "state: RUNNING") || strstr(b, "state: DRAINING")) && !is_silent(b)) yes = 1;
		}
		globfree(&g);
	}
	return yes;
}
static double midi_bytes(void)
{
	glob_t g;
	size_t i;
	double sum = 0;
	if (!glob(P("/proc/asound/card*/midi*"), 0, NULL, &g)) {
		for (i = 0; i < g.gl_pathc; i++) {
			char b[4096], *p = b;
			slurp(g.gl_pathv[i], b, sizeof b);
			while ((p = strstr(p, "x bytes"))) { p += 7; while (*p == ' ' || *p == ':') p++; sum += strtod(p, NULL); }
		}
		globfree(&g);
	}
	return sum;
}

/* ---- the screen (pictures the GPU drew), the cards, the processor: counts that only rise ---- */
static double gpu_jobs(void)
{
	static char b[32768];
	char *l = b, *e;
	double sum = 0;
	slurp(P("/proc/interrupts"), b, sizeof b);
	for (; l && *l; l = e ? e + 1 : NULL) {
		char *p;
		if ((e = strchr(l, '\n'))) *e = 0;
		if (!strstr(l, "panfrost-job") && !strstr(l, ".gpu")) continue;   /* Panfrost's, or Arm's own driver's three */
		if (!(p = strchr(l, ':'))) continue;
		for (p++;;) { char *q; double v = strtod(p, &q); if (q == p || (*q && !isspace((unsigned char)*q))) break; sum += v; p = q; }
	}
	return sum;
}
static double card_kb(void)
{
	glob_t g;
	size_t i;
	double sum = 0;
	if (!glob(P("/sys/block/mmcblk*/stat"), 0, NULL, &g)) {
		for (i = 0; i < g.gl_pathc; i++) {
			char b[300];
			double rd = 0, wr = 0;
			slurp(g.gl_pathv[i], b, sizeof b);
			if (sscanf(b, "%*s %*s %lf %*s %*s %*s %lf", &rd, &wr) == 2) sum += (rd + wr) / 2;
		}
		globfree(&g);
	}
	return sum;
}
static double cpu_busy_s(void)   /* seconds of processor time used, over all cores */
{
	char b[400];
	double u = 0, n = 0, s = 0, id, io, irq = 0, soft = 0;
	slurp(P("/proc/stat"), b, sizeof b);
	if (sscanf(b, "cpu %lf %lf %lf %lf %lf %lf %lf", &u, &n, &s, &id, &io, &irq, &soft) < 7) return 0;
	return (u + n + s + irq + soft) / (double)sysconf(_SC_CLK_TCK);
}

/* ---- a job or an app that asks: /run/pockette/stay-awake/<pid>, or its hold on the clock while it plays (docs/APPS.md) ---- */
static int asked(void)
{
	static const char *const dirs[] = { "/run/pockette/stay-awake", "/run/pockette/cpu-hold" };
	int i, yes = 0;
	for (i = 0; i < 2; i++) {
		DIR *d = opendir(P(dirs[i]));
		struct dirent *e;
		if (!d) continue;
		while ((e = readdir(d))) {
			char path[300];
			if (!isdigit((unsigned char)e->d_name[0])) continue;
			snprintf(path, sizeof path, "/proc/%.20s", e->d_name);
			if (!access(P(path), F_OK)) yes = 1;
			else if (i == 0) { snprintf(path, sizeof path, "%s/%.200s", dirs[i], e->d_name); unlink(P(path)); }   /* it ended without taking it away */
		}
		closedir(d);
	}
	return yes || !access(P("/run/loveos/mirror/on"), F_OK);   /* someone may be watching the screen mirror */
}

static int minutes(void)
{
	char b[32];
	int m;
	if (!slurp(P("/boot/pockette/standby-minutes"), b, sizeof b)) return DEFAULT_MIN;
	if (!strncmp(b, "off", 3)) return 0;
	if (!isdigit((unsigned char)b[0])) return DEFAULT_MIN;
	m = atoi(b);
	return m > MAX_MIN ? MAX_MIN : m;
}
static void say(const char *level, const char *text)   /* a message on the screen, through pockette-hotplug, the events' one writer */
{
	char b[200];
	int fd = open(P("/run/pockette/q"), O_WRONLY | O_NONBLOCK | O_CLOEXEC), n;
	if (fd < 0) return;
	n = snprintf(b, sizeof b, "%s|%s\n", level, text);
	if (write(fd, b, (size_t)n) < 0) { /* nobody shows it */ }
	close(fd);
}
static void note(const char *last, long long idle_ms, int min)
{
	FILE *f = fopen(P("/run/pockette/standby.tmp"), "w");
	if (!f) return;
	fprintf(f, "minutes=%d\nstill=%lld\nlast=%s\n", min, idle_ms / 1000, last);
	if (!fclose(f)) rename(P("/run/pockette/standby.tmp"), P("/run/pockette/standby"));
}

struct counts { double midi, gpu, card, cpu; long long at; };
static void count(struct counts *c) { c->midi = midi_bytes(); c->gpu = gpu_jobs(); c->card = card_kb(); c->cpu = cpu_busy_s(); c->at = now_ms(); }

/* what is going on, or NULL. While the message is up (`warned`) the screen does not count: drawing the message moves it. */
static const char *active(struct counts *was, int warned)
{
	struct counts c;
	double s;
	int t = touched();   /* always read, so that an old press is not found later */
	count(&c);
	s = (c.at - was->at) / 1000.0;
	if (s <= 0) s = 0.001;
	{
		double midi = (c.midi - was->midi) / s, gpu = (c.gpu - was->gpu) / s, card = (c.card - was->card) / s, cpu = (c.cpu - was->cpu) / s;
		*was = c;
		if (t) return "buttons";
		if (sounding()) return "sound";
		if (asked()) return "a job or an app that asked";
		if (midi > MIDI_BYTES) return "MIDI";
		if (warned) return NULL;
		if (gpu > GPU_JOBS) return "a moving screen";
		if (card > CARD_KB) return "a card in use";
		if (cpu > CPU_CORES) return "the processor at work";
	}
	return NULL;
}

int main(void)
{
	long look = envl("PK_STANDBY_LOOK_MS", 10000), warn = envl("PK_STANDBY_WARN_MS", 15000), minute = envl("PK_STANDBY_MINUTE_MS", 60000);
	const char *last = "the start", *r = getenv("PK_ROOT");
	struct sigaction sa;
	struct counts was;
	long long since;
	int i, warned = 0;
	char b[200];

	snprintf(root, sizeof root, "%s", r ? r : "");
	if (!slurp(P("/sys/power/state"), b, sizeof b) || !strstr(b, "mem")) { fprintf(stderr, "pockette-standby: this kernel cannot sleep\n"); return 2; }
	memset(&sa, 0, sizeof sa); sa.sa_handler = onsig; sigaction(SIGTERM, &sa, NULL); sigaction(SIGINT, &sa, NULL);
	signal(SIGPIPE, SIG_IGN);
	for (i = 0; i < NDEV; i++) devs[i].fd = -1;
	mkdir(P("/run/pockette/stay-awake"), 0755); mkdir(P("/run/pockette/silent"), 0755);
	touched(); count(&was); since = now_ms();

	while (!stop) {
		const char *a;
		long long idle, left;
		int min = minutes();
		nap_ms(warned ? (look < 1000 ? look : 1000) : look);
		if (stop) break;
		a = active(&was, warned);
		if (!access(P("/run/pockette/sleep-guard"), F_OK)) a = "the power key";   /* going to sleep or just awake, by hand */
		if (min <= 0) { since = now_ms(); warned = 0; note("off", 0, 0); continue; }
		if (a) { last = a; since = now_ms(); warned = 0; note(last, 0, min); continue; }
		idle = now_ms() - since; left = (long long)min * minute - idle;
		note(last, idle, min);
		if (left > 0) continue;
		if (!warned) {   /* the message comes after the time is up, so a press at the last moment is never too late */
			snprintf(b, sizeof b, "Sleeping in %ld seconds. Press any button to stay awake", warn / 1000);
			say("info", b); warned = 1; continue;
		}
		if (left > -warn) continue;
		printf("pockette-standby: nothing for %d min (last: %s): sleep\n", min, last); fflush(stdout);
		i = system("pockette-sleep auto");
		if (i != 0) {
			say("error", "Automatic sleep did not work: it is off until a restart. Press a key");
			printf("pockette-standby: pockette-sleep failed (%d): stopping\n", i);
			return 1;
		}
		touched(); count(&was); since = now_ms(); warned = 0; last = "waking";
	}
	return 0;
}
