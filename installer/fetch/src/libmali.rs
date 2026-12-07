//! The installer's opt-in "Faster graphics" step: Arm's Mali-G31 userspace driver (libmali) and its licence, each
//! pinned by URL, size and SHA-256, written to the card's boot drive. Pockette's image never contains the driver;
//! with it on the card, the image can run the GPU through Arm's driver instead of Panfrost.
//!
//! Order the installer follows: [`fetch`] the [`EULA`], show its text and ask the user to accept it; only then
//! [`fetch`] the [`BLOB`]; then [`write_to_card`]. Any error leaves the card working on Panfrost.
//!
//! Source: Rockchip's libmali, mirrored by its engineer at github.com/JeffyCN/mirrors (the same pin ROCKNIX uses for the
//! RK3326), licensed by Arm under its EULA LES-PRE-20769, which allows redistribution of the whole driver with its
//! notices and a copy of the licence. The driver reports `g29p1-12eac0`; it needs the kernel's `mali_kbase` with
//! user-kernel interface 11 (ROCKNIX pairs it with kbase r54p2, interface 11.46).

use crate::{copy_checked, download, Expect, FetchError};
use std::path::{Path, PathBuf};
use std::sync::atomic::AtomicBool;

/// One file to fetch, pinned.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Pin {
    /// The file's name on the card.
    pub name: &'static str,
    pub url: &'static str,
    pub size: u64,
    /// Lower-case hex.
    pub sha256: &'static str,
}

impl Pin {
    pub fn expect(&self) -> Expect<'static> {
        Expect { name: self.name, sha256: Some(self.sha256), size: Some(self.size), limit: self.size }
    }
}

/// The source repository and commit both pins come from.
pub const SOURCE_REPO: &str = "https://github.com/JeffyCN/mirrors";
pub const SOURCE_COMMIT: &str = "4233031d818e97a19e8a9cdbbd5c15795ededd93";
/// What the driver reports (`arm_release_ver`).
pub const DRIVER_VERSION: &str = "g29p1-12eac0";

/// Arm's Mali-G31 userspace driver for aarch64, all window systems in one library (GBM is the one Pockette uses).
pub const BLOB: Pin = Pin {
    name: "libmali-bifrost-g31-g29p1.so",
    url: "https://raw.githubusercontent.com/JeffyCN/mirrors/4233031d818e97a19e8a9cdbbd5c15795ededd93/lib/aarch64-linux-gnu/libmali-bifrost-g31-g29p1.so",
    size: 59_818_232,
    sha256: "9a931238bf5dd65d58e30bc92d6ab4e8417f858b5778dc2fb7fb6430dc7d3b83",
};

/// Arm's licence for it (LES-PRE-20769); shown before the driver is fetched and written to the card beside it.
pub const EULA: Pin = Pin {
    name: "END_USER_LICENCE_AGREEMENT.txt",
    url: "https://raw.githubusercontent.com/JeffyCN/mirrors/4233031d818e97a19e8a9cdbbd5c15795ededd93/END_USER_LICENCE_AGREEMENT.txt",
    size: 10_040,
    sha256: "a78acc73de9909efb879800d4daa4640c4aaa55cd751238a133954aba15e4285",
};

/// The folder on the card's boot drive (FAT) that the image looks in.
pub const CARD_DIR: &str = "pockette/libmali";
/// Written last, so the image only sees a complete folder: what was written and where it came from.
pub const SOURCE_FILE: &str = "SOURCE.txt";

/// True when `path` already holds exactly the pinned file.
pub fn is_verified(pin: &Pin, path: &Path) -> bool {
    pin.expect().matches(path)
}

/// Downloads `pin` into `dir` (the installer's cache), or reuses a checked copy there.
pub fn fetch(pin: &Pin, dir: &Path, progress: &mut dyn FnMut(u64, u64), cancel: &AtomicBool) -> Result<PathBuf, FetchError> {
    download(pin.url, &pin.expect(), dir, progress, cancel)
}

/// The text of `SOURCE.txt`.
pub fn source_text() -> String {
    format!(
        "Arm Mali-G31 userspace driver, written by the Pockette installer at the user's request.\n\
         Licence: Arm EULA LES-PRE-20769 ({eula}).\n\
         Source: {SOURCE_REPO} commit {SOURCE_COMMIT}\n\
         Driver: {DRIVER_VERSION}\n\
         {bn} {bs} sha256 {bh}\n\
         {en} {es} sha256 {eh}\n",
        eula = EULA.name,
        bn = BLOB.name, bs = BLOB.size, bh = BLOB.sha256,
        en = EULA.name, es = EULA.size, eh = EULA.sha256,
    )
}

/// Copies the checked driver and licence to `<boot>/pockette/libmali/`, reads each copy back, then writes `SOURCE.txt`
/// last. `boot` is the mounted boot drive of the card the user chose.
pub fn write_to_card(boot: &Path, blob: &Path, eula: &Path) -> Result<PathBuf, FetchError> {
    copy_checked(&boot.join(CARD_DIR), &[(EULA.expect(), eula), (BLOB.expect(), blob)], (SOURCE_FILE, &source_text()))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::testutil::*;
    use std::fs;

    #[test]
    fn pins_are_well_formed() {
        for p in [BLOB, EULA] {
            assert_eq!(p.sha256.len(), 64);
            assert!(p.sha256.bytes().all(|c| c.is_ascii_hexdigit() && !c.is_ascii_uppercase()));
            assert!(p.url.contains(SOURCE_COMMIT) && p.url.starts_with("https://") && p.url.ends_with(p.name));
        }
        let t = source_text();
        assert!(t.contains(BLOB.sha256) && t.contains(EULA.sha256) && t.contains(SOURCE_COMMIT));
    }

    #[test]
    fn write_to_card_refuses_unverified_files() {
        let src = tmp("lm-src");
        fs::write(src.join("a"), b"not the driver").unwrap();
        fs::write(src.join("b"), b"not the licence").unwrap();
        let boot = tmp("lm-boot");
        assert!(matches!(write_to_card(&boot, &src.join("a"), &src.join("b")).unwrap_err(), FetchError::WrongHash { .. }));
        assert!(!boot.join(CARD_DIR).exists());
    }

    /// Downloads the real pins (60 MB) and writes them to a fake boot drive: `cargo test -- --ignored`.
    #[test]
    #[ignore]
    fn real_pins_download_and_write() {
        let cache = tmp("lm-real-cache");
        let eula = fetch(&EULA, &cache, &mut |_, _| {}, &no()).unwrap();
        assert!(fs::read_to_string(&eula).unwrap().starts_with("LES-PRE-20769"));
        let blob = fetch(&BLOB, &cache, &mut |_, _| {}, &no()).unwrap();
        let dir = write_to_card(&tmp("lm-real-boot"), &blob, &eula).unwrap();
        assert!(is_verified(&BLOB, &dir.join(BLOB.name)) && is_verified(&EULA, &dir.join(EULA.name)));
        assert_eq!(fs::read_to_string(dir.join(SOURCE_FILE)).unwrap(), source_text());
    }
}
