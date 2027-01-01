#!/bin/bash
# Makes a Pockette release folder from built files, signs its SHA256SUMS on the maintainer's Mac, checks the signature with the key
# the installer trusts, and (only with --publish) creates the GitHub release, marked pre-release until the first beta.
#
# usage: image/release.sh [--publish] [--extra FILE]... FILE...
#   FILE       what the release carries (the card image, e.g. build-out/pockette-0.1.0.img.xz); required among them: legal-info.tgz and
#              buildroot-<version>.tar.xz (image/build.sh --legal), and with a card image its U-Boot's source: loader-source.tgz for a
#              *pocketteloader* image (image/loader/build-loader.sh), legal-info-stage2.tgz for any other
#   --extra    a further source archive for a part built outside Buildroot (listed in SOURCE-OFFER.txt)
#   --publish  gh release create v<VERSION> --prerelease with every file (default: make and check the folder only)
# env: POCKETTE_MINISIGN_KEY (default ~/.minisign/pockette-release.key, as tools/publish-packages.sh; minisign asks for its password), POCKETTE_PUBKEY (default: the key
#      built into the installer, installer/fetch/src/release.rs), POCKETTE_RELEASE_OUT (default build-out/release-<VERSION>)
# Never on CI: the secret key stays on the maintainer's Mac.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
VERSION=$(tr -d ' \n' < "$REPO/VERSION")
PUBLISH=0; FILES=(); EXTRAS=()
while [ $# -gt 0 ]; do
  case $1 in
    --publish) PUBLISH=1;;
    --extra) shift; EXTRAS+=("$1");;
    -h|--help) sed -n '2,13p' "$0"; exit 0;;
    -*) echo "unknown option $1" >&2; exit 2;;
    *) FILES+=("$1");;
  esac; shift
done
[ ${#FILES[@]} -gt 0 ] || { echo "nothing to release: name the files (see --help)" >&2; exit 2; }
command -v minisign >/dev/null || { echo "minisign is not installed (brew install minisign)" >&2; exit 1; }
KEY=${POCKETTE_MINISIGN_KEY:-$HOME/.minisign/pockette-release.key}
[ -f "$KEY" ] || { echo "no secret key at $KEY (set POCKETTE_MINISIGN_KEY)" >&2; exit 1; }
PUB=${POCKETTE_PUBKEY:-$(sed -n 's/.*RELEASE_PUBLIC_KEY: Option<&str> = Some("\([^"]*\)").*/\1/p' "$REPO/installer/fetch/src/release.rs")}
[ -n "$PUB" ] || { echo "no public key: the installer has none built in" >&2; exit 1; }

OUT=${POCKETTE_RELEASE_OUT:-$REPO/build-out/release-$VERSION}
[ -e "$OUT" ] && { echo "$OUT exists: move it away first (a release folder is made once)" >&2; exit 1; }
have_legal=0; have_stage2=0; have_br=0; have_card=0; have_slot=0; have_slotsrc=0
for f in "${FILES[@]}" ${EXTRAS[@]+"${EXTRAS[@]}"}; do
  [ -f "$f" ] || { echo "missing: $f" >&2; exit 1; }
  case $(basename "$f") in SHA256SUMS|SHA256SUMS.minisig|SOURCE-OFFER.txt|NOTICE|LICENSE) echo "$(basename "$f") is made by this script: do not pass it" >&2; exit 1;; esac
  case $(basename "$f") in *treeosloader*) echo "$(basename "$f") carries TreeOS's loader, whose source is not published: not for a release (docs/CARD-IMAGE.md)" >&2; exit 1;; esac
  case $(basename "$f") in legal-info.tgz) have_legal=1;; legal-info-stage2.tgz) have_stage2=1;; buildroot-*.tar.*) have_br=1;; loader-source.tgz) have_slotsrc=1;; *pocketteloader*) have_slot=1;; *.img|*.img.*) have_card=1;; esac
