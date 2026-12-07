//! The Pockette installer's downloads. Nothing is used until it is checked: a file is fetched to a `.part` file,
//! checked for size and SHA-256, and only then renamed, so a folder never holds a wrong file under its real name.
//!
//! - [`libmali`]: Arm's Mali-G31 driver and its licence, pinned by hash (the opt-in "Faster graphics" step).
//! - [`release`]: a Pockette release, through its `SHA256SUMS` signed with the release key (minisign, Ed25519).
//!
//! Every error is written for the user: what happened and what to do. The installer shows it until acknowledged.

pub mod libmali;
pub mod release;

use sha2::{Digest, Sha256};
use std::fmt::Write as _;
use std::fs::{self, File};
use std::io::{Read, Write};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};
use std::time::Duration;

/// Errors say what happened and what the user can do.
#[derive(Debug, thiserror::Error)]
pub enum FetchError {
    #[error("Could not download {name}: {detail}. Check the internet connection and try again.")]
    Network { name: String, detail: String },
    #[error("The server refused {name} (HTTP {status}). Try again later.")]
    Http { name: String, status: u16 },
    #[error("{name} did not match the expected file (size {got} bytes, expected {expected}). Nothing was kept; try again later.")]
    WrongSize { name: String, got: u64, expected: u64 },
    #[error("{name} is larger than it can be ({limit} bytes at most). Nothing was kept; try again later.")]
    TooLarge { name: String, limit: u64 },
    #[error("{name} did not match the expected file (its checksum differs). Nothing was kept; try again later.")]
    WrongHash { name: String },
    #[error("Stopped. Nothing was kept.")]
    Cancelled,
    #[error("Could not save {what}: {source}. Check that there is space and try again.")]
    Io { what: String, source: std::io::Error },
    #[error("The copy of {name} on the card does not match what was downloaded. Take the card out, put it back and try again.")]
    CardMismatch { name: String },
    #[error("This release's signature is not Pockette's: {detail}. Nothing from it was used. Try again later, and do not use files from it.")]
    BadSignature { detail: String },
    #[error("This release's file list could not be read ({detail}). Nothing from it was used; try again later.")]
    BadList { detail: String },
    #[error("{name} is not part of this release.")]
    NotInRelease { name: String },
    #[error("This build of the installer cannot check Pockette's releases yet, so it does not download them.")]
    NoReleaseKey,
    #[error("No Pockette release has been published yet. Choose an image file instead.")]
    NoRelease,
}

pub(crate) fn io(what: impl Into<String>) -> impl FnOnce(std::io::Error) -> FetchError {
    let what = what.into();
    move |source| FetchError::Io { what, source }
}

pub(crate) fn hex(bytes: &[u8]) -> String {
    let mut s = String::with_capacity(bytes.len() * 2);
    for b in bytes {
        let _ = write!(s, "{b:02x}");
    }
    s
}

/// SHA-256 (lower-case hex) and size of a file, or `None` if it is absent.
pub fn hash_file(path: &Path) -> Result<Option<(u64, String)>, std::io::Error> {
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

/// What a download must turn out to be.
#[derive(Debug, Clone, Copy)]
pub struct Expect<'a> {
    /// The file's name, in the folder and in messages.
    pub name: &'a str,
    /// Lower-case hex; `None` only for a file checked another way (a signed list and its signature).
    pub sha256: Option<&'a str>,
    /// The exact size, when known.
    pub size: Option<u64>,
    /// Never read more than this.
    pub limit: u64,
}

impl Expect<'_> {
    /// True when `path` already holds this file (needs a hash).
    pub fn matches(&self, path: &Path) -> bool {
        let Some(want) = self.sha256 else { return false };
        matches!(hash_file(path), Ok(Some((n, h))) if h == want && self.size.is_none_or(|s| s == n))
    }
}

