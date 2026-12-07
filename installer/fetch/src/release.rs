//! A Pockette release: its `SHA256SUMS` is signed with the release key (minisign, Ed25519), and every file the
//! installer takes from the release must match its line there. The list and its signature are fetched fresh each
//! time and checked before anything in them is trusted; a file is used only after its hash matches the signed list.
//!
//! The release is signed on the maintainer's machine:
//!     minisign -S -s <secret key> -m SHA256SUMS -t "pockette <version>"
//! and `SHA256SUMS` and `SHA256SUMS.minisig` are uploaded with the release's files.

use crate::{download, io, Expect, FetchError};
use std::fs;
use std::path::{Path, PathBuf};
use std::sync::atomic::AtomicBool;

/// The release key's public half: the second line of minisign's `.pub` file, an Ed25519 key (`minisign -G -E`; made
/// by the maintainer 2026-12-07). The secret half never leaves the maintainer's machine. minisign 2's default SLH-DSA
/// keys are not readable by any Rust verifier yet.
pub const RELEASE_PUBLIC_KEY: Option<&str> = Some("RWRG8eWh22vFfpBZV9+BKTX+CofRl412FE0I6Jd0rm4DpN8Jx13Rlrb7");

pub const LIST: &str = "SHA256SUMS";
pub const SIGNATURE: &str = "SHA256SUMS.minisig";
const LIST_LIMIT: u64 = 64 * 1024;
const SIGNATURE_LIMIT: u64 = 4 * 1024;
/// No release file is larger than this (an image is a few GB at most).
pub const FILE_LIMIT: u64 = 16 * 1024 * 1024 * 1024;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Entry {
    pub name: String,
    /// Lower-case hex.
    pub sha256: String,
}

#[derive(Debug, Clone)]
pub struct Release {
    /// The signed ("trusted") comment, e.g. `pockette 0.1.0`: safe to show, as the signature covers it.
    pub comment: String,
    pub files: Vec<Entry>,
}

impl Release {
    pub fn entry(&self, name: &str) -> Option<&Entry> {
        self.files.iter().find(|e| e.name == name)
    }
}

/// Fetches and checks the release at `base_url` (the folder that holds `SHA256SUMS`) with the built-in key.
pub fn fetch_release(base_url: &str, dir: &Path, cancel: &AtomicBool) -> Result<Release, FetchError> {
    fetch_release_with(RELEASE_PUBLIC_KEY.ok_or(FetchError::NoReleaseKey)?, base_url, dir, cancel)
}

/// [`fetch_release`] with a given public key (base64).
pub fn fetch_release_with(public_key: &str, base_url: &str, dir: &Path, cancel: &AtomicBool) -> Result<Release, FetchError> {
    let base = base_url.trim_end_matches('/');
    let list = download(&format!("{base}/{LIST}"), &Expect { name: LIST, sha256: None, size: None, limit: LIST_LIMIT }, dir, &mut |_, _| {}, cancel)?;
    let sig = download(&format!("{base}/{SIGNATURE}"), &Expect { name: SIGNATURE, sha256: None, size: None, limit: SIGNATURE_LIMIT }, dir, &mut |_, _| {}, cancel)?;
    let checked = check(public_key, &list, &sig);
    if checked.is_err() {
        // never leave an unchecked list where it could be mistaken for a checked one
        let _ = fs::remove_file(&list);
        let _ = fs::remove_file(&sig);
    }
    checked
}

/// Checks a downloaded list against its signature and reads it.
pub fn check(public_key: &str, list: &Path, sig: &Path) -> Result<Release, FetchError> {
    let bad = |detail: String| FetchError::BadSignature { detail };
    let pk = minisign_verify::PublicKey::from_base64(public_key.trim()).map_err(|e| bad(format!("the installer's key is unreadable ({e})")))?;
    let sig_text = fs::read_to_string(sig).map_err(|_| bad("the signature file is unreadable".into()))?;
    let signature = minisign_verify::Signature::decode(&sig_text).map_err(|e| bad(format!("the signature file is unreadable ({e})")))?;
    let bytes = fs::read(list).map_err(crate::io(LIST))?;
    pk.verify(&bytes, &signature, false).map_err(|e| bad(e.to_string()))?;
    let text = String::from_utf8(bytes).map_err(|_| FetchError::BadList { detail: "not text".into() })?;
    Ok(Release { comment: signature.trusted_comment().to_string(), files: parse_list(&text)? })
}

