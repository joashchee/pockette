//! The installer's opt-in "Faster graphics" step: fetch Arm's Mali-G31 userspace driver (libmali) and its licence,
//! each pinned by URL, size and SHA-256, and write them to the card's boot drive. Pockette's image never contains the
//! driver; with it on the card, the image can run the GPU through Arm's driver instead of Panfrost.
//!
//! Order the installer follows: [`fetch`] the [`EULA`], show its text and ask the user to accept it; only then
//! [`fetch`] the [`BLOB`]; then [`write_to_card`]. Any error leaves the card working on Panfrost.
//!
//! Source: Rockchip's libmali, mirrored by its engineer at github.com/JeffyCN/mirrors (the same pin ROCKNIX uses for the
//! RK3326), licensed by Arm under its EULA LES-PRE-20769, which allows redistribution of the whole driver with its
//! notices and a copy of the licence. The driver reports `g29p1-12eac0`; it needs the kernel's `mali_kbase` with
//! user-kernel interface 11 (ROCKNIX pairs it with kbase r54p2, interface 11.46).

use sha2::{Digest, Sha256};
use std::fmt::Write as _;
use std::fs::{self, File};
use std::io::{Read, Write};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};
use std::time::Duration;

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

/// Errors say what happened and what the user can do; the installer shows them until acknowledged.
#[derive(Debug, thiserror::Error)]
pub enum FetchError {
    #[error("Could not download {name}: {detail}. Check the internet connection and try again; the card works without it.")]
    Network { name: &'static str, detail: String },
    #[error("The server refused {name} (HTTP {status}). Try again later; the card works without it.")]
    Http { name: &'static str, status: u16 },
    #[error("{name} did not match the expected file (size {got} bytes, expected {expected}). Nothing was written; try again later.")]
    WrongSize { name: &'static str, got: u64, expected: u64 },
    #[error("{name} did not match the expected file (its checksum differs). Nothing was written; try again later.")]
    WrongHash { name: &'static str },
    #[error("Stopped. Nothing was written to the card.")]
    Cancelled,
    #[error("Could not save {what}: {source}. Check that there is space and try again.")]
    Io { what: String, source: std::io::Error },
    #[error("The copy of {name} on the card does not match what was downloaded. Take the card out, put it back and try again.")]
    CardMismatch { name: &'static str },
}

fn io(what: impl Into<String>) -> impl FnOnce(std::io::Error) -> FetchError {
    let what = what.into();
    move |source| FetchError::Io { what, source }
}

fn hex(bytes: &[u8]) -> String {
    let mut s = String::with_capacity(bytes.len() * 2);
    for b in bytes {
        let _ = write!(s, "{b:02x}");
    }
    s
}

/// SHA-256 and size of a file, or `None` if it is absent.
fn hash_file(path: &Path) -> Result<Option<(u64, String)>, std::io::Error> {
    let mut f = match File::open(path) {
        Ok(f) => f,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => return Ok(None),
        Err(e) => return Err(e),
    };
    let mut h = Sha256::new();
    let mut buf = vec![0u8; 1 << 16];
    let mut n = 0u64;
    loop {
        let k = f.read(&mut buf)?;
        if k == 0 {
            break;
        }
        h.update(&buf[..k]);
        n += k as u64;
    }
    Ok(Some((n, hex(&h.finalize()))))
}

/// True when `path` already holds exactly the pinned file.
pub fn is_verified(pin: &Pin, path: &Path) -> bool {
    matches!(hash_file(path), Ok(Some((n, h))) if n == pin.size && h == pin.sha256)
}

/// Downloads `pin` into `dir` (the installer's cache) and returns the verified file's path. A file already there and
/// verified is reused without a download. The download goes to a `.part` file, is checked for size and SHA-256, and
/// only then renamed, so `dir` never holds a wrong file under the pinned name. `progress(done, total)` is called as
/// bytes arrive; setting `cancel` stops it.
pub fn fetch(pin: &Pin, dir: &Path, progress: &mut dyn FnMut(u64, u64), cancel: &AtomicBool) -> Result<PathBuf, FetchError> {
    fetch_from(pin, pin.url, dir, progress, cancel)
}

/// [`fetch`] from another URL (a mirror, or a test server); the pin's size and hash still decide.
pub fn fetch_from(pin: &Pin, url: &str, dir: &Path, progress: &mut dyn FnMut(u64, u64), cancel: &AtomicBool) -> Result<PathBuf, FetchError> {
    let dest = dir.join(pin.name);
    if is_verified(pin, &dest) {
        progress(pin.size, pin.size);
        return Ok(dest);
    }
    fs::create_dir_all(dir).map_err(io("the download folder"))?;
    let part = dir.join(format!("{}.part", pin.name));
    let result = download(pin, url, &part, progress, cancel);
    if result.is_err() {
        let _ = fs::remove_file(&part);
    }
    result?;
    fs::rename(&part, &dest).map_err(io(pin.name))?;
    Ok(dest)
}

fn download(pin: &Pin, url: &str, part: &Path, progress: &mut dyn FnMut(u64, u64), cancel: &AtomicBool) -> Result<(), FetchError> {
    let agent: ureq::Agent = ureq::Agent::config_builder()
        .timeout_connect(Some(Duration::from_secs(20)))
        .timeout_recv_body(Some(Duration::from_secs(60)))
        .build()
        .into();
    let resp = agent.get(url).call().map_err(|e| match e {
        ureq::Error::StatusCode(status) => FetchError::Http { name: pin.name, status },
        other => FetchError::Network { name: pin.name, detail: other.to_string() },
    })?;
    // read at most one byte past the pin, so a wrong or endless body stops early
    let mut body = resp.into_body().into_reader().take(pin.size + 1);
    let mut out = File::create(part).map_err(io(pin.name))?;
    let mut h = Sha256::new();
    let mut buf = vec![0u8; 1 << 16];
    let mut n = 0u64;
    progress(0, pin.size);
    loop {
        if cancel.load(Ordering::Relaxed) {
            return Err(FetchError::Cancelled);
        }
        let k = body.read(&mut buf).map_err(|e| FetchError::Network { name: pin.name, detail: e.to_string() })?;
        if k == 0 {
            break;
        }
        n += k as u64;
        if n > pin.size {
            return Err(FetchError::WrongSize { name: pin.name, got: n, expected: pin.size });
        }
        h.update(&buf[..k]);
        out.write_all(&buf[..k]).map_err(io(pin.name))?;
        progress(n, pin.size);
    }
    if n != pin.size {
        return Err(FetchError::WrongSize { name: pin.name, got: n, expected: pin.size });
    }
    if hex(&h.finalize()) != pin.sha256 {
        return Err(FetchError::WrongHash { name: pin.name });
    }
    out.sync_all().map_err(io(pin.name))?;
    Ok(())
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

/// Copies the verified driver and licence to `<boot>/pockette/libmali/`, reads each copy back and checks its hash,
/// then writes `SOURCE.txt` last. `boot` is the mounted boot drive of the card the user chose. A copy is written
/// under a temporary name and renamed, so a pulled card leaves no half file under the real name.
pub fn write_to_card(boot: &Path, blob: &Path, eula: &Path) -> Result<PathBuf, FetchError> {
    write_files(boot, &[(&EULA, eula), (&BLOB, blob)], &source_text())
}

fn write_files(boot: &Path, files: &[(&Pin, &Path)], source: &str) -> Result<PathBuf, FetchError> {
    for (pin, src) in files {
        if !is_verified(pin, src) {
            return Err(FetchError::WrongHash { name: pin.name });
        }
    }
    let dir = boot.join(CARD_DIR);
    fs::create_dir_all(&dir).map_err(io("the folder on the card"))?;
    // SOURCE.txt marks a complete folder: take it away first, so a failure below leaves an incomplete-looking folder
    let _ = fs::remove_file(dir.join(SOURCE_FILE));
    for (pin, src) in files {
        let tmp = dir.join(format!("{}.tmp", pin.name));
        let dest = dir.join(pin.name);
        let what = || format!("{} to the card", pin.name);
        fs::copy(src, &tmp).map_err(io(what()))?;
        File::open(&tmp).and_then(|f| f.sync_all()).map_err(io(what()))?;
        fs::rename(&tmp, &dest).map_err(io(what()))?;
        if !is_verified(pin, &dest) {
            return Err(FetchError::CardMismatch { name: pin.name });
        }
    }
    let mut f = File::create(dir.join(SOURCE_FILE)).map_err(io("SOURCE.txt to the card"))?;
    f.write_all(source.as_bytes()).and_then(|_| f.sync_all()).map_err(io("SOURCE.txt to the card"))?;
    Ok(dir)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::BufRead;
    use std::net::TcpListener;

    fn sha(b: &[u8]) -> String {
        hex(&Sha256::digest(b))
    }

    /// A one-thread HTTP server: path -> (status, body, declared length). Serves until the test ends.
    fn server(routes: Vec<(&'static str, u16, Vec<u8>, Option<usize>)>) -> String {
        let l = TcpListener::bind("127.0.0.1:0").unwrap();
        let addr = l.local_addr().unwrap();
        std::thread::spawn(move || {
            for s in l.incoming() {
                let Ok(mut s) = s else { continue };
                let mut r = std::io::BufReader::new(s.try_clone().unwrap());
                let mut line = String::new();
                if r.read_line(&mut line).is_err() {
                    continue;
                }
                let path = line.split_whitespace().nth(1).unwrap_or("").to_string();
                loop {
                    let mut h = String::new();
                    if r.read_line(&mut h).unwrap_or(0) == 0 || h == "\r\n" {
                        break;
                    }
                }
                let (status, body, len) = routes.iter().find(|r| r.0 == path).map(|r| (r.1, r.2.clone(), r.3)).unwrap_or((404, b"no".to_vec(), None));
                let len = len.unwrap_or(body.len());
                let _ = write!(s, "HTTP/1.1 {status} X\r\nContent-Length: {len}\r\nConnection: close\r\n\r\n");
                let _ = s.write_all(&body);
            }
        });
        format!("http://{addr}")
    }

    fn tmp(name: &str) -> PathBuf {
        let d = std::env::temp_dir().join(format!("pk-libmali-{}-{name}", std::process::id()));
        let _ = fs::remove_dir_all(&d);
        fs::create_dir_all(&d).unwrap();
        d
    }

    fn leak(s: String) -> &'static str {
        Box::leak(s.into_boxed_str())
    }

    fn pin_for(body: &[u8]) -> Pin {
        Pin { name: "blob.so", url: "unused", size: body.len() as u64, sha256: leak(sha(body)) }
    }

    fn no() -> AtomicBool {
        AtomicBool::new(false)
    }

    #[test]
    fn pins_are_well_formed() {
        for p in [BLOB, EULA] {
            assert_eq!(p.sha256.len(), 64);
            assert!(p.sha256.bytes().all(|c| c.is_ascii_hexdigit() && !c.is_ascii_uppercase()));
            assert!(p.url.contains(SOURCE_COMMIT) && p.url.starts_with("https://"));
            assert!(p.url.ends_with(p.name) || p.name == EULA.name);
        }
        let t = source_text();
        assert!(t.contains(BLOB.sha256) && t.contains(EULA.sha256) && t.contains(SOURCE_COMMIT));
    }

    #[test]
    fn fetches_verifies_and_reuses() {
        let body = b"pretend driver".repeat(10_000);
        let pin = pin_for(&body);
        let base = server(vec![("/ok", 200, body.clone(), None)]);
        let dir = tmp("ok");
        let mut last = (0, 0);
        let p = fetch_from(&pin, &format!("{base}/ok"), &dir, &mut |d, t| last = (d, t), &no()).unwrap();
        assert_eq!(fs::read(&p).unwrap(), body);
        assert_eq!(last, (pin.size, pin.size));
        assert!(!dir.join("blob.so.part").exists());
        // second time: no server needed
        let p2 = fetch_from(&pin, "http://127.0.0.1:9/none", &dir, &mut |_, _| {}, &no()).unwrap();
        assert_eq!(p, p2);
    }

    #[test]
    fn wrong_hash_leaves_nothing() {
        let body = b"good".to_vec();
        let pin = pin_for(&body);
        let base = server(vec![("/bad", 200, b"evil".to_vec(), None)]);
        let dir = tmp("hash");
        let e = fetch_from(&pin, &format!("{base}/bad"), &dir, &mut |_, _| {}, &no()).unwrap_err();
        assert!(matches!(e, FetchError::WrongHash { .. }), "{e}");
        assert!(!dir.join("blob.so").exists() && !dir.join("blob.so.part").exists());
    }

    #[test]
    fn too_long_and_too_short_are_refused() {
        let pin = pin_for(b"12345");
        let base = server(vec![("/long", 200, b"1234567890".to_vec(), None), ("/short", 200, b"123".to_vec(), None)]);
        let dir = tmp("size");
        for path in ["/long", "/short"] {
            let e = fetch_from(&pin, &format!("{base}{path}"), &dir, &mut |_, _| {}, &no()).unwrap_err();
            assert!(matches!(e, FetchError::WrongSize { .. }), "{path}: {e}");
            assert!(!dir.join("blob.so").exists());
        }
    }

    #[test]
    fn truncated_body_is_an_error() {
        let pin = pin_for(b"0123456789");
        let base = server(vec![("/cut", 200, b"01234".to_vec(), Some(10))]);
        let e = fetch_from(&pin, &format!("{base}/cut"), &tmp("cut"), &mut |_, _| {}, &no()).unwrap_err();
        assert!(matches!(e, FetchError::Network { .. } | FetchError::WrongSize { .. }), "{e}");
    }

    #[test]
    fn http_error_and_no_server() {
        let pin = pin_for(b"x");
        let base = server(vec![]);
        let e = fetch_from(&pin, &format!("{base}/missing"), &tmp("404"), &mut |_, _| {}, &no()).unwrap_err();
        assert!(matches!(e, FetchError::Http { status: 404, .. }), "{e}");
        let e = fetch_from(&pin, "http://127.0.0.1:9/x", &tmp("down"), &mut |_, _| {}, &no()).unwrap_err();
        assert!(matches!(e, FetchError::Network { .. }), "{e}");
        assert!(e.to_string().contains("works without it"));
    }

    #[test]
    fn cancel_stops_and_cleans_up() {
        let body = vec![7u8; 1 << 20];
        let pin = pin_for(&body);
        let base = server(vec![("/big", 200, body, None)]);
        let dir = tmp("cancel");
        let stop = AtomicBool::new(true);
        let e = fetch_from(&pin, &format!("{base}/big"), &dir, &mut |_, _| {}, &stop).unwrap_err();
        assert!(matches!(e, FetchError::Cancelled));
        assert!(fs::read_dir(&dir).unwrap().next().is_none());
    }

    #[test]
    fn write_to_card_refuses_unverified_files() {
        let src = tmp("src");
        fs::write(src.join("a"), b"not the driver").unwrap();
        fs::write(src.join("b"), b"not the licence").unwrap();
        let boot = tmp("boot");
        let e = write_to_card(&boot, &src.join("a"), &src.join("b")).unwrap_err();
        assert!(matches!(e, FetchError::WrongHash { .. }));
        assert!(!boot.join(CARD_DIR).exists());
    }

    #[test]
    fn write_files_copies_verifies_and_marks_complete() {
        let src = tmp("wsrc");
        fs::write(src.join("d"), b"driver bytes").unwrap();
        fs::write(src.join("l"), b"licence text").unwrap();
        let (pd, pl) = (Pin { name: "drv.so", ..pin_for(b"driver bytes") }, Pin { name: "LICENCE.txt", ..pin_for(b"licence text") });
        let boot = tmp("wboot");
        // a stale SOURCE.txt and a leftover from a pulled card
        fs::create_dir_all(boot.join(CARD_DIR)).unwrap();
        fs::write(boot.join(CARD_DIR).join(SOURCE_FILE), b"old").unwrap();
        let dir = write_files(&boot, &[(&pl, &src.join("l")), (&pd, &src.join("d"))], "new\n").unwrap();
        assert_eq!(fs::read(dir.join("drv.so")).unwrap(), b"driver bytes");
        assert_eq!(fs::read(dir.join("LICENCE.txt")).unwrap(), b"licence text");
        assert_eq!(fs::read_to_string(dir.join(SOURCE_FILE)).unwrap(), "new\n");
        let names: Vec<_> = fs::read_dir(&dir).unwrap().map(|e| e.unwrap().file_name().into_string().unwrap()).collect();
        assert!(names.iter().all(|n| !n.ends_with(".tmp")), "{names:?}");
    }

    /// Downloads the real pins (60 MB) and writes them to a fake boot drive: `cargo test -- --ignored`.
    #[test]
    #[ignore]
    fn real_pins_download_and_write() {
        let cache = tmp("real-cache");
        let eula = fetch(&EULA, &cache, &mut |_, _| {}, &no()).unwrap();
        assert!(fs::read_to_string(&eula).unwrap().starts_with("LES-PRE-20769"));
        let blob = fetch(&BLOB, &cache, &mut |_, _| {}, &no()).unwrap();
        let boot = tmp("real-boot");
        let dir = write_to_card(&boot, &blob, &eula).unwrap();
        assert!(is_verified(&BLOB, &dir.join(BLOB.name)) && is_verified(&EULA, &dir.join(EULA.name)));
        assert_eq!(fs::read_to_string(dir.join(SOURCE_FILE)).unwrap(), source_text());
    }
}
