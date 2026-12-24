#!/bin/sh
# Tests image/release.sh with a throwaway Ed25519 key (never the release key) and fake files: the folder, SHA256SUMS, the signature
# and SOURCE-OFFER.txt are made and check; a release with no legal-info.tgz, or a file named like one the script makes, is refused.
# Does not publish. usage: sh tests/test_release.sh
HERE=$(cd "$(dirname "$0")" && pwd); R="$HERE/../image/release.sh"
command -v minisign >/dev/null || { echo "skip: minisign not installed"; exit 0; }
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-release.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
minisign -G -E -W -p "$W/test.pub" -s "$W/test.key" >/dev/null 2>&1 || minisign -G -W -p "$W/test.pub" -s "$W/test.key" >/dev/null
PUB=$(tail -1 "$W/test.pub")
echo image > "$W/pockette-test.img"; echo legal > "$W/legal-info.tgz"; echo src > "$W/kernel-src.tar.xz"; echo legal2 > "$W/legal-info-stage2.tgz"; echo br > "$W/buildroot-1.tar.xz"
B="$W/buildroot-1.tar.xz"; S2="$W/legal-info-stage2.tgz"
V=$(tr -d ' \n' < "$HERE/../VERSION")
export POCKETTE_MINISIGN_KEY="$W/test.key" POCKETTE_PUBKEY="$PUB"
if POCKETTE_RELEASE_OUT="$W/out" "$R" --extra "$W/kernel-src.tar.xz" "$W/pockette-test.img" "$W/legal-info.tgz" "$S2" "$B" >"$W/log" 2>&1; then ok "release folder made"; else bad "release folder made"; cat "$W/log"; fi
for f in pockette-test.img legal-info.tgz kernel-src.tar.xz NOTICE LICENSE SOURCE-OFFER.txt SHA256SUMS SHA256SUMS.minisig; do
  [ -f "$W/out/$f" ] || bad "has $f"
done
grep -q "pockette-test.img" "$W/out/SHA256SUMS" && ! grep -q 'SHA256SUMS' "$W/out/SHA256SUMS" && ok "SHA256SUMS lists the files, not itself" || bad "SHA256SUMS lists the files"
minisign -V -P "$PUB" -m "$W/out/SHA256SUMS" -x "$W/out/SHA256SUMS.minisig" 2>/dev/null | grep -q "pockette $V" && ok "signed, trusted comment is the version" || bad "signed with the version"
grep -q "kernel-src.tar.xz" "$W/out/SOURCE-OFFER.txt" && grep -q "Pockette $V: source" "$W/out/SOURCE-OFFER.txt" && ok "source offer names the extra archive" || bad "source offer"
if POCKETTE_RELEASE_OUT="$W/out2" "$R" "$W/pockette-test.img" "$S2" "$B" >/dev/null 2>&1; then bad "no legal-info is refused"; else ok "no legal-info is refused"; fi
if POCKETTE_RELEASE_OUT="$W/out4" "$R" "$W/pockette-test.img" "$W/legal-info.tgz" "$S2" >/dev/null 2>&1; then bad "no Buildroot source is refused"; else ok "no Buildroot source is refused"; fi
if POCKETTE_RELEASE_OUT="$W/out5" "$R" "$W/pockette-test.img" "$W/legal-info.tgz" "$B" >/dev/null 2>&1; then bad "a card image without its U-Boot source is refused"; else ok "a card image without its U-Boot source is refused"; fi
echo image > "$W/pockette-test-pocketteloader.img"; echo ub > "$W/loader-source.tgz"
if POCKETTE_RELEASE_OUT="$W/out6" "$R" "$W/pockette-test-pocketteloader.img" "$W/legal-info.tgz" "$S2" "$B" >/dev/null 2>&1; then bad "Pockette's loader without its own source is refused"; else ok "Pockette's loader without its own source is refused"; fi
if POCKETTE_RELEASE_OUT="$W/out7" "$R" "$W/pockette-test-pocketteloader.img" "$W/legal-info.tgz" "$W/loader-source.tgz" "$B" >/dev/null 2>&1; then ok "and taken with it"; else bad "and taken with it"; fi
[ -e "$W/out2" ] && bad "nothing made when refused" || ok "nothing made when refused"
echo x > "$W/SHA256SUMS"
if POCKETTE_RELEASE_OUT="$W/out3" "$R" "$W/SHA256SUMS" "$W/legal-info.tgz" "$B" >/dev/null 2>&1; then bad "a file named SHA256SUMS is refused"; else ok "a file named SHA256SUMS is refused"; fi
echo v > "$W/pockette-test-treeosloader.img"
if POCKETTE_RELEASE_OUT="$W/out6" "$R" "$W/pockette-test-treeosloader.img" "$W/legal-info.tgz" "$S2" "$B" >"$W/log" 2>&1; then bad "an image with TreeOS's loader is refused"; else grep -q "not for a release" "$W/log" && ok "an image with TreeOS's loader is refused" || bad "refused for another reason: $(cat "$W/log")"; fi
if POCKETTE_RELEASE_OUT="$W/out" "$R" "$W/pockette-test.img" "$W/legal-info.tgz" "$S2" "$B" >/dev/null 2>&1; then bad "an existing folder is not overwritten"; else ok "an existing folder is not overwritten"; fi
[ $fail = 0 ] && echo "all passed" || echo "some FAILED"; exit $fail
