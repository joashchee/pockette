#!/usr/bin/env python3
"""guided-checks.py: the spike checks only a person can do, guided from the Mac over SSH, so the unit's (Chinese) menu is not needed.

Run it in a real Terminal (it asks you questions), not with the `!` prefix:
    PK_PASS=tree python3 tools/spike/guided-checks.py <ip> [user]

It reads the pad's events (evtest) while you press what it names, plays soft test tones through the unit's speaker (and again through the headphones)
and asks what you heard, optionally restarts the unit and times the way back, and writes ~/pk-spike-<ip>/guided-<time>.txt in the device-report grammar.
Standard library only. Written and parsed-tested on a Mac; never run against a real unit yet."""
import getpass, math, os, queue, re, shlex, struct, subprocess, sys, tempfile, threading, time, wave

BUTTONS = [("A", "key"), ("B", "key"), ("X", "key"), ("Y", "key"), ("L1 (left shoulder)", "key"), ("R1 (right shoulder)", "key"),
           ("L2 (left trigger)", "any"), ("R2 (right trigger)", "any"), ("Start", "key"), ("Select", "key"),
           ("D-pad up", "any"), ("D-pad down", "any"), ("D-pad left", "any"), ("D-pad right", "any"),
           ("left stick up", "abs"), ("left stick down", "abs"), ("left stick left", "abs"), ("left stick right", "abs"),
           ("right stick up", "abs"), ("right stick down", "abs"), ("right stick left", "abs"), ("right stick right", "abs"),
           ("left stick click (L3), if you have it", "key"), ("right stick click (R3), if you have it", "key"),
           ("volume up", "key@vol"), ("volume down", "key@vol")]


def parse_event(line):
    """One `evtest` line -> (type, code number, code name, value) or None."""
    m = re.search(r"type (\d+) \((EV_\w+)\), code (\d+) \((\w+)\), value (-?\d+)", line)
    return (m.group(2), int(m.group(3)), m.group(4), int(m.group(5))) if m else None


def parse_ranges(text):
    """The header of `evtest` -> {code name: (min, max)} for every ABS axis (Min and Max are on separate lines)."""
    out, cur, lo = {}, None, None
    for line in text.splitlines():
        m = re.match(r"\s*Event code \d+ \((ABS_\w+)\)", line)
        if m:
            cur, lo = m.group(1), None
            continue
        mn = re.match(r"\s*Min\s+(-?\d+)", line)
        mx = re.match(r"\s*Max\s+(-?\d+)", line)
        if cur and mn:
            lo = int(mn.group(1))
        if cur and mx and lo is not None:
            out[cur] = (lo, int(mx.group(1))); cur, lo = None, None
    return out


def parse_input_devices(text):
    """/proc/bus/input/devices -> {device name: event node} (first handler of the form eventN)."""
    out = {}
    for block in text.strip().split("\n\n"):
        name = re.search(r'N: Name="([^"]*)"', block)
        ev = re.search(r"\b(event\d+)\b", block)
        if name and ev:
            out[name.group(1)] = ev.group(1)
    return out


def classify(ev, ranges, kind):
    """Does this event count as a press for the wanted kind? Returns a short text or None."""
    typ, code, name, val = ev
    if typ == "EV_KEY" and val == 1 and kind in ("key", "any", "key@vol"):
        return f"{name} ({code})"
    if typ == "EV_ABS" and kind in ("abs", "any"):
        lo, hi = ranges.get(name, (-1, 1))
        span = max(abs(lo), abs(hi)) or 1
        if abs(val) >= 0.6 * span and val != 0:
            return f"{name} {'+' if val > 0 else '-'} (at {val} of {lo}..{hi})"
    return None


class Unit:
    def __init__(self, ip, user, pw):
        self.ip, self.user, self.pw = ip, user, pw
        self.ask = os.path.join(tempfile.gettempdir(), f"pk-askpass-{os.getpid()}")
        with open(self.ask, "w") as f:
            f.write('#!/bin/sh\necho "$PK_PW"\n')
        os.chmod(self.ask, 0o700)
        self.env = dict(os.environ, PK_PW=pw, SSH_ASKPASS=self.ask, SSH_ASKPASS_REQUIRE="force", DISPLAY=os.environ.get("DISPLAY", "none"))
        cp = os.path.join(tempfile.gettempdir(), f"pk-ssh-g{os.getpid()}")
        self.opts = ["-o", "ControlMaster=auto", "-o", f"ControlPath={cp}", "-o", "ControlPersist=600", "-o", "StrictHostKeyChecking=accept-new",
                     "-o", "PreferredAuthentications=password,keyboard-interactive", "-o", "PubkeyAuthentication=no", "-o", "NumberOfPasswordPrompts=1",
                     "-o", "UserKnownHostsFile=" + os.path.expanduser("~/.ssh/known_hosts_pockette"), "-o", "ConnectTimeout=8"]

    def cmd(self, remote, sudo=True):
        if sudo and self.user != "root":
            remote = f"printf '%s\\n' {shlex.quote(self.pw)} | sudo -S -p '' sh -c {shlex.quote(remote)}"
        return ["ssh", *self.opts, f"{self.user}@{self.ip}", remote]

    def run(self, remote, sudo=True, timeout=60, stdin=None):
        return subprocess.run(self.cmd(remote, sudo), env=self.env, capture_output=True, timeout=timeout, input=stdin)

    def stream(self, remote, sudo=True):
        return subprocess.Popen(self.cmd(remote, sudo), env=self.env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1)

    def close(self):
        subprocess.run(["ssh", *self.opts, "-O", "exit", f"{self.user}@{self.ip}"], env=self.env, capture_output=True)
        try: os.remove(self.ask)
        except OSError: pass


