//! The card flow's platform-free part: what an image file holds, whether it is a signed release, and the write plan
//! that puts it on a card (empty table first, the rest, a full read-back, the real table last; `ansiapps_card::write`).
//! Tested on memory and temporary files; the platform part (listing, opening the raw card, ejecting) is in `lib.rs`.

use ansiapps_card::mbr;
use ansiapps_card::write::{self, Disk, Phase, Plan, Region, Source, Written};
use ansiapps_card::SECTOR;
use pockette_fetch::release::{self, LIST, SIGNATURE};
use serde::Serialize;
use std::fs::File;
use std::io::{Read, Seek, SeekFrom};
use std::path::Path;
use std::sync::atomic::AtomicBool;

/// What the page shows about the chosen image.
#[derive(Clone, Debug, Serialize, PartialEq, Eq)]
pub struct ImageInfo {
    pub path: String,
    pub name: String,
    pub size_bytes: u64,
    /// The signed comment (`pockette 0.1.0`) when the image is listed in a signed `SHA256SUMS` beside it and its hash
    /// matches; `None` for a file with no signed list beside it.
    pub release: Option<String>,
}

fn file_name(path: &Path) -> String {
    path.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default()
}

/// Reads the image's partition table and checks the image can be written as it is.
fn table_of(path: &Path) -> Result<([u8; 512], u64), String> {
    let name = file_name(path);
    let mut f = File::open(path).map_err(|e| format!("Could not open {name}: {e}."))?;
    let len = f.metadata().map_err(|e| format!("Could not read {name}: {e}."))?.len();
    if len < 2 * SECTOR || len % SECTOR != 0 {
        return Err(format!("{name} is not a card image (its size is not a whole number of 512-byte sectors)."));
    }
    let mut table = [0u8; 512];
    f.read_exact(&mut table).map_err(|e| format!("Could not read {name}: {e}."))?;
    match mbr::read_entries(&table) {
        Ok(entries) if !entries.is_empty() => Ok((table, len)),
        _ => Err(format!("{name} is not a card image: it has no partition table. Pick the .img file itself (not a compressed .xz or .zip).")),
    }
}

/// Looks at an image the user picked: a card image with a partition table, and, when `SHA256SUMS` and its signature
/// sit beside it, a release signed with `public_key` whose list holds this file with this hash. A signed list that
/// does not check, or does not match the file, is an error, never a quiet "unsigned".
pub fn inspect(path: &Path, public_key: Option<&str>) -> Result<ImageInfo, String> {
    let name = file_name(path);
    let (_, len) = table_of(path)?;
    let dir = path.parent().unwrap_or(Path::new("."));
    let (list, sig) = (dir.join(LIST), dir.join(SIGNATURE));
    let release = if list.exists() && sig.exists() {
        let key = public_key.ok_or("This installer has no release key, so it cannot check the signed list beside the image.")?;
        let rel = release::check(key, &list, &sig).map_err(|e| format!("The signed list beside {name} does not check out: {e}"))?;
        let want = rel.entry(&name).ok_or_else(|| format!("{name} is not in the signed list beside it ({LIST}): it is not part of that release."))?;
        let (_, got) = pockette_fetch::hash_file(path)
            .map_err(|e| format!("Could not read {name}: {e}."))?
            .ok_or_else(|| format!("{name} has gone."))?;
        if got != want.sha256 {
            return Err(format!("{name} is not the file the release signed (its SHA-256 differs): download it again."));
        }
        Some(rel.comment)
    } else {
        None
    };
    Ok(ImageInfo { path: path.to_string_lossy().into_owned(), name, size_bytes: len, release })
}