/// Reads `sha256sum` output: `<64 hex>  <name>` (or ` *<name>`) a line. Names are plain file names, unique.
pub fn parse_list(text: &str) -> Result<Vec<Entry>, FetchError> {
    let bad = |detail: String| FetchError::BadList { detail };
    let mut files: Vec<Entry> = Vec::new();
    for (i, line) in text.lines().enumerate() {
        let line = line.trim_end_matches('\r');
        if line.trim().is_empty() {
            continue;
        }
        let n = i + 1;
        let (hash, rest) = line.split_at_checked(64).ok_or_else(|| bad(format!("line {n} is too short")))?;
        if !hash.bytes().all(|c| c.is_ascii_hexdigit()) {
            return Err(bad(format!("line {n} has no checksum")));
        }
        let name = rest.strip_prefix("  ").or_else(|| rest.strip_prefix(" *")).ok_or_else(|| bad(format!("line {n} is not a checksum line")))?;
        let plain = !name.is_empty()
            && !name.starts_with('.')
            && !name.contains(['/', '\\', ':'])
            && !name.chars().any(|c| c.is_control());
        if !plain {
            return Err(bad(format!("line {n} names a file outside the release")));
        }
        if files.iter().any(|e| e.name == name) {
            return Err(bad(format!("{name} is listed twice")));
        }
        files.push(Entry { name: name.into(), sha256: hash.to_ascii_lowercase() });
    }
    if files.is_empty() {
        return Err(bad("it lists no files".into()));
    }
    Ok(files)
}

/// Downloads `name` from a checked release into `dir` (or reuses a matching copy) and checks it against the list.
pub fn fetch_file(release: &Release, base_url: &str, name: &str, dir: &Path, progress: &mut dyn FnMut(u64, u64), cancel: &AtomicBool) -> Result<PathBuf, FetchError> {
    let e = release.entry(name).ok_or_else(|| FetchError::NotInRelease { name: name.into() })?;
    let url = format!("{}/{}", base_url.trim_end_matches('/'), e.name);
    download(&url, &Expect { name: &e.name, sha256: Some(&e.sha256), size: None, limit: FILE_LIMIT }, dir, progress, cancel)
}

/// This repository's releases: the Atom feed lists every release, pre-releases included, newest first.
pub const RELEASES: &str = "https://github.com/joashchee/pockette/releases";
const FEED_LIMIT: u64 = 1024 * 1024;

/// The newest release's tag in a GitHub releases Atom feed (the first `/releases/tag/<tag>` link), if any. The tag only
/// says where to look: what is trusted is the signed list fetched from there.
pub fn newest_tag(feed: &str) -> Option<String> {
    let at = feed.find("/releases/tag/")? + "/releases/tag/".len();
    let tag: String = feed[at..].chars().take_while(|c| c.is_ascii_alphanumeric() || matches!(c, '.' | '-' | '_' | '+')).collect();
    (!tag.is_empty() && tag.len() <= 64 && !tag.starts_with('.')).then_some(tag)
}

/// A release found from the feed: its tag, the folder its files download from, and its checked list.
#[derive(Debug, Clone)]
pub struct Newest {
    pub tag: String,
    pub base_url: String,
    pub release: Release,
}

/// Finds the newest release under `releases` (normally [`RELEASES`]) and fetches and checks its signed list into `dir`.
pub fn fetch_newest_with(public_key: &str, releases: &str, dir: &Path, cancel: &AtomicBool) -> Result<Newest, FetchError> {
    let releases = releases.trim_end_matches('/');
    let feed = download(&format!("{releases}.atom"), &Expect { name: "releases.atom", sha256: None, size: None, limit: FEED_LIMIT }, dir, &mut |_, _| {}, cancel)?;
    let text = fs::read_to_string(&feed).map_err(io("the list of releases"))?;
    let _ = fs::remove_file(&feed);
    let tag = newest_tag(&text).ok_or(FetchError::NoRelease)?;
    let base_url = format!("{releases}/download/{tag}");
    let release = fetch_release_with(public_key, &base_url, dir, cancel)?;
    Ok(Newest { tag, base_url, release })
}