/// Downloads `url` into `dir` as `want.name` and returns its path. A file already there that matches is reused. The
/// download goes to a `.part` file and is renamed only once checked. `progress(done, total)` is called as bytes arrive
/// (`total` is the expected size, or the server's length, or 0 when neither is known); setting `cancel` stops it.
pub fn download(url: &str, want: &Expect, dir: &Path, progress: &mut dyn FnMut(u64, u64), cancel: &AtomicBool) -> Result<PathBuf, FetchError> {
    let dest = dir.join(want.name);
    if want.matches(&dest) {
        let n = want.size.unwrap_or(0);
        progress(n, n);
        return Ok(dest);
    }
    fs::create_dir_all(dir).map_err(io("the download folder"))?;
    let part = dir.join(format!("{}.part", want.name));
    let result = download_to(url, want, &part, progress, cancel);
    if result.is_err() {
        let _ = fs::remove_file(&part);
    }
    result?;
    fs::rename(&part, &dest).map_err(io(want.name))?;
    Ok(dest)
}

fn download_to(url: &str, want: &Expect, part: &Path, progress: &mut dyn FnMut(u64, u64), cancel: &AtomicBool) -> Result<(), FetchError> {
    let name = || want.name.to_string();
    let agent: ureq::Agent = ureq::Agent::config_builder()
        .timeout_connect(Some(Duration::from_secs(20)))
        .timeout_recv_body(Some(Duration::from_secs(60)))
        .build()
        .into();
    let resp = agent.get(url).call().map_err(|e| match e {
        ureq::Error::StatusCode(status) => FetchError::Http { name: name(), status },
        other => FetchError::Network { name: name(), detail: other.to_string() },
    })?;
    let declared = resp.headers().get("content-length").and_then(|v| v.to_str().ok()).and_then(|v| v.parse::<u64>().ok());
    let cap = want.size.unwrap_or(want.limit).min(want.limit);
    if let Some(d) = declared {
        if d > want.limit {
            return Err(FetchError::TooLarge { name: name(), limit: want.limit });
        }
    }
    let total = want.size.or(declared).unwrap_or(0);
    // read at most one byte past what is allowed, so a wrong or endless body stops early
    let mut body = resp.into_body().into_reader().take(cap + 1);
    let mut out = File::create(part).map_err(io(want.name))?;
    let mut h = Sha256::new();
    let mut buf = vec![0u8; 1 << 16];
    let mut n = 0u64;
    progress(0, total);
    loop {
        if cancel.load(Ordering::Relaxed) {
            return Err(FetchError::Cancelled);
        }
        let k = body.read(&mut buf).map_err(|e| FetchError::Network { name: name(), detail: e.to_string() })?;
        if k == 0 {
            break;
        }
        n += k as u64;
        if n > cap {
            return Err(match want.size {
                Some(expected) if expected <= want.limit => FetchError::WrongSize { name: name(), got: n, expected },
                _ => FetchError::TooLarge { name: name(), limit: want.limit },
            });
        }
        h.update(&buf[..k]);
        out.write_all(&buf[..k]).map_err(io(want.name))?;
        progress(n, total);
    }
    if let Some(expected) = want.size.or(declared) {
        if n != expected {
            return Err(FetchError::WrongSize { name: name(), got: n, expected });
        }
    }
    if let Some(sha) = want.sha256 {
        if hex(&h.finalize()) != sha {
            return Err(FetchError::WrongHash { name: name() });
        }
    }
    out.sync_all().map_err(io(want.name))?;
    Ok(())
}

/// Copies already-checked files into `dir` (on the card), each under a temporary name then renamed, reads each copy
/// back against its hash, and writes `marker` (name, text) last so a reader only sees a complete folder.
pub fn copy_checked(dir: &Path, files: &[(Expect, &Path)], marker: (&str, &str)) -> Result<PathBuf, FetchError> {
    for (want, src) in files {
        if !want.matches(src) {
            return Err(FetchError::WrongHash { name: want.name.into() });
        }
    }
    fs::create_dir_all(dir).map_err(io("the folder on the card"))?;
    // the marker means "complete": take it away first, so a failure below leaves an incomplete-looking folder
    let _ = fs::remove_file(dir.join(marker.0));
    for (want, src) in files {
        let tmp = dir.join(format!("{}.tmp", want.name));
        let dest = dir.join(want.name);
        let what = || format!("{} to the card", want.name);
        fs::copy(src, &tmp).map_err(io(what()))?;
        File::open(&tmp).and_then(|f| f.sync_all()).map_err(io(what()))?;
        fs::rename(&tmp, &dest).map_err(io(what()))?;
        if !want.matches(&dest) {
            return Err(FetchError::CardMismatch { name: want.name.into() });
        }
    }
    let mut f = File::create(dir.join(marker.0)).map_err(io(format!("{} to the card", marker.0)))?;
    f.write_all(marker.1.as_bytes()).and_then(|_| f.sync_all()).map_err(io(format!("{} to the card", marker.0)))?;
    Ok(dir.to_path_buf())
}

