# Apps and tools over the network

**Settings > Packages** (or `pockette-pkg` over SSH): **Check for updates** and **Get from the network**. Nothing connects at boot or on its
own. From r3i6nos's `r3i6nos-pkg`, rewritten for Pockette's image (2026-12-16). **Tested on a computer (`tests/test_pkg.py`); not run on a
unit, and not yet in a built image.**

- **The link** is a USB Ethernet adapter. When it is in and has no address, `pockette-pkg` asks for one (DHCP). Pockette has no Wi-Fi yet.
- **The catalog** is `index.json` with a minisign signature (`index.json.minisig`) on the `packages` release of this repository, signed with
  the release key. The image holds the public key (`/usr/share/pockette/packages.pub`). The signature is checked when the list is fetched and
  every time the saved copy is read; each file is checked against its size and SHA-256. A cut download resumes.
- **A download** goes to `pockette/install/` on the data card, else the games card, and `pockette-apps` installs it (`APPS.md`). Only a higher
  version replaces one. The date must be right, or the secure connection is refused.
- **Publishing** (the maintainer): `tools/publish-packages.sh [--publish] FILE.deb...` makes and signs the catalog and, with `--publish`,
  uploads it. It lists exactly the files named. Whoever holds the key can send a unit programs that run as root.

**Not brought over:** system updates with rollback. Pockette's image is one read-only filesystem, so updating it needs its own design.