done
[ $have_legal = 1 ] || { echo "no legal-info.tgz: every release carries the source of its free software (docs/SOURCE-OFFER.md)" >&2; exit 1; }
[ $have_br = 1 ] || { echo "no buildroot-<version>.tar.xz: legal-info does not hold Buildroot's own source (image/build.sh --legal leaves it in build-out)" >&2; exit 1; }
[ $have_card = 0 ] || [ $have_stage2 = 1 ] || { echo "a card image carries our U-Boot: add its source, build-out/legal-info-stage2.tgz" >&2; exit 1; }
[ $have_slot = 0 ] || [ $have_slotsrc = 1 ] || { echo "a card image with Pockette's loader carries U-Boot: add its source, build-out/loader/loader-source.tgz" >&2; exit 1; }
# a name the installer would refuse (release.rs: no paths, no dot files, no duplicates) is refused here too
names=$(for f in "${FILES[@]}" ${EXTRAS[@]+"${EXTRAS[@]}"}; do basename "$f"; done | sort)
[ "$(echo "$names" | uniq -d)" = "" ] || { echo "two files share a name: $(echo "$names" | uniq -d)" >&2; exit 1; }
echo "$names" | grep -qE '^\.|[^A-Za-z0-9._+-]' && { echo "a file name has characters the installer refuses" >&2; exit 1; }

[ -e "$REPO/build-out/mididos-unpinned" ] && { echo "the last graphics image was built with --mididos (a local checkout): build it again without, so its source is the pinned one" >&2; exit 1; }

mkdir -p "$OUT"
for f in "${FILES[@]}" ${EXTRAS[@]+"${EXTRAS[@]}"}; do cp "$f" "$OUT/"; done
cp "$REPO/NOTICE" "$REPO/LICENSE" "$OUT/"
{
  sed -n '/^```$/,/^```$/p' "$REPO/docs/SOURCE-OFFER.md" | sed '1d;$d' | sed "s/<version>/$VERSION/"
  if [ ${#EXTRAS[@]} -gt 0 ]; then echo; echo "Extra source archives in this release:"; for e in "${EXTRAS[@]}"; do echo "  $(basename "$e")"; done; fi
  echo; echo "Built from commit $(git -C "$REPO" rev-parse HEAD)$(git -C "$REPO" diff --quiet || echo ' (with uncommitted changes)')."
} > "$OUT/SOURCE-OFFER.txt"
( cd "$OUT" && shasum -a 256 $(ls | grep -v '^SHA256SUMS') > SHA256SUMS )
echo "signing SHA256SUMS with $KEY (minisign asks for the key's password)"
minisign -S -s "$KEY" -m "$OUT/SHA256SUMS" -x "$OUT/SHA256SUMS.minisig" -t "pockette $VERSION"
minisign -V -P "$PUB" -m "$OUT/SHA256SUMS" -x "$OUT/SHA256SUMS.minisig" >/dev/null || { echo "the signature does not check with the installer's key: not released" >&2; exit 1; }
( cd "$OUT" && shasum -a 256 -c SHA256SUMS >/dev/null ) || { echo "a file does not match SHA256SUMS" >&2; exit 1; }
if [ -z "${POCKETTE_PUBKEY:-}" ] && command -v cargo >/dev/null; then
  # the installer's own verifier, on the real files (the same check the app makes)
  ( cd "$REPO/installer/fetch" && POCKETTE_RELEASE_DIR="$OUT" cargo test -q real_release_signature -- --ignored --nocapture ) || { echo "the installer's check refused the release" >&2; exit 1; }
fi
echo "release folder: $OUT"; ls -l "$OUT"
if [ $PUBLISH = 1 ]; then
  git -C "$REPO" diff --quiet || { echo "uncommitted changes: commit first, then publish" >&2; exit 1; }
  git -C "$REPO" rev-parse -q --verify "refs/tags/v$VERSION" >/dev/null || { echo "no tag v$VERSION: tag the commit first" >&2; exit 1; }
  gh release create "v$VERSION" --prerelease --verify-tag --title "Pockette $VERSION (pre-release)" \
    --notes "Pre-release, for genuine R36S consoles (RK3326) with Panel 4 only; it has run on two. Use a spare card: everything on it is erased. USB headphones in the USB-C port are not always found yet; the speaker and the headphone jack are fine. How to check the download, write the card and start it: https://github.com/joashchee/pockette/blob/v$VERSION/docs/INSTALL.md. Source for the free software in it: SOURCE-OFFER.txt." \
    "$OUT"/*
fi