#[cfg(test)]
pub(crate) mod testutil {
    use super::*;
    use std::io::BufRead;
    use std::net::TcpListener;

    pub fn sha(b: &[u8]) -> String {
        hex(&Sha256::digest(b))
    }

    pub struct Route {
        pub path: String,
        pub status: u16,
        pub body: Vec<u8>,
        /// A Content-Length different from the body (a cut-off download), or `None` for the body's.
        pub length: Option<usize>,
    }

    pub fn route(path: &str, body: &[u8]) -> Route {
        Route { path: path.into(), status: 200, body: body.to_vec(), length: None }
    }

    /// A one-thread HTTP server for the test's life. Unknown paths are 404.
    pub fn server(routes: Vec<Route>) -> String {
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
                let (status, body, len) = routes.iter().find(|r| r.path == path).map(|r| (r.status, r.body.clone(), r.length)).unwrap_or((404, b"no".to_vec(), None));
                let len = len.unwrap_or(body.len());
                let _ = write!(s, "HTTP/1.1 {status} X\r\nContent-Length: {len}\r\nConnection: close\r\n\r\n");
                let _ = s.write_all(&body);
            }
        });
        format!("http://{addr}")
    }

    pub fn tmp(name: &str) -> PathBuf {
        let d = std::env::temp_dir().join(format!("pk-fetch-{}-{name}", std::process::id()));
        let _ = fs::remove_dir_all(&d);
        fs::create_dir_all(&d).unwrap();
        d
    }

    pub fn no() -> AtomicBool {
        AtomicBool::new(false)
    }
}

#[cfg(test)]
mod tests {
    use super::testutil::*;
    use super::*;

    fn exact<'a>(name: &'a str, body: &[u8], sha: &'a str) -> Expect<'a> {
        Expect { name, sha256: Some(sha), size: Some(body.len() as u64), limit: 1 << 30 }
    }

    #[test]
    fn downloads_checks_and_reuses() {
        let body = b"pretend driver".repeat(10_000);
        let sha = sha(&body);
        let want = exact("blob.so", &body, &sha);
        let base = server(vec![route("/ok", &body)]);
        let dir = tmp("ok");
        let mut last = (0, 0);
        let p = download(&format!("{base}/ok"), &want, &dir, &mut |d, t| last = (d, t), &no()).unwrap();
        assert_eq!(fs::read(&p).unwrap(), body);
        assert_eq!(last, (body.len() as u64, body.len() as u64));
        assert!(!dir.join("blob.so.part").exists());
        // second time: no server needed
        assert_eq!(download("http://127.0.0.1:9/none", &want, &dir, &mut |_, _| {}, &no()).unwrap(), p);
    }

    #[test]
    fn wrong_hash_keeps_nothing() {
        let sha = sha(b"good");
        let want = exact("blob.so", b"good", &sha);
        let base = server(vec![route("/bad", b"evil")]);
        let dir = tmp("hash");
        let e = download(&format!("{base}/bad"), &want, &dir, &mut |_, _| {}, &no()).unwrap_err();
        assert!(matches!(e, FetchError::WrongHash { .. }), "{e}");
        assert!(!dir.join("blob.so").exists() && !dir.join("blob.so.part").exists());
    }

