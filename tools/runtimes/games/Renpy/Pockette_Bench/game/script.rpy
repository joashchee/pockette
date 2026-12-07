# Pockette_Bench for Ren'Py (docs/RUNTIMES.md, "The benchmark games"). Original, public domain (CC0).
# Runs by itself and quits: four phases of moving squares (0, 200, 1000, 3000), POCKETTE_BENCH_SECONDS each (default 5), drawn by a
# displayable that asks to be drawn again at once, so each render is a frame. Writes "pockette runtime bench 1" text to POCKETTE_BENCH_OUT
# when set, else pockette-bench.txt in the game's folder, and always to standard output.
init -1 python:
    config.name = "Pockette Bench"
    config.screen_width = 640
    config.screen_height = 480
    config.window_title = "Pockette Bench"
    config.rollback_enabled = False

init python:
    import os, sys, time, platform

    PB_PHASES = [0, 200, 1000, 3000]
    PB_SECS = float(os.environ.get("POCKETTE_BENCH_SECONDS") or 5)

    def pb_read(p):
        try:
            with open(p) as f:
                return f.read()
        except Exception:
            return None

    def pb_fields():
        st = pb_read("/proc/self/stat")
        return st.rsplit(") ", 1)[1].split() if st else None

    def pb_since_start():
        f, up = pb_fields(), pb_read("/proc/uptime")
        return float(up.split()[0]) - int(f[19]) / 100.0 if f and up else None

    def pb_pct(xs, p):
        return xs[max(0, min(len(xs) - 1, int(len(xs) * p + 0.999) - 1))] if xs else 0.0

    class PocketteBench(renpy.Displayable):
        def __init__(self, **kw):
            super(PocketteBench, self).__init__(**kw)
            self.results, self.first_frame, self.done = [], None, False
            self.square = Solid("#8c8")
            self.start(0)

        def start(self, i):
            self.phase, self.frames, self.ft, self.last = i, 0, [], None
            self.objs = [[(k * 37) % 620, (k * 53) % 460, ((k % 7) - 3 or 1) * 2.0, ((k % 5) - 2 or 1) * 2.0] for k in range(PB_PHASES[i])]
            self.t0 = time.time()

        def finish(self):
            secs = time.time() - self.t0
            ft = sorted(self.ft)
            late = sum(1 for d in ft if d > 1.5 / 60)
            self.results.append("phase objects=%d frames=%d seconds=%.2f fps=%.1f ft_ms p50=%.2f p95=%.2f p99=%.2f max=%.2f late=%d" % (
                PB_PHASES[self.phase], self.frames, secs, self.frames / max(secs, 0.001), pb_pct(ft, 0.5) * 1000, pb_pct(ft, 0.95) * 1000,
                pb_pct(ft, 0.99) * 1000, (ft[-1] if ft else 0) * 1000, late))

        def report(self, why):
            info = renpy.get_renderer_info() or {}
            st = pb_read("/proc/self/status") or ""
            rss = [l.split()[1] for l in st.splitlines() if l.startswith("VmRSS:")]
            f = pb_fields()
            lines = ["# pockette runtime bench 1",
                     "runtime: Ren'Py %s" % renpy.version_only,
                     "engine: Python %s" % platform.python_version(),
                     "game: Pockette_Bench (Ren'Py)",
                     "os: %s %s" % (platform.system(), (pb_read("/proc/version") or platform.release()).strip()),
                     "model: %s" % (pb_read("/proc/device-tree/model") or "?").replace("\0", ""),
                     "cpus: %s" % os.cpu_count(),
                     "renderer: %s" % ", ".join("%s=%s" % (k, info[k]) for k in sorted(info)),
                     "screen: %dx%d" % (config.screen_width, config.screen_height),
                     "first_frame_s: %s" % ("%.2f" % self.first_frame if self.first_frame is not None else "?"),
                     "ended: %s" % why] + self.results + [
                     "rss_kb: %s" % (rss[0] if rss else "?"),
                     "cpu_s: %s" % ((int(f[11]) + int(f[12])) / 100.0 if f else "?"), "end"]
            text = "\n".join(lines) + "\n"
            sys.stdout.write(text)
            sys.stdout.flush()
            out = os.environ.get("POCKETTE_BENCH_OUT") or os.path.join(config.basedir, "pockette-bench.txt")
            try:
                with open(out, "w") as fh:
                    fh.write(text)
            except Exception:
                pass

        def render(self, width, height, st, at):
            now = time.time()
            if self.first_frame is None:
                self.first_frame = pb_since_start() or -1
            if self.last is not None:
                self.ft.append(now - self.last)
            self.last = now
            self.frames += 1
            r = renpy.Render(width, height)
            sq = renpy.render(self.square, 10, 10, st, at)
            for o in self.objs:
                o[0] += o[2]
                o[1] += o[3]
                if o[0] < 0 or o[0] > 628:
                    o[2] = -o[2]
                if o[1] < 24 or o[1] > 468:
                    o[3] = -o[3]
                r.blit(sq, (int(o[0]), int(o[1])))
            if now - self.t0 >= PB_SECS and not self.done:
                self.finish()
                if self.phase < len(PB_PHASES) - 1:
                    self.start(self.phase + 1)
                else:
                    self.done = True
                    self.report("done")
                    renpy.quit()
            renpy.redraw(self, 0)
            return r

        def event(self, ev, x, y, st):
            import pygame_sdl2 as pygame
            if ev.type == pygame.KEYDOWN and ev.key == pygame.K_ESCAPE and not self.done:
                self.done = True
                self.finish()
                self.report("escape")
                renpy.quit()

screen pockette_bench():
    add PocketteBench()
    text "Pockette Bench" xpos 8 ypos 2 size 18

label start:
    scene black
    call screen pockette_bench
    return
