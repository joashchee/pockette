# pockette-fetch

The Pockette installer's downloads, as a library. Nothing is used until it is checked: each file goes to a `.part` file, is checked for
size and SHA-256, and only then gets its real name.

- `libmali`: the opt-in "Faster graphics" step: Arm's Mali-G31 driver and its licence, pinned by URL, size and SHA-256, written to
  `pockette/libmali/` on the card's boot drive (`SOURCE.txt` last, so the image only sees a complete folder). Pins: `docs/PINS.md`.
- `release`: a Pockette release through its `SHA256SUMS`, signed with the release key (minisign, Ed25519). With no key built in, it
  refuses to fetch releases.

MIT (the code here); Arm's driver keeps Arm's EULA, which the installer shows before the download. `cargo test` runs against a local
server and a throwaway key; `cargo test -- --ignored` downloads the real 60 MB driver once. Tested on a Mac only.