def tone_wav(notes, vol=0.12, rate=22050):
    """A WAV (bytes) of sine notes [(Hz, ms)], with a ramp in and out so there is no click."""
    f = tempfile.NamedTemporaryFile(suffix=".wav", delete=False); f.close()
    w = wave.open(f.name, "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate)
    for hz, ms in notes:
        n = int(rate * ms / 1000)
        for i in range(n):
            env = min(1.0, i / (0.02 * rate), (n - i) / (0.06 * rate))
            w.writeframes(struct.pack("<h", int(32767 * vol * env * math.sin(2 * math.pi * hz * i / rate))))
    w.close()
    data = open(f.name, "rb").read(); os.remove(f.name)
    return data


CUES = {"working": [(660, 150)], "done": [(523, 160), (784, 220)], "error": [(392, 180), (294, 260)] * 3}


class Report:
    def __init__(self):
        self.lines, self.n = [], {"PASS": 0, "FAIL": 0, "INFO": 0, "SKIP": 0}

    def add(self, status, key, value):
        self.lines.append(f"{status} {key}: {value}"); self.n[status] += 1; print(self.lines[-1])

    def sec(self, name):
        self.lines += ["", f"== {name} =="]

    def text(self, header):
        return "\n".join(header + self.lines + ["", f"PASS {self.n['PASS']}  FAIL {self.n['FAIL']}  INFO {self.n['INFO']}  SKIP {self.n['SKIP']}", "end"]) + "\n"


def ask(prompt, default=""):
    try:
        a = input(prompt).strip()
    except EOFError:
        a = ""
    return a or default


def main(argv):
    if len(argv) < 2:
        print(__doc__); return 2
    ip, user = argv[1], (argv[2] if len(argv) > 2 else "tree")
    only = set((argv[3] if len(argv) > 3 else "buttons,sound,timing,restart").split(","))   # e.g. python3 guided-checks.py <ip> tree sound
    pw = os.environ.get("PK_PASS") or getpass.getpass(f"password for {user}@{ip}: ")
    u = Unit(ip, user, pw)
    r = Report()
    if u.run("true", sudo=False).returncode != 0:
        print("cannot log in"); u.close(); return 1
    r.sec("input")
    devs = parse_input_devices(u.run("cat /proc/bus/input/devices", sudo=False).stdout.decode(errors="replace"))
    r.add("INFO", "input devices", "; ".join(f"{k}={v}" for k, v in devs.items()))
    pad = next((v for k, v in devs.items() if "gamepad" in k.lower()), None)
    vol = next((v for k, v in devs.items() if "vol" in k.lower()), None)
    streams = {}
    for label, node in (("pad", pad), ("vol", vol)):
        if not node or "buttons" not in only:
            continue
        q = queue.Queue(); p = u.stream(f"exec evtest /dev/input/{node}"); rng = {}
        head = []
        def pump(p=p, q=q, head=head, rng=rng):
            seen_events = False
            for l in p.stdout:
                if not seen_events and "Testing ..." in l:
                    rng.update(parse_ranges("".join(head))); seen_events = True; continue
                if not seen_events: head.append(l)
                else: q.put(l)
        threading.Thread(target=pump, daemon=True).start()
        streams[label] = (p, q, rng)
    time.sleep(2.0)   # let the headers arrive
    for lab, (_, _, rng) in streams.items():
        r.add("INFO", f"{lab} axis ranges", ", ".join(f"{k} {v[0]}..{v[1]}" for k, v in rng.items()) or "none found (stick tests would be unreliable)")
    if "buttons" not in only:
        r.add("SKIP", "buttons", "not asked for")
    elif not streams:
        r.add("SKIP", "buttons", "no gamepad found in /proc/bus/input/devices")
    else:
        print("\nEach control: the tool counts 3, 2, 1, then says NOW: press and release only that one, then wait for the next. 8 seconds each; wait to skip.\n")
        for name, kind in BUTTONS:
            label = "vol" if kind == "key@vol" else "pad"
            if label not in streams:
                r.add("SKIP", f"button {name}", "no such device"); continue
            p, q, ranges = streams[label]
            print(f"  next: {name} ... ", end="", flush=True)
            for n in (3, 2, 1):
                print(n, end=" ", flush=True); time.sleep(1.0)
            while not q.empty(): q.get_nowait()          # drop anything pressed while counting
            print("NOW", flush=True)
            got, end = None, time.time() + 8
            while time.time() < end and not got:
                try: ev = parse_event(q.get(timeout=0.5))
                except queue.Empty: continue
                got = ev and classify(ev, ranges, kind)
            if got: time.sleep(0.8)                       # let the key come up before the next one
            if got: r.add("PASS", f"button {name}", got)
            else: r.add("FAIL" if "if you have it" not in name else "SKIP", f"button {name}", "no press seen in 8 s")
        for p, _, _ in streams.values(): p.terminate()
    r.sec("sound")
    svc = os.environ.get("PK_STOP_SERVICE", "")     # a service that holds the sound card open (TreeOS: treeos-emulationstation.service); stopped for the test, started after
    if svc and "sound" in only:
        u.run(f"systemctl stop {shlex.quote(svc)}", timeout=30); time.sleep(2)
        r.add("INFO", "sound test", f"{svc} stopped for the test, started again afterwards")
    ok = u.run("command -v aplay", sudo=False).stdout.strip()
    if "sound" not in only:
        r.add("SKIP", "sound", "not asked for")
    elif not ok:
        r.add("SKIP", "sound", "aplay not on the unit")
    else:
        for route in ("speaker", "headphones (plug them in first; Enter to skip)"):
            if route != "speaker" and ask(f"\nPlug in headphones, then press Enter (or type s to skip): ").lower().startswith("s"):
                r.add("SKIP", "headphones", "skipped"); continue
            print(f"\nTurn the unit's volume LOW. Playing the three cues through the {route.split(' ')[0]} ...")
            for cue, notes in CUES.items():
                time.sleep(1.0); print(f"  {cue}"); pr = u.run("aplay -q -", sudo=False, timeout=30, stdin=tone_wav(notes))
                r.add("INFO" if pr.returncode == 0 else "FAIL", f"aplay {cue}", f"exit {pr.returncode} {pr.stderr.decode(errors='replace').strip()[:160]}")
            heard = ask("Did you hear all three (working, done, error)? y/n: ", "n")
            loud = ask("Level: too loud / ok / too quiet (l/o/q): ", "o")
            pop = ask("Any click or pop at the start or end of a tone? y/n: ", "n")
            tag = route.split(" ")[0]
            r.add("PASS" if heard.startswith("y") else "FAIL", f"{tag} cues heard", heard)
            r.add("INFO", f"{tag} level", {"l": "too loud", "q": "too quiet"}.get(loud[:1], "ok"))
            r.add("PASS" if pop.startswith("n") else "FAIL", f"{tag} no click or pop", pop)
    if svc and "sound" in only:
        u.run(f"systemctl start {shlex.quote(svc)}", timeout=30)
    r.sec("timing (stopwatch, from pressing the power button)")
    for key in (() if "timing" not in only else ("seconds to first text", "seconds to the logo", "seconds to the launcher")):
        v = ask(f"{key} (Enter to skip): ")
        r.add("INFO" if v else "SKIP", key, v or "not measured")
    r.sec("restart")
    if "restart" in only and ask("\nRestart the unit now to time the way back? y/N: ", "n").lower().startswith("y"):
        t0 = time.time(); u.run("reboot", timeout=15)
        print("waiting for SSH to go away and come back ...")
        down = False; back = None
        while time.time() - t0 < 240:
            ok = subprocess.run(["nc", "-z", "-w", "1", ip, "22"], capture_output=True).returncode == 0
            if not ok: down = True
            elif down: back = time.time() - t0; break
            time.sleep(1)
        r.add("INFO" if back else "FAIL", "warm restart: ssh answers again after (s)", f"{back:.0f}" if back else "not within 240 s (it may have stalled in the loader)")
        r.add("INFO", "warm restart: what the screen did", ask("Did it come back to the launcher by itself? y/n/stalled: ", "?"))
    else:
        r.add("SKIP", "warm restart", "not asked for")
    r.sec("notes")
    r.add("INFO", "anything odd", ask("Anything else odd (one line, Enter to skip): ") or "none")
    out = os.path.expanduser(f"~/pk-spike-{ip}"); os.makedirs(out, exist_ok=True)
    path = os.path.join(out, time.strftime("guided-%Y%m%d-%H%M%S.txt"))
    header = ["# pockette guided checks", "tool: guided-checks.py 0.1.0", f"made: {time.strftime('%Y-%m-%d %H:%M:%S')}", "for: Claude. Give this file to Claude in the Pockette repo.", ""]
    with open(path + ".tmp", "w") as f: f.write(r.text(header))
    os.replace(path + ".tmp", path)
    print(f"\nwrote {path}"); u.close(); return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
