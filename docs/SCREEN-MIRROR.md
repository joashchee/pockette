# Screen mirror

**Settings > Screen mirror** shows the unit's screen as a web page on a computer or TV on the same network. From r3i6nos's `r3i6nos-mirror`
(2026-12-16). **Its tests pass on a computer (`tests/test_mirror.py`); not run on a unit.**

- **What it shows:** apps that draw with the text-mode theme (it sends the cells that changed, not pixels). Not Pockette's own menu, not
  third-party games, pictures or video.
- **The link:** a USB Ethernet adapter; the menu asks for an address when it has none. Pockette has no Wi-Fi yet.
- **Who can see it:** anyone on that network who has the address, which ends in a random token. The page sends nothing back. It is never on
  at boot, listens only on the chosen interface, and runs as the user nobody.
- **How:** an app's theme (`r3i6nos_mirror.lua`, or `r3i6nos_mirror.h` in C) sends changed cells to `127.0.0.1:36364` while the flag
  `/run/loveos/mirror/on` exists (the path keeps r3i6nos's name, as built apps look there). `pockette-mirror start|stop|status|list` over SSH.
- **The page** is made by `tools/mirror/build-page.py`.
