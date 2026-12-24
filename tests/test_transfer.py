"""pockette-transfer (docs/FILE-TRANSFER.md): the real server in a subprocess on loopback, with two folders standing in for the cards.
Says nothing about a real R36S, its cards or its network."""
import http.client
import json
import os
import re
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import time
import unittest
import urllib.parse
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OV = ROOT / "image/br2-external/board/r36s/overlay"
SRC, PAGE = OV / "usr/bin/pockette-transfer", OV / "usr/share/pockette/transfer/page.html"


def wait_for(what, seconds=5):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        got = what()
        if got:
            return got
        time.sleep(0.02)
    return what()


class Base(unittest.TestCase):
    FS = "exfat"

    def setUp(self):
        self.w = Path(tempfile.mkdtemp(prefix="pk-xfer."))
        self.addCleanup(shutil.rmtree, self.w, True)
        self.games, self.data, self.dir = self.w / "roms", self.w / "roms2", self.w / "run"
        for d in (self.games, self.data):
            d.mkdir()
        (self.w / "mounts").write_text("/dev/a %s %s rw 0 0\n/dev/b %s exfat rw 0 0\n" % (self.games, self.FS, self.data))
        (self.w / "secret.txt").write_text("not on a card")
        self.prepare()
        self.env = dict(os.environ, PK_TRANSFER_DIR=str(self.dir), PK_TRANSFER_PAGE=str(PAGE), PK_ROMS=str(self.games), PK_ROMS2=str(self.data),
                        PK_MOUNTS=str(self.w / "mounts"))
        self.p = subprocess.Popen([sys.executable, str(SRC), "serve", "--bind", "127.0.0.1", "--loopback", "--port", "0"], env=self.env,
                                  stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        self.addCleanup(self.stop)
        self.url = self.p.stdout.readline().strip()
        self.assertTrue(self.url.startswith("http://127.0.0.1:"), self.url or self.p.stderr.read() if self.p.poll() else self.url)
        self.port = int(self.url.rsplit(":", 1)[1])
        self.pin, self.cookie = self.info()["pin"], None

    def prepare(self):
        pass

    def stop(self):
        if self.p.poll() is None:
            self.p.terminate()
        self.p.wait(10)
        self.p.stdout.close()
        self.p.stderr.close()

    def info(self):
        try:
            return dict(l.split("=", 1) for l in (self.dir / "info").read_text().splitlines())
        except OSError:
            return {}

    def req(self, method, path, body=None, headers=None, plain=False):
        c = http.client.HTTPConnection("127.0.0.1", self.port, timeout=10)
        h = {} if plain else {"X-Pockette": "1"}
        if self.cookie and not plain:
            h["Cookie"] = self.cookie
        h.update(headers or {})
        c.request(method, path, body if body is None or isinstance(body, bytes) else json.dumps(body), h)
        r = c.getresponse()
        raw = r.read()
        c.close()
        self.head = r
        try:
            return r.status, json.loads(raw)
        except ValueError:
            return r.status, raw

    def login(self):
        s, _ = self.req("POST", "/api/login", {"pin": self.pin})
        self.assertEqual(s, 200)
        self.cookie = self.head.getheader("Set-Cookie").split(";")[0]

    def q(self, path, card="games", **more):
        return urllib.parse.urlencode(dict({"card": card, "path": path}, **more))

    def put(self, path, body, card="games", **more):
        return self.req("PUT", "/api/file?" + self.q(path, card, **more), body)

    def names(self, path="", card="games"):
        s, d = self.req("GET", "/api/list?" + self.q(path, card))
        self.assertEqual(s, 200, d)
        return [i["name"] for i in d["items"]]


class Door(Base):
    def test_nothing_without_the_pin(self):
        for method, path in (("GET", "/api/cards"), ("GET", "/api/list?card=games&path="), ("GET", "/api/file?card=games&path=x"),
                             ("DELETE", "/api/file?card=games&path=x"), ("POST", "/api/folder"), ("POST", "/api/plan")):
            self.assertEqual(self.req(method, path, {} if method == "POST" else None)[0], 401, path)
        self.assertEqual(self.put("x", b"abc")[0], 401)
        self.assertEqual(list(self.games.iterdir()), [])
        self.cookie = "pk=wrong"
        self.assertEqual(self.req("GET", "/api/cards")[0], 401)

    def test_the_pin_signs_in_and_the_cookie_is_guarded(self):
        self.assertRegex(self.pin, r"^\d{6}$")
        self.login()
        c = self.head.getheader("Set-Cookie")
        self.assertIn("HttpOnly", c)
        self.assertIn("SameSite=Strict", c)
        s, d = self.req("GET", "/api/cards")
        self.assertEqual((s, [x["label"] for x in d["cards"]]), (200, ["Games card", "Data card"]))
        self.assertEqual(wait_for(lambda: self.info().get("signed_in") == "1"), True)

    def test_wrong_pins_lock_everyone_out_for_a_while(self):
        bad = "%06d" % ((int(self.pin) + 1) % 10 ** 6)
        self.assertEqual([self.req("POST", "/api/login", {"pin": bad})[0] for _ in range(5)], [403] * 5)
        self.assertEqual(self.req("POST", "/api/login", {"pin": self.pin})[0], 429, "the right PIN waits too")

    def test_another_site_gets_nowhere(self):
        self.login()
        self.assertEqual(self.req("GET", "/api/cards", headers={"Host": "evil.example"})[0], 421)
        self.assertEqual(self.req("POST", "/api/folder", {"card": "games", "path": "x"}, {"Cookie": self.cookie}, plain=True)[0], 403)
        self.assertEqual(self.req("POST", "/api/login", {"pin": self.pin}, plain=True)[0], 403)
        self.assertEqual(list(self.games.iterdir()), [])

    def test_the_page_and_what_may_run_in_it(self):
        s, body = self.req("GET", "/")
        self.assertEqual((s, body), (200, PAGE.read_bytes()))
        policy = self.head.getheader("Content-Security-Policy")
        self.assertRegex(policy, r"script-src 'sha256-[^']+'; style-src 'sha256-[^']+'")
        self.assertNotIn("unsafe", policy)
        self.assertNotIn(b"style=", body)
        self.assertNotRegex(body, rb"https?://")

    def test_the_state_is_private_and_goes_away(self):
        self.assertEqual((self.dir / "info").stat().st_mode & 0o777, 0o600)
        self.stop()
        self.assertEqual(list(self.dir.iterdir()), [])


class Paths(Base):
    def prepare(self):
        (self.games / "out").symlink_to(self.w)
        (self.games / "leak.txt").symlink_to(self.w / "secret.txt")
        (self.games / "real").mkdir()

    def test_no_way_out_of_the_card(self):
        self.login()
        for path in ("../secret.txt", "real/../../secret.txt", "out/secret.txt", "leak.txt", "./../secret.txt", "a\0b", ".pockette-part/x"):
            s, d = self.req("GET", "/api/file?" + self.q(path))
            self.assertIn(s, (400, 404, 409), path)
            self.assertNotIn(b"not on a card", d if isinstance(d, bytes) else json.dumps(d).encode())
            self.assertIn(self.put(path, b"evil", replace="1")[0], (400, 404, 409), path)
            self.assertIn(self.req("DELETE", "/api/file?" + self.q(path if path != "leak.txt" else "out/secret.txt"))[0], (400, 404, 409), path)
        self.assertEqual((self.w / "secret.txt").read_text(), "not on a card")
        self.assertEqual(self.names(), ["real"], "links are not shown")
        self.assertEqual(self.req("GET", "/api/list?" + self.q("", "nope"))[0], 410)
        self.assertEqual(self.req("GET", "/etc/passwd")[0], 404)
        self.assertEqual(self.req("GET", "/api/__init__")[0], 404)

    def test_names_a_card_cannot_hold(self):
        self.login()
        for name in ('a:b', 'a?b', 'a"b', "a|b", "end.", "end ", "tab\tx", "x" * 256):
            self.assertEqual(self.put(name, b"1")[0], 400, name)
        self.assertEqual(self.put("Ünï ♫ 音.txt", b"1")[0], 200)
        self.assertIn("Ünï ♫ 音.txt", self.names())


class Files(Base):
    def prepare(self):
        (self.games / ".pockette-part").mkdir()
        (self.games / ".pockette-part" / ("0" * 16 + ".part")).write_text("left by a power cut")
        (self.games / "._junk").write_text("x")
        (self.games / ".DS_Store").write_text("x")

    def test_an_earlier_run_is_swept_and_junk_is_not_shown(self):
        self.assertFalse((self.games / ".pockette-part").exists())
        self.login()
        self.assertEqual(self.names(), [])
        self.assertTrue((self.games / "._junk").exists(), "the person's files are not touched")

    def test_up_and_down_again(self):
        self.login()
        body = os.urandom(3 * 1024 * 1024 + 17)
        self.assertEqual(self.put("music/a b/tune.mod", body, time="1700000000")[0], 200)
        f = self.games / "music/a b/tune.mod"
        self.assertEqual((f.read_bytes() == body, int(f.stat().st_mtime)), (True, 1700000000))
        self.assertEqual(self.names("music"), ["a b"])
        s, d = self.req("GET", "/api/file?" + self.q("music/a b/tune.mod"))
        self.assertEqual((s, d == body), (200, True))
        self.assertIn("attachment", self.head.getheader("Content-Disposition"))
        self.assertEqual(self.head.getheader("X-Content-Type-Options"), "nosniff")
        self.assertEqual(self.put("empty.txt", b"", card="data")[0], 200)
        self.assertEqual((self.data / "empty.txt").read_bytes(), b"")
        self.assertFalse((self.games / ".pockette-part").exists())
        self.assertTrue(wait_for(lambda: self.info().get("files") == "3" and self.info().get("active") == "0"), self.info())

    def test_nothing_is_replaced_unasked(self):
        self.login()
        (self.games / "save.dat").write_text("old")
        (self.games / "dir").mkdir()
        self.assertEqual(self.req("POST", "/api/plan", {"card": "games", "path": "save.dat", "size": 3})[1]["code"], "exists")
        s, d = self.put("save.dat", b"new")
        self.assertEqual((s, d["code"], (self.games / "save.dat").read_text()), (409, "exists", "old"))
        self.assertEqual(self.put("dir", b"new", replace="1")[0], 409)
        self.assertEqual(self.put("save.dat/x", b"new", replace="1")[0], 409)
        self.assertEqual(self.put("save.dat", b"new", replace="1")[0], 200)
        self.assertEqual((self.games / "save.dat").read_text(), "new")

    def half(self, name, replace=""):
        s = socket.create_connection(("127.0.0.1", self.port))
        s.sendall(("PUT /api/file?%s HTTP/1.1\r\nHost: 127.0.0.1:%d\r\nX-Pockette: 1\r\nCookie: %s\r\nContent-Length: 1000000\r\n\r\n"
                   % (self.q(name) + replace, self.port, self.cookie)).encode() + b"x" * 300000)
        self.assertTrue(wait_for(lambda: list(self.games.glob(".pockette-part/*.part"))))
        return s

    def test_a_pulled_cable_leaves_nothing_and_keeps_the_old_file(self):
        self.login()
        (self.games / "big.bin").write_text("old")
        s = self.half("big.bin", "&replace=1")
        self.assertEqual(self.names(), ["big.bin"], "the part file is not shown")
        self.assertTrue(wait_for(lambda: self.info().get("done_kb") not in (None, "0")))
        self.assertEqual((self.info()["name"], self.info()["total_kb"]), ("big.bin", "977"))
        s.close()
        self.assertTrue(wait_for(lambda: self.info().get("failed") == "1"), self.info())
        self.assertIn("big.bin", self.info()["last"])
        self.assertEqual((self.games / "big.bin").read_text(), "old")
        self.assertFalse((self.games / ".pockette-part").exists())

    def test_closing_the_screen_stops_an_upload_cleanly(self):
        self.login()
        s = self.half("big.bin")
        t = time.monotonic()
        self.stop()
        s.close()
        self.assertLess(time.monotonic() - t, 5)
        self.assertEqual(sorted(p.name for p in self.games.iterdir()), [".DS_Store", "._junk"])

    def test_two_uploads_at_once(self):
        import threading
        self.login()
        got = []
        ts = [threading.Thread(target=lambda i=i: got.append(self.one(i))) for i in range(6)]
        [t.start() for t in ts]
        [t.join() for t in ts]
        self.assertEqual(got, [200] * 6)
        self.assertEqual(sorted(self.names()), ["f%d" % i for i in range(6)])

    def one(self, i):
        c = http.client.HTTPConnection("127.0.0.1", self.port, timeout=10)
        c.request("PUT", "/api/file?" + self.q("f%d" % i), b"z" * 500000, {"X-Pockette": "1", "Cookie": self.cookie})
        s = c.getresponse().status
        c.close()
        return s

    def test_folders_and_delete(self):
        self.login()
        mk = lambda p: self.req("POST", "/api/folder", {"card": "games", "path": p})
        self.assertEqual([mk("new")[0], mk("new")[0], mk("no/where")[0], mk("a:b")[0]], [200, 409, 404, 400])
        self.put("new/f", b"1")
        rm = lambda p: self.req("DELETE", "/api/file?" + self.q(p))
        self.assertEqual(rm("new")[1]["code"], "full", "a folder with files in it stays")
        self.assertEqual([rm("new/f")[0], rm("new")[0], rm("new")[0], rm("")[0]], [200, 200, 404, 400])

    def test_no_room_and_no_length(self):
        self.login()
        s, d = self.req("POST", "/api/plan", {"card": "games", "path": "huge", "size": 10 ** 18})
        self.assertEqual((s, d["code"]), (507, "room"))
        c = http.client.HTTPConnection("127.0.0.1", self.port, timeout=10)
        c.request("PUT", "/api/file?" + self.q("x"), iter([b"abc"]), {"X-Pockette": "1", "Cookie": self.cookie}, encode_chunked=True)
        self.assertEqual(c.getresponse().status, 411)
        c.close()

    def test_a_download_of_a_folder_is_refused(self):
        self.login()
        (self.games / "d").mkdir()
        self.assertEqual(self.req("GET", "/api/file?" + self.q("d"))[0], 400)


class Fat(Base):
    FS = "vfat"

    def test_over_4_gb_on_fat32(self):
        self.login()
        plan = lambda n: self.req("POST", "/api/plan", {"card": "games", "path": "film.mkv", "size": n})[1].get("code")
        self.assertEqual((plan(4 * 1024 ** 3), plan(1000)), ("big", None))


class Commands(unittest.TestCase):
    def run_it(self, *args, **env):
        w = tempfile.mkdtemp(prefix="pk-xfer.")
        self.addCleanup(shutil.rmtree, w, True)
        return subprocess.run([sys.executable, str(SRC), *args], capture_output=True, text=True, timeout=20,
                              env=dict(os.environ, PK_TRANSFER_DIR=w + "/run", PK_MOUNTS=w + "/none", PK_ROMS=w + "/a", PK_ROMS2=w + "/b", **env))

    def test_it_refuses_every_address_and_closed_cards(self):
        for a in ("0.0.0.0", "127.0.0.1"):
            self.assertEqual(self.run_it("serve", "--bind", a).returncode, 2)
        r = self.run_it("serve", "--bind", "192.0.2.1")
        self.assertEqual((r.returncode, "no card is open" in r.stderr), (5, True))
        self.assertEqual(self.run_it("status").stdout, "not running\n")

    def test_it_ends_with_the_screen_that_started_it(self):
        w = Path(tempfile.mkdtemp(prefix="pk-xfer."))
        self.addCleanup(shutil.rmtree, w, True)
        (w / "a").mkdir()
        env = dict(os.environ, PK_TRANSFER_DIR=str(w / "run"), PK_TRANSFER_PAGE=str(PAGE), PK_ROMS=str(w / "a"), PK_ROMS2=str(w / "b"), PK_MOUNTS=str(w / "none"))
        sh = subprocess.Popen(["sh", "-c", '"$0" "$1" serve --bind 127.0.0.1 --loopback --port 0 --with-parent & wait', sys.executable, str(SRC)],
                              env=env, stdout=subprocess.DEVNULL)
        self.assertTrue(wait_for((w / "run/info").exists))
        pid = int(re.search(r"^pid=(\d+)", (w / "run/info").read_text(), re.M).group(1))
        sh.kill()
        sh.wait()
        gone = wait_for(lambda: not (w / "run/info").exists(), 9)
        if not gone:
            os.kill(pid, signal.SIGKILL)
        self.assertTrue(gone)


if __name__ == "__main__":
    unittest.main()