/// Writes the image to `dev`: its table goes last, everything after sector 0 is one region, read back in full.
pub fn write_image<D: Disk>(
    dev: &mut D,
    image: &Path,
    card_bytes: u64,
    cancel: &AtomicBool,
    progress: &mut dyn FnMut(Phase, &str, u64, u64),
) -> Result<Written, String> {
    let (table, len) = table_of(image)?;
    if len > card_bytes {
        return Err(format!(
            "The card is too small for this image: it holds {} and the image needs {}.",
            size_text(card_bytes),
            size_text(len)
        ));
    }
    let mut f = File::open(image).map_err(|e| format!("Could not open the image: {e}."))?;
    f.seek(SeekFrom::Start(SECTOR)).map_err(|e| format!("Could not read the image: {e}."))?;
    let plan = Plan {
        card_bytes,
        table,
        regions: vec![Region { name: "Pockette".into(), offset: SECTOR, len: len - SECTOR, source: Source::Reader(Box::new(f)) }],
    };
    write::write(dev, plan, cancel, progress).map_err(|e| match e {
        write::WriteError::Cancelled => "Stopped. The card holds an empty partition table now; write it again before using it.".into(),
        e => format!("Writing the card failed: {e}."),
    })
}

/// `62.7 GB`, as the Finder counts (powers of 1000).
pub fn size_text(bytes: u64) -> String {
    let gb = bytes as f64 / 1e9;
    if gb >= 1.0 {
        format!("{gb:.1} GB")
    } else {
        format!("{:.0} MB", bytes as f64 / 1e6)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use ansiapps_card::mbr::Entry;
    use std::io::{Cursor, Write};
    use std::path::PathBuf;
    use std::sync::atomic::Ordering;

    const IMAGE: u64 = 4 << 20; // 8192 sectors

    fn dir(name: &str) -> PathBuf {
        let d = std::env::temp_dir().join(format!("pockette-flow-{name}-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&d);
        std::fs::create_dir_all(&d).unwrap();
        d
    }

    /// A small image laid out like Pockette's: bootloader at sector 64, BOOT and root partitions.
    fn image(d: &Path) -> (PathBuf, Vec<u8>) {
        let e = [
            Entry { number: 1, bootable: true, ptype: 0x0c, start: 2048, sectors: 2048 },
            Entry { number: 2, bootable: false, ptype: 0x83, start: 4096, sectors: 4096 },
        ];
        let mut img: Vec<u8> = (0..IMAGE as usize).map(|i| (i as u8).wrapping_mul(7).wrapping_add(3)).collect();
        img[..512].copy_from_slice(&mbr::build(&[], 0x5eed, &e, IMAGE / SECTOR).unwrap());
        let p = d.join("pockette-test.img");
        File::create(&p).unwrap().write_all(&img).unwrap();
        (p, img)
    }

    fn sha(b: &[u8]) -> String {
        use sha2::{Digest, Sha256};
        Sha256::digest(b).iter().map(|x| format!("{x:02x}")).collect()
    }

    #[test]
    fn an_image_is_written_whole_and_its_table_last() {
        let d = dir("write");
        let (p, img) = image(&d);
        let mut card = vec![0xeeu8; 8 << 20];
        let mut phases = Vec::new();
        let w = write_image(&mut Cursor::new(&mut card), &p, 8 << 20, &AtomicBool::new(false), &mut |ph, _, _, _| {
            if phases.last() != Some(&ph) {
                phases.push(ph)
            }
        })
        .unwrap();
        assert_eq!(&card[..IMAGE as usize], &img[..]);
        assert!(card[IMAGE as usize..].iter().all(|&b| b == 0xee), "nothing past the image is touched");
        assert_eq!(phases, [Phase::Prepare, Phase::Write, Phase::ReadBack, Phase::Table]);
        assert_eq!(w.table_sha256, sha(&img[..512]));
    }

    #[test]
    fn a_card_smaller_than_the_image_is_refused_before_a_byte_is_written() {
        let d = dir("small");
        let (p, _) = image(&d);
        let mut card = vec![0xeeu8; 2 << 20];
        let e = write_image(&mut Cursor::new(&mut card), &p, 2 << 20, &AtomicBool::new(false), &mut |_, _, _, _| {}).unwrap_err();
        assert!(e.contains("too small"), "{e}");
        assert!(card.iter().all(|&b| b == 0xee));
    }

    #[test]
    fn a_stop_leaves_an_empty_table() {
        let d = dir("stop");
        let (p, _) = image(&d);
        let mut card = vec![0xeeu8; 8 << 20];
        let cancel = AtomicBool::new(false);
        let e = write_image(&mut Cursor::new(&mut card), &p, 8 << 20, &cancel, &mut |ph, _, _, _| {
            if ph == Phase::Write {
                cancel.store(true, Ordering::Relaxed)
            }
        })
        .unwrap_err();
        assert!(e.starts_with("Stopped."), "{e}");
        assert_eq!(&card[..512], &mbr::empty()[..]);
    }

    #[test]
    fn not_an_image_is_said_plainly() {
        let d = dir("notimg");
        let p = d.join("notes.txt");
        std::fs::write(&p, vec![b'x'; 4096]).unwrap();
        assert!(inspect(&p, None).unwrap_err().contains("no partition table"));
        let q = d.join("odd.img");
        std::fs::write(&q, vec![0u8; 1000]).unwrap();
        assert!(inspect(&q, None).unwrap_err().contains("not a card image"));
    }

    #[test]
    fn an_image_with_no_signed_list_is_unsigned() {
        let d = dir("unsigned");
        let (p, _) = image(&d);
        let info = inspect(&p, Some("RWQf6LRCGA9i53mlYecO4IzT51TGPpvWucNSCh1CBM0QTaLn73Y7GFO3")).unwrap();
        assert_eq!(info.release, None);
        assert_eq!(info.size_bytes, IMAGE);
        assert_eq!(info.name, "pockette-test.img");
    }

    #[test]
    fn a_bad_signed_list_beside_the_image_is_an_error_not_unsigned() {
        let d = dir("badsig");
        let (p, img) = image(&d);
        std::fs::write(d.join(LIST), format!("{}  pockette-test.img\n", sha(&img))).unwrap();
        std::fs::write(d.join(SIGNATURE), "untrusted comment: not a signature\nAAAA\n").unwrap();
        let e = inspect(&p, Some("RWQf6LRCGA9i53mlYecO4IzT51TGPpvWucNSCh1CBM0QTaLn73Y7GFO3")).unwrap_err();
        assert!(e.contains("does not check out"), "{e}");
    }

    /// Signs `SHA256SUMS` beside the image with a throwaway key; returns the key's public half.
    fn sign(d: &Path, list: &str) -> String {
        let minisign::KeyPair { pk, sk } = minisign::KeyPair::generate_unencrypted_keypair().unwrap();
        std::fs::write(d.join(LIST), list).unwrap();
        let sig = minisign::sign(Some(&pk), &sk, Cursor::new(list.as_bytes()), Some("pockette 0.0.9"), Some("test")).unwrap();
        std::fs::write(d.join(SIGNATURE), sig.to_string()).unwrap();
        pk.to_base64()
    }

    #[test]
    fn a_signed_release_image_shows_its_version() {
        let d = dir("signed");
        let (p, img) = image(&d);
        let key = sign(&d, &format!("{}  pockette-test.img\n", sha(&img)));
        assert_eq!(inspect(&p, Some(&key)).unwrap().release.as_deref(), Some("pockette 0.0.9"));
    }

    #[test]
    fn a_signed_list_that_does_not_match_the_image_is_refused() {
        let d = dir("mismatch");
        let (p, _) = image(&d);
        let key = sign(&d, &format!("{}  pockette-test.img\n", sha(b"another image")));
        assert!(inspect(&p, Some(&key)).unwrap_err().contains("not the file the release signed"));
        let key = sign(&d, &format!("{}  other.img\n", sha(b"x")));
        assert!(inspect(&p, Some(&key)).unwrap_err().contains("not in the signed list"));
    }

    #[test]
    fn a_list_signed_by_another_key_is_refused() {
        let d = dir("otherkey");
        let (p, img) = image(&d);
        sign(&d, &format!("{}  pockette-test.img\n", sha(&img)));
        let other = minisign::KeyPair::generate_unencrypted_keypair().unwrap().pk.to_base64();
        assert!(inspect(&p, Some(&other)).unwrap_err().contains("does not check out"));
    }

    #[test]
    fn sizes_read_as_the_finder_does() {
        assert_eq!(size_text(62_730_000_000), "62.7 GB");
        assert_eq!(size_text(500_000_000), "500 MB");
    }
}
