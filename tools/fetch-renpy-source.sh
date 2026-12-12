#!/bin/sh
# Fetches the source of the Ren'Py in the graphics image (docs/SOURCE-OFFER.md): Ren'Py's LGPL-2.1+ parts need their source offered with the binary.
# The image's Ren'Py is built by tools/renpy-build from these: renpy, renpy-build (which carries the tarballs of Python, SDL2, FFmpeg and the
# other libraries it builds), pygame_sdl2 and the Python packages it installs with pip, pinned by SHA-256; and the three libraries renpy-build clones with git (aom, libavif, libyuv),
# taken at the commits its tasks name and packed with git archive (the commit is the pin).
# usage: tools/fetch-renpy-source.sh [OUTDIR]   (default build-out/source); then image/release.sh ... --extra for each file it lists.
set -eu
TAG=8.3.4.24120703
OUT=${1:-$(cd "$(dirname "$0")/.." && pwd)/build-out/source}
mkdir -p "$OUT"
fetch() {   # fetch FILE URL SHA256
  f=$OUT/$1
  if [ -f "$f" ] && [ "$(shasum -a 256 "$f" | cut -d' ' -f1)" = "$3" ]; then echo "have $1"; return 0; fi
  curl -fsSL -o "$f.part" "$2"
  [ "$(shasum -a 256 "$f.part" | cut -d' ' -f1)" = "$3" ] || { rm -f "$f.part"; echo "SHA-256 of $1 differs from the pinned one: not kept" >&2; exit 1; }
  mv "$f.part" "$f"; echo "fetched $1"
}
fetch renpy-$TAG-source.tar.gz "https://github.com/renpy/renpy/archive/refs/tags/$TAG.tar.gz" caf5dbb5d990aca4dc7fefe2549df178a181f9cc10d3f61955c7c0d240bc77db
fetch renpy-build-$TAG-source.tar.gz "https://github.com/renpy/renpy-build/archive/refs/tags/renpy-$TAG.tar.gz" 7a6b606ca064cc2a57782a86fcea8a2cd68f4d7368651118ebcc89fc85a2b26d
fetch pygame_sdl2-renpy-$TAG-source.tar.gz "https://github.com/renpy/pygame_sdl2/archive/refs/tags/renpy-$TAG.tar.gz" bb739c5fab2e61d97a7355dcb94633dcf4d23f344a4b7cb2fc7a6599795ca862
# the Python packages renpy-build installs into Ren'Py with pip (its tasks/python3.py), from PyPI: chardet (LGPL-2.1) and certifi (MPL-2.0) need their
# source; the others are permissive, and their archives carry their licence texts. certifi is not pinned upstream: the version is the built one's.
fetch future-0.18.3.tar.gz "https://files.pythonhosted.org/packages/8f/2e/cf6accf7415237d6faeeebdc7832023c90e0282aa16fd3263db0eb4715ec/future-0.18.3.tar.gz" 34a17436ed1e96697a86f9de3d15a3b0be01d8bc8de9c1dffd59fb8234ed5307
fetch six-1.12.0.tar.gz "https://files.pythonhosted.org/packages/dd/bf/4138e7bfb757de47d1f4b6994648ec67a51efe58fa907c1e11e350cddfca/six-1.12.0.tar.gz" d16a0141ec1a18405cd4ce8b4613101da75da0e9a7aec5bdd4fa804d0e0eba73
fetch rsa-3.4.2.tar.gz "https://files.pythonhosted.org/packages/14/89/adf8b72371e37f3ca69c6cb8ab6319d009c4a24b04a31399e5bd77d9bb57/rsa-3.4.2.tar.gz" 25df4e10c263fb88b5ace923dd84bf9aa7f5019687b5e55382ffcdb8bede9db5
fetch pyasn1-0.4.2.tar.gz "https://files.pythonhosted.org/packages/eb/3d/b7d0fdf4a882e26674c68c20f40682491377c4db1439870f5b6f862f76ed/pyasn1-0.4.2.tar.gz" d258b0a71994f7770599835249cece1caef3c70def868c4915e6e5ca49b67d15
fetch ecdsa-0.18.0.tar.gz "https://files.pythonhosted.org/packages/ff/7b/ba6547a76c468a0d22de93e89ae60d9561ec911f59532907e72b0d8bc0f1/ecdsa-0.18.0.tar.gz" 190348041559e21b22a1d65cee485282ca11a6f81d503fddb84d5017e9ed1e49
fetch urllib3-2.0.4.tar.gz "https://files.pythonhosted.org/packages/31/ab/46bec149bbd71a4467a3063ac22f4486ecd2ceb70ae8c70d5d8e4c2a7946/urllib3-2.0.4.tar.gz" 8d22f86aae8ef5e410d4f539fde9ce6b2113a001bb4d189e0aed70642d602b11
fetch certifi-2026.11.20.tar.gz "https://files.pythonhosted.org/packages/51/33/4cd27639502f010084bcef7a2036391dd637439901341ce1a530f36f6e51/certifi-2026.11.20.tar.gz" af1cb240a8133f105aa52684a3a3258339d7f2fd0bd4e2812698ff5cf5588c4e
fetch idna-3.4.tar.gz "https://files.pythonhosted.org/packages/8b/e1/43beb3d38dba6cb420cefa297822eac205a277ab43e5ba5d5c46faf96438/idna-3.4.tar.gz" 814f528e8dead7d329833b91c5faa87d60bf71824cd12a7530b5526063d02cb4
fetch requests-2.31.0.tar.gz "https://files.pythonhosted.org/packages/9d/be/10918a2eac4ae9f02f6cfe6414b7a155ccd8f7f9d4380d62fd5b955065c3/requests-2.31.0.tar.gz" 942c5a758f98d790eaed1a29cb6eefc7ffb0d1cf7af05c3d2791656dbd6ad1e1
fetch pefile-2021.9.3.tar.gz "https://files.pythonhosted.org/packages/ee/e1/a7bd302cf5f74547431b4e9b206dbef782d112df6b531f193bb4a29fb1b9/pefile-2021.9.3.tar.gz" 344a49e40a94e10849f0fe34dddc80f773a12b40675bf2f7be4b8be578bdd94a
fetch chardet-5.1.0.tar.gz "https://files.pythonhosted.org/packages/41/32/cdc91dcf83849c7385bf8e2a5693d87376536ed000807fa07f5eab33430d/chardet-5.1.0.tar.gz" 0d62712b956bc154f85fb0a266e2a3c5913c2967e00348701b32411d6def31e5
fetch websockets-12.0.tar.gz "https://files.pythonhosted.org/packages/2e/62/7a7874b7285413c954a4cca3c11fd851f11b2fe5b4ae2d9bee4f6d9bdb10/websockets-12.0.tar.gz" 81df9cbcbb6c260de1e007e58c011bfebe2dafc8435107b0537f393dd38c8b1b
fetch PySocks-1.7.1.tar.gz "https://files.pythonhosted.org/packages/bd/11/293dd436aea955d45fc4e8a35b6ae7270f5b8e00b53cf6c024c83b657a11/PySocks-1.7.1.tar.gz" 3f8804571ebe159c380ac6de37643bb4685970655d3bba243530d6558b799aa0
pack() {   # pack NAME URL COMMIT: the tree at COMMIT as NAME-<commit>.tar.gz (git checks the content against the commit)
  f=$OUT/$1-$(echo "$3" | cut -c1-12).tar.gz
  if [ -s "$f" ]; then echo "have ${f##*/}"; return 0; fi
  w=$(mktemp -d "${TMPDIR:-/tmp}/pk-src.XXXXXX") || exit 1
  git -C "$w" init -q && git -C "$w" fetch -q --depth 1 "$2" "$3" || { rm -rf "$w"; echo "could not fetch $1 at $3" >&2; exit 1; }
  git -C "$w" archive --format=tar --prefix="$1/" FETCH_HEAD | gzip -n > "$f.part" && mv "$f.part" "$f"
  rm -rf "$w"; echo "fetched ${f##*/}"
}
pack aom https://aomedia.googlesource.com/aom bcfe6fbfed315f83ee8a95465c654ee8078dbff9        # tag v3.5.0 (tasks/aom.py)
pack libavif https://github.com/AOMediaCodec/libavif 6ab53189045e7a6fe0bd93d14977b2a4f8efa5e9  # tag v0.11.1 (tasks/libavif.py)
pack libyuv https://chromium.googlesource.com/libyuv/libyuv 331c361581896292fb46c8c6905e41262b7ca95f   # tasks/libyuv.py
echo; echo "for image/release.sh:"; for f in "$OUT"/*.tar.gz; do printf ' --extra %s' "$f"; done; echo
