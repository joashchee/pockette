#!/usr/bin/env python3
"""pockette-pkg and tools/catalog.py against a local server and a throwaway key (needs openssl with Ed25519, not LibreSSL). Not run on a unit."""
import base64
import functools
import hashlib
import http.server
import io
import os
import subprocess
import sys
import tarfile
import tempfile
import threading
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
PKG = REPO / "image/br2-external/board/r36s/overlay/usr/bin/pockette-pkg"
SSL = os.environ.get("POCKETTE_OPENSSL", "openssl")


def deb(path, package, version):
    def tar(name, body):
        b = io.BytesIO()
        with tarfile.open(fileobj=b, mode="w:gz") as t:
            i = tarfile.TarInfo(name)
            i.size = len(body)
            t.addfile(i, io.BytesIO(body))
        return b.getvalue()
    out = b"!<arch>\n"
    control = f"Package: {package}\nVersion: {version}\nArchitecture: arm64\nDescription: test\n".encode()
    for name, body in (("debian-binary", b"2.0\n"), ("control.tar.gz", tar("./control", control)), ("data.tar.gz", tar("./x", b"x"))):
        out += f"{name:<16}{0:<12}{0:<6}{0:<6}{100644:<8}{len(body):<10}`\n".encode() + body + b"\n" * (len(body) & 1)
    path.write_bytes(out)


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a):
        pass


class Test(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        t = Path(self.tmp.name)
        self.root, self.www = t / "root", t / "www"
        for d in ("usr/share/pockette", "proc", "roms", "data/apps"):
            (self.root / d).mkdir(parents=True)
        self.www.mkdir()
        (self.root / "proc/mounts").write_text(f"x {self.root}/roms exfat rw 0 0\n")
        self.key, self.keyid = t / "key.pem", b"testkey!"
        subprocess.run([SSL, "genpkey", "-algorithm", "ed25519", "-out", self.key], check=True, capture_output=True)
        der = subprocess.run([SSL, "pkey", "-in", self.key, "-pubout", "-outform", "DER"], check=True, capture_output=True).stdout
        (self.root / "usr/share/pockette/packages.pub").write_text("untrusted comment: t\n" + base64.b64encode(b"Ed" + self.keyid + der[-32:]).decode() + "\n")
        self.server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=str(self.www)))
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.url = f"http://127.0.0.1:{self.server.server_port}"
        self.apps = t / "apps.sh"
        self.apps.write_text(f"#!/bin/sh\necho \"$1\" >> {t}/installs\n")
        self.apps.chmod(0o755)
        self.publish("1.1")

    def tearDown(self):
        self.server.shutdown()
        self.server.server_close()
        self.tmp.cleanup()

    def publish(self, version):
        deb(self.www / "hello.deb", "r36s-hello", version)
        # catalog.py refuses nothing here; its url is https or file for the client, so file:// serves the package
        subprocess.run([sys.executable, REPO / "tools/catalog.py", self.www, f"file://{self.www}", self.www / "hello.deb"], check=True, capture_output=True)
        self.sign()

    def sign(self):
        data = (self.www / "index.json").read_bytes()
        m = Path(self.tmp.name, "m")
        m.write_bytes(hashlib.blake2b(data).digest())
        sig = subprocess.run([SSL, "pkeyutl", "-sign", "-inkey", self.key, "-rawin", "-in", m], check=True, capture_output=True).stdout
        (self.www / "index.json.minisig").write_text("untrusted comment: t\n" + base64.b64encode(b"ED" + self.keyid + sig).decode() + "\n")

    def pkg(self, *args):
        env = dict(os.environ, PK_ROOT=str(self.root), POCKETTE_CATALOG_URL=self.url, POCKETTE_APPS_CMD=str(self.apps))
        return subprocess.run([sys.executable, PKG, *args], env=env, capture_output=True, text=True)

    def test_check_list_get(self):
        self.assertEqual(self.pkg("check").returncode, 0, self.pkg("check").stderr)
        self.assertEqual(self.pkg("list").stdout.split("\t")[:3], ["hello", "1.1", "new"])
        r = self.pkg("get", "hello")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual((self.root / "roms/pockette/install/hello.deb").read_bytes(), (self.www / "hello.deb").read_bytes())
        self.assertEqual(Path(self.tmp.name, "installs").read_text(), "install\n")

    def test_update_only_newer(self):
        (self.root / "data/apps/hello").mkdir()
        (self.root / "data/apps/hello/.version").write_text("1.1\n")
        self.assertIn("Nothing to get", self.pkg("update").stdout)
        self.publish("1.10")
        self.assertIn("got hello 1.10", self.pkg("update").stdout)

    def test_changed_list_refused(self):
        self.pkg("check")
        p = self.www / "index.json"
        p.write_text(p.read_text().replace("1.1", "9.9"))
        r = self.pkg("check")
        self.assertEqual(r.returncode, 1)
        self.assertIn("signature is wrong", r.stderr)
        self.assertIn("1.1\t", self.pkg("list").stdout)

    def test_changed_cache_refused(self):
        self.pkg("check")
        p = self.root / "data/pkg/index.json"
        p.write_text(p.read_text() + " ")
        self.assertEqual(self.pkg("list").returncode, 1)

    def test_changed_package_deleted(self):
        self.pkg("check")
        p = self.www / "hello.deb"
        b = bytearray(p.read_bytes())
        b[-3] ^= 1
        p.write_bytes(bytes(b))
        r = self.pkg("get", "hello")
        self.assertEqual(r.returncode, 1)
        self.assertEqual(list((self.root / "roms/pockette/install").iterdir()), [])

    def test_resume(self):
        self.pkg("check")
        d = self.root / "roms/pockette/install"
        d.mkdir(parents=True)
        (d / "hello.deb.part").write_bytes((self.www / "hello.deb").read_bytes()[:20])
        self.assertEqual(self.pkg("get", "hello").returncode, 0)


if __name__ == "__main__":
    unittest.main()