/// [`fetch_newest_with`] with the built-in key and this repository.
pub fn fetch_newest(dir: &Path, cancel: &AtomicBool) -> Result<Newest, FetchError> {
    fetch_newest_with(RELEASE_PUBLIC_KEY.ok_or(FetchError::NoReleaseKey)?, RELEASES, dir, cancel)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::testutil::*;
    use std::io::Cursor;

    /// A throwaway key pair, its public key in base64, and a signer.
    struct Keys {
        pk: minisign::PublicKey,
        sk: minisign::SecretKey,
    }

    impl Keys {
        fn new() -> Self {
            let minisign::KeyPair { pk, sk } = minisign::KeyPair::generate_unencrypted_keypair().unwrap();
            Keys { pk, sk }
        }
        fn public(&self) -> String {
            self.pk.to_base64()
        }
        fn sign(&self, data: &[u8], comment: &str) -> Vec<u8> {
            minisign::sign(Some(&self.pk), &self.sk, Cursor::new(data), Some(comment), Some("test")).unwrap().to_string().into_bytes()
        }
    }

    fn sums(files: &[(&str, &[u8])]) -> String {
        files.iter().map(|(n, b)| format!("{}  {n}\n", sha(b))).collect()
    }

    #[test]
    fn the_release_key_is_readable_and_others_are_refused() {
        let key = RELEASE_PUBLIC_KEY.expect("the release key is set");
        minisign_verify::PublicKey::from_base64(key).expect("the release key parses");
        // a list signed by another key is refused under the release key
        let other = Keys::new();
        let list = sums(&[("a.img", b"a")]);
        let base = server(vec![route("/o/SHA256SUMS", list.as_bytes()), route("/o/SHA256SUMS.minisig", &other.sign(list.as_bytes(), "pockette 0.1.0"))]);
        let e = fetch_release(&format!("{base}/o"), &tmp("rel-other"), &no()).unwrap_err();
        assert!(matches!(e, FetchError::BadSignature { .. }), "{e}");
    }

    /// Checks a real signed list with the built-in key: `POCKETTE_RELEASE_DIR=<folder with SHA256SUMS and
    /// SHA256SUMS.minisig> cargo test real_release_signature -- --ignored --nocapture`.
    #[test]
    #[ignore]
    fn real_release_signature() {
        let dir = PathBuf::from(std::env::var("POCKETTE_RELEASE_DIR").expect("set POCKETTE_RELEASE_DIR"));
        let rel = check(RELEASE_PUBLIC_KEY.unwrap(), &dir.join(LIST), &dir.join(SIGNATURE)).unwrap();
        println!("signed comment: {}; files: {:?}", rel.comment, rel.files.iter().map(|e| &e.name).collect::<Vec<_>>());
    }

    #[test]
    fn signed_release_fetches_and_checks_files() {
        let keys = Keys::new();
        let image = b"pretend image".repeat(1000);
        let list = sums(&[("pockette-0.1.0.img.xz", &image), ("NOTICE", b"notice")]);
        let base = server(vec![
            route("/r/SHA256SUMS", list.as_bytes()),
            route("/r/SHA256SUMS.minisig", &keys.sign(list.as_bytes(), "pockette 0.1.0")),
            route("/r/pockette-0.1.0.img.xz", &image),
            route("/r/NOTICE", b"tampered"),
        ]);
        let dir = tmp("rel-ok");
        let rel = fetch_release_with(&keys.public(), &format!("{base}/r/"), &dir, &no()).unwrap();
        assert_eq!(rel.comment, "pockette 0.1.0");
        assert_eq!(rel.files.len(), 2);
        let p = fetch_file(&rel, &format!("{base}/r"), "pockette-0.1.0.img.xz", &dir, &mut |_, _| {}, &no()).unwrap();
        assert_eq!(fs::read(p).unwrap(), image);
        // a file that does not match the signed list is refused
        let e = fetch_file(&rel, &format!("{base}/r"), "NOTICE", &dir, &mut |_, _| {}, &no()).unwrap_err();
        assert!(matches!(e, FetchError::WrongHash { .. }), "{e}");
        let e = fetch_file(&rel, &format!("{base}/r"), "other.img", &dir, &mut |_, _| {}, &no()).unwrap_err();
        assert!(matches!(e, FetchError::NotInRelease { .. }));
    }

    #[test]
    fn tampered_list_or_wrong_key_is_refused_and_removed() {
        let keys = Keys::new();
        let list = sums(&[("a.img", b"a")]);
        let sig = keys.sign(list.as_bytes(), "pockette 0.1.0");
        let evil = sums(&[("a.img", b"evil")]);
        let base = server(vec![
            route("/t/SHA256SUMS", evil.as_bytes()),
            route("/t/SHA256SUMS.minisig", &sig),
            route("/k/SHA256SUMS", list.as_bytes()),
            route("/k/SHA256SUMS.minisig", &sig),
            route("/g/SHA256SUMS", list.as_bytes()),
            route("/g/SHA256SUMS.minisig", b"not a signature"),
        ]);
        for (path, key) in [("t", keys.public()), ("k", Keys::new().public()), ("g", keys.public())] {
            let dir = tmp(&format!("rel-bad-{path}"));
            let e = fetch_release_with(&key, &format!("{base}/{path}"), &dir, &no()).unwrap_err();
            assert!(matches!(e, FetchError::BadSignature { .. }), "{path}: {e}");
            assert!(!dir.join(LIST).exists() && !dir.join(SIGNATURE).exists(), "{path}");
        }
    }

    #[test]
    fn missing_signature_is_an_error() {
        let keys = Keys::new();
        let list = sums(&[("a.img", b"a")]);
        let base = server(vec![route("/m/SHA256SUMS", list.as_bytes())]);
        let e = fetch_release_with(&keys.public(), &format!("{base}/m"), &tmp("rel-miss"), &no()).unwrap_err();
        assert!(matches!(e, FetchError::Http { status: 404, .. }), "{e}");
    }

    #[test]
    fn list_parsing() {
        let h = "a".repeat(64);
        let ok = parse_list(&format!("{h}  one.img\r\n\n{} *two.txt\n", "B".repeat(64))).unwrap();
        assert_eq!(ok, vec![Entry { name: "one.img".into(), sha256: h.clone() }, Entry { name: "two.txt".into(), sha256: "b".repeat(64) }]);
        for bad in [
            String::new(),
            format!("{h}  ../etc/passwd"),
            format!("{h}  sub/file"),
            format!("{h}  .hidden"),
            format!("{h} one.img"),
            format!("{}  one.img", "z".repeat(64)),
            "short  one.img".to_string(),
            format!("{h}  a\n{h}  a"),
        ] {
            assert!(matches!(parse_list(&bad), Err(FetchError::BadList { .. })), "{bad:?}");
        }
    }

    #[test]
    fn newest_tag_is_the_first_link() {
        let feed = r#"<feed><entry><link rel="alternate" type="text/html" href="https://github.com/o/pockette/releases/tag/v0.1.1"/></entry>
<entry><link href="https://github.com/o/pockette/releases/tag/v0.1.0"/></entry></feed>"#;
        assert_eq!(newest_tag(feed).as_deref(), Some("v0.1.1"));
        assert_eq!(newest_tag("<feed></feed>"), None);
        assert_eq!(newest_tag("x/releases/tag/\"/>"), None);
        assert_eq!(newest_tag("x/releases/tag/../../evil\""), None);
    }

    #[test]
    fn newest_release_is_found_and_checked() {
        let keys = Keys::new();
        let image = b"pretend image".repeat(100);
        let list = sums(&[("pockette-0.1.1.img", &image)]);
        let feed = br#"<feed><entry><link href="https://github.com/o/pockette/releases/tag/v0.1.1"/></entry></feed>"#;
        let base = server(vec![
            route("/r.atom", feed),
            route("/r/download/v0.1.1/SHA256SUMS", list.as_bytes()),
            route("/r/download/v0.1.1/SHA256SUMS.minisig", &keys.sign(list.as_bytes(), "pockette 0.1.1")),
            route("/r/download/v0.1.1/pockette-0.1.1.img", &image),
        ]);
        let dir = tmp("newest");
        let n = fetch_newest_with(&keys.public(), &format!("{base}/r/"), &dir, &no()).unwrap();
        assert_eq!((n.tag.as_str(), n.release.comment.as_str()), ("v0.1.1", "pockette 0.1.1"));
        assert!(!dir.join("releases.atom").exists());
        let p = fetch_file(&n.release, &n.base_url, "pockette-0.1.1.img", &dir, &mut |_, _| {}, &no()).unwrap();
        assert_eq!(fs::read(p).unwrap(), image);
        // a feed with no release, and a release signed by another key
        let empty = server(vec![route("/r.atom", b"<feed></feed>")]);
        assert!(matches!(fetch_newest_with(&keys.public(), &format!("{empty}/r"), &tmp("newest-none"), &no()), Err(FetchError::NoRelease)));
        let other = Keys::new();
        assert!(matches!(fetch_newest_with(&other.public(), &format!("{base}/r"), &tmp("newest-bad"), &no()), Err(FetchError::BadSignature { .. })));
    }
}
