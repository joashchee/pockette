# Pockette_Bench for Pyxel (docs/RUNTIMES.md, "The benchmark games"). Original, public domain (CC0).
# Runs by itself and quits: four phases of moving squares (0, 200, 1000, 3000), POCKETTE_BENCH_SECONDS each (default 5), and writes
# "pockette runtime bench 1" text to POCKETTE_BENCH_OUT when set, else pockette-bench.txt beside this file, and always to standard output.
# Pyxel paces itself at 60 frames a second, so "fps" is how close it keeps to that and "ft_ms" the time between frames.
import os
import platform
import sys
import time

import pyxel

PHASES = [0, 200, 1000, 3000]
SECS = float(os.environ.get("POCKETTE_BENCH_SECONDS") or 5)
W, H = 320, 240


def readfile(p):
    try:
        with open(p) as f:
            return f.read()
    except OSError:
        return None


def proc_fields():
    st = readfile("/proc/self/stat")
    return st.rsplit(") ", 1)[1].split() if st else None


def since_start():
    f, up = proc_fields(), readfile("/proc/uptime")
    if not f or not up:
        return None
    return float(up.split()[0]) - int(f[19]) / 100


def cpu_seconds():
    f = proc_fields()
    return (int(f[11]) + int(f[12])) / 100 if f else None


def rss_kb():
    s = readfile("/proc/self/status") or ""
    for line in s.splitlines():
        if line.startswith("VmRSS:"):
            return int(line.split()[1])
    return None


def pct(xs, p):
    return xs[max(0, min(len(xs) - 1, int(len(xs) * p + 0.999) - 1))] if xs else 0.0


class Bench:
    def __init__(self):
        pyxel.init(W, H, title="Pockette Bench", fps=60)
        self.results, self.first_frame = [], None
        self.start_phase(0)
        pyxel.run(self.update, self.draw)

    def start_phase(self, i):
        self.phase, self.frames, self.ft, self.last = i, 0, [], None
        self.objs = [[(k * 37) % (W - 8), (k * 53) % (H - 8), (k % 7) - 3 or 1, (k % 5) - 2 or 1, k % 15 + 1] for k in range(PHASES[i])]
        self.t0 = time.perf_counter()

    def finish_phase(self):
        secs = time.perf_counter() - self.t0
        ft = sorted(self.ft)
        late = sum(1 for d in ft if d > 1.5 / 60)
        self.results.append("phase objects=%d frames=%d seconds=%.2f fps=%.1f ft_ms p50=%.2f p95=%.2f p99=%.2f max=%.2f late=%d" % (
            PHASES[self.phase], self.frames, secs, self.frames / max(secs, 0.001), pct(ft, 0.5) * 1000, pct(ft, 0.95) * 1000,
            pct(ft, 0.99) * 1000, (ft[-1] if ft else 0) * 1000, late))

    def report(self, why):
        model = (readfile("/proc/device-tree/model") or "?").replace("\0", "")
        lines = ["# pockette runtime bench 1",
                 "runtime: Pyxel %s" % pyxel.VERSION,
                 "engine: Python %s" % platform.python_version(),
                 "game: Pockette_Bench (Pyxel)",
                 "os: %s %s" % (platform.system(), (readfile("/proc/version") or platform.release()).strip()),
                 "model: %s" % model,
                 "cpus: %s" % os.cpu_count(),
                 "renderer: Pyxel's own (SDL2)",
                 "screen: %dx%d" % (W, H),
                 "first_frame_s: %s" % ("%.2f" % self.first_frame if self.first_frame is not None else "?"),
                 "ended: %s" % why] + self.results + [
                 "rss_kb: %s" % rss_kb(), "cpu_s: %s" % cpu_seconds(), "end"]
        text = "\n".join(lines) + "\n"
        sys.stdout.write(text)
        sys.stdout.flush()
        out = os.environ.get("POCKETTE_BENCH_OUT") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "pockette-bench.txt")
        try:
            with open(out, "w") as f:
                f.write(text)
        except OSError as e:
            sys.stderr.write("pockette-bench: cannot write %s: %s\n" % (out, e))

    def update(self):
        now = time.perf_counter()
        if self.first_frame is None:
            self.first_frame = since_start() or -1
        if self.last is not None:
            self.ft.append(now - self.last)
        self.last = now
        self.frames += 1
        for o in self.objs:
            o[0] += o[2]
            o[1] += o[3]
            if o[0] < 0 or o[0] > W - 8:
                o[2] = -o[2]
            if o[1] < 10 or o[1] > H - 8:
                o[3] = -o[3]
        if pyxel.btnp(pyxel.KEY_ESCAPE):
            self.finish_phase()
            self.report("escape")
            pyxel.quit()
        if now - self.t0 >= SECS:
            self.finish_phase()
            if self.phase < len(PHASES) - 1:
                self.start_phase(self.phase + 1)
            else:
                self.report("done")
                pyxel.quit()

    def draw(self):
        pyxel.cls(1)
        for o in self.objs:
            pyxel.rect(o[0], o[1], 6, 6, o[4])
        pyxel.text(2, 2, "POCKETTE BENCH %d/%d  %d SQUARES" % (self.phase + 1, len(PHASES), PHASES[self.phase]), 7)


Bench()