    #[test]
    fn wrong_sizes_and_limits_are_refused() {
        let sha = sha(b"12345");
        let want = exact("blob.so", b"12345", &sha);
        let base = server(vec![route("/long", b"1234567890"), route("/short", b"123")]);
        let dir = tmp("size");
        for path in ["/long", "/short"] {
            let e = download(&format!("{base}{path}"), &want, &dir, &mut |_, _| {}, &no()).unwrap_err();
            assert!(matches!(e, FetchError::WrongSize { .. }), "{path}: {e}");
            assert!(!dir.join("blob.so").exists());
        }
        // no size known, only a limit
        let capped = Expect { name: "list", sha256: None, size: None, limit: 4 };
        let e = download(&format!("{base}/long"), &capped, &dir, &mut |_, _| {}, &no()).unwrap_err();
        assert!(matches!(e, FetchError::TooLarge { .. }), "{e}");
    }

    #[test]
    fn cut_off_body_is_an_error() {
        let sha = sha(b"0123456789");
        let want = exact("blob.so", b"0123456789", &sha);
        let base = server(vec![Route { path: "/cut".into(), status: 200, body: b"01234".to_vec(), length: Some(10) }]);
        let e = download(&format!("{base}/cut"), &want, &tmp("cut"), &mut |_, _| {}, &no()).unwrap_err();
        assert!(matches!(e, FetchError::Network { .. } | FetchError::WrongSize { .. }), "{e}");
    }

    #[test]
    fn http_error_and_no_server() {
        let sha = sha(b"x");
        let want = exact("blob.so", b"x", &sha);
        let base = server(vec![]);
        let e = download(&format!("{base}/missing"), &want, &tmp("404"), &mut |_, _| {}, &no()).unwrap_err();
        assert!(matches!(e, FetchError::Http { status: 404, .. }), "{e}");
        let e = download("http://127.0.0.1:9/x", &want, &tmp("down"), &mut |_, _| {}, &no()).unwrap_err();
        assert!(matches!(e, FetchError::Network { .. }), "{e}");
        assert!(e.to_string().contains("try again"));
    }

    #[test]
    fn cancel_stops_and_cleans_up() {
        let body = vec![7u8; 1 << 20];
        let sha = sha(&body);
        let want = exact("blob.so", &body, &sha);
        let base = server(vec![route("/big", &body)]);
        let dir = tmp("cancel");
        let e = download(&format!("{base}/big"), &want, &dir, &mut |_, _| {}, &AtomicBool::new(true)).unwrap_err();
        assert!(matches!(e, FetchError::Cancelled));
        assert!(fs::read_dir(&dir).unwrap().next().is_none());
    }

    #[test]
    fn copy_checked_refuses_unchecked_and_marks_complete() {
        let src = tmp("csrc");
        fs::write(src.join("d"), b"driver bytes").unwrap();
        fs::write(src.join("l"), b"licence text").unwrap();
        let (sd, sl) = (sha(b"driver bytes"), sha(b"licence text"));
        let (d, l) = (exact("drv.so", b"driver bytes", &sd), exact("LICENCE.txt", b"licence text", &sl));
        let card = tmp("cdst").join("pockette/x");
        fs::create_dir_all(&card).unwrap();
        fs::write(card.join("DONE.txt"), b"old").unwrap();
        // a wrong source is refused before anything is written
        let wrong = exact("drv.so", b"other", &sl);
        assert!(matches!(copy_checked(&card, &[(wrong, &src.join("d"))], ("DONE.txt", "new")).unwrap_err(), FetchError::WrongHash { .. }));
        assert_eq!(fs::read(card.join("DONE.txt")).unwrap(), b"old");
        copy_checked(&card, &[(l, &src.join("l")), (d, &src.join("d"))], ("DONE.txt", "new\n")).unwrap();
        assert_eq!(fs::read(card.join("drv.so")).unwrap(), b"driver bytes");
        assert_eq!(fs::read_to_string(card.join("DONE.txt")).unwrap(), "new\n");
        assert!(fs::read_dir(&card).unwrap().all(|e| !e.unwrap().file_name().to_string_lossy().ends_with(".tmp")));
    }
}
