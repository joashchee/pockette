//! What is on the chosen card, and a backup of it to a file before it is erased. The platform part (mounting BOOT,
//! opening the raw card) is in `lib.rs`; this part is tested on temporary files and folders.

use ansiapps_card::mbr;
use ansiapps_card::SECTOR;
use serde::Serialize;
use sha2::{Digest, Sha256};
use std::fs::File;
use std::io::{Read, Seek, SeekFrom, Write};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};

/// What the card's first drive says it holds.
#[derive(Clone, Copy, Debug, Serialize, PartialEq, Eq)]
#[serde(rename_all = "lowercase")]
pub enum Kind {
    /// The console's own firmware, or one laid out like it: a `boot.ini` beside a kernel.
    Stock,
    /// A card Pockette's image or installer wrote.
    Pockette,
    /// Something else.
    Other,
}

/// Looks at the files on a card's first drive (mounted at `boot`). Reads only.
pub fn kind_of(boot: &Path) -> Kind {
    if boot.join("extlinux/extlinux.conf").is_file() && boot.join("pockette").is_dir() {
        return Kind::Pockette;
    }
    if boot.join("boot.ini").is_file() && boot.join("Image").is_file() {
        return Kind::Stock;
    }
    Kind::Other
}

/// How much of the card a backup holds: everything up to the end of its last partition (never more than the card).
pub fn backup_len<R: Read + Seek>(dev: &mut R, card_bytes: u64) -> Result<u64, String> {
    let mut sector0 = [0u8; 512];
    dev.seek(SeekFrom::Start(0)).and_then(|_| dev.read_exact(&mut sector0)).map_err(|e| format!("Could not read the card: {e}."))?;
    let entries = mbr::read_entries(&sector0).map_err(|_| "The card has no partition table this installer reads, so there is nothing it can back up.".to_string())?;
    let end = entries.iter().map(|e| e.end()).max().ok_or("The card has no partitions: there is nothing to back up.")?;
    Ok((end * SECTOR).min(card_bytes))
}

const CHUNK: usize = 1 << 20;

/// What gets each piece as it is read, with the bytes done so far.
type Each<'a> = dyn FnMut(&[u8], u64) -> Result<(), String> + 'a;

/// Reads `len` bytes from the start of `dev`, handing each piece to `each`.
fn read_all<R: Read + Seek>(dev: &mut R, len: u64, cancel: &AtomicBool, each: &mut Each) -> Result<String, String> {
    dev.seek(SeekFrom::Start(0)).map_err(|e| format!("Could not read the card: {e}."))?;
    let mut buf = vec![0u8; CHUNK];
    let mut hash = Sha256::new();
    let mut done = 0u64;
    while done < len {
        if cancel.load(Ordering::Relaxed) {
            return Err("Stopped. No backup was kept; the card was only read.".into());
        }
        let n = ((len - done).min(CHUNK as u64)) as usize;
        dev.read_exact(&mut buf[..n]).map_err(|e| format!("Could not read the card at {} MB: {e}. No backup was kept.", done / 1_000_000))?;
        hash.update(&buf[..n]);
        done += n as u64;
        each(&buf[..n], done)?;
    }
    Ok(hash.finalize().iter().map(|b| format!("{b:02x}")).collect())
}

/// Copies the first `len` bytes of the card to `dest`, then reads the card again and the file again and compares all
/// three. Written as `.part` and renamed only when they agree, with the SHA-256 beside it. `progress` gets done and
/// total over the three passes. Returns the SHA-256.
pub fn backup<R: Read + Seek>(dev: &mut R, len: u64, dest: &Path, cancel: &AtomicBool, progress: &mut dyn FnMut(u64, u64)) -> Result<String, String> {
    let name = dest.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default();
    let part: PathBuf = dest.with_file_name(format!("{name}.part"));
    let total = len * 3;
    let result = (|| -> Result<String, String> {
        let mut out = File::create(&part).map_err(|e| format!("Could not make {name}: {e}."))?;
        let first = read_all(dev, len, cancel, &mut |piece, done| {
            out.write_all(piece).map_err(|e| format!("Could not write {name}: {e}. Is there room for it?"))?;
            progress(done, total);
            Ok(())
        })?;
        out.sync_all().map_err(|e| format!("Could not write {name}: {e}."))?;
        drop(out);
        let again = read_all(dev, len, cancel, &mut |_, done| {
            progress(len + done, total);
            Ok(())
        })?;
        if again != first {
            return Err("The card read differently the second time, so the backup cannot be trusted and was not kept. Clean the card's contacts or try another reader.".into());
        }
        let mut saved = File::open(&part).map_err(|e| format!("Could not read {name} back: {e}."))?;
        let file = read_all(&mut saved, len, cancel, &mut |_, done| {
            progress(2 * len + done, total);
            Ok(())
        })?;
        if file != first {
            return Err(format!("{name} does not match the card after writing it, so it was not kept. Try another disk to save it on."));
        }
        Ok(first)
    })();
    match result {
        Ok(sha) => {
            std::fs::rename(&part, dest).map_err(|e| format!("Could not finish {name}: {e}."))?;
            std::fs::write(dest.with_file_name(format!("{name}.sha256")), format!("{sha}  {name}\n"))
                .map_err(|e| format!("The backup is saved, but its checksum file could not be written: {e}."))?;
            Ok(sha)
        }
        Err(e) => {
            let _ = std::fs::remove_file(&part);
            Err(e)
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Cursor;

    fn temp(name: &str) -> PathBuf {
        let d = std::env::temp_dir().join(format!("pk-stock-{name}-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&d);
        std::fs::create_dir_all(&d).unwrap();
        d
    }

    fn card(sectors: u64, parts: &[(u64, u64)]) -> Vec<u8> {
        let mut c: Vec<u8> = (0..sectors * 512).map(|i| (i % 251) as u8).collect();
        c[0..512].fill(0);
        for (i, (start, len)) in parts.iter().enumerate() {
            let e = 446 + 16 * i;
            c[e + 4] = 0x0c;
            c[e + 8..e + 12].copy_from_slice(&(*start as u32).to_le_bytes());
            c[e + 12..e + 16].copy_from_slice(&(*len as u32).to_le_bytes());
        }
        c[510] = 0x55;
        c[511] = 0xaa;
        c
    }

    #[test]
    fn tells_the_kinds_apart() {
        let d = temp("kinds");
        assert_eq!(kind_of(&d), Kind::Other);
        std::fs::write(d.join("boot.ini"), "x").unwrap();
        assert_eq!(kind_of(&d), Kind::Other, "a boot.ini with no kernel is not a firmware");
        std::fs::write(d.join("Image"), "x").unwrap();
        assert_eq!(kind_of(&d), Kind::Stock);
        std::fs::create_dir_all(d.join("extlinux")).unwrap();
        std::fs::create_dir_all(d.join("pockette")).unwrap();
        std::fs::write(d.join("extlinux/extlinux.conf"), "x").unwrap();
        assert_eq!(kind_of(&d), Kind::Pockette);
        std::fs::remove_dir_all(d).unwrap();
    }

    #[test]
    fn backs_up_to_the_end_of_the_last_partition() {
        let bytes = card(8192, &[(2048, 1024), (4096, 2048)]);
        let mut dev = Cursor::new(bytes.clone());
        let len = backup_len(&mut dev, 8192 * 512).unwrap();
        assert_eq!(len, 6144 * 512);
        let d = temp("backup");
        let dest = d.join("card.img");
        let mut last = (0, 0);
        let sha = backup(&mut dev, len, &dest, &AtomicBool::new(false), &mut |a, b| last = (a, b)).unwrap();
        assert_eq!(std::fs::read(&dest).unwrap(), bytes[..len as usize]);
        assert_eq!(last, (3 * len, 3 * len));
        assert!(std::fs::read_to_string(d.join("card.img.sha256")).unwrap().starts_with(&sha));
        std::fs::remove_dir_all(d).unwrap();
    }

    #[test]
    fn no_partitions_is_nothing_to_back_up() {
        let mut dev = Cursor::new(card(64, &[]));
        assert!(backup_len(&mut dev, 64 * 512).is_err());
        let mut blank = Cursor::new(vec![0u8; 4096]);
        assert!(backup_len(&mut blank, 4096).is_err());
    }

    #[test]
    fn stop_keeps_nothing() {
        let mut dev = Cursor::new(card(8192, &[(2048, 2048)]));
        let d = temp("stop");
        let dest = d.join("card.img");
        let e = backup(&mut dev, 4096 * 512, &dest, &AtomicBool::new(true), &mut |_, _| {}).unwrap_err();
        assert!(e.starts_with("Stopped."));
        assert!(!dest.exists() && !d.join("card.img.part").exists());
        std::fs::remove_dir_all(d).unwrap();
    }

    /// A card that answers differently the second time it is read.
    struct Flaky(Cursor<Vec<u8>>, u32);
    impl Read for Flaky {
        fn read(&mut self, b: &mut [u8]) -> std::io::Result<usize> {
            let n = self.0.read(b)?;
            if self.1 >= 2 && n > 0 {
                b[0] ^= 1;
            }
            Ok(n)
        }
    }
    impl Seek for Flaky {
        fn seek(&mut self, p: SeekFrom) -> std::io::Result<u64> {
            self.1 += 1;
            self.0.seek(p)
        }
    }

    #[test]
    fn a_card_that_reads_differently_is_not_trusted() {
        let mut dev = Flaky(Cursor::new(card(4096, &[(2048, 2048)])), 0);
        let d = temp("flaky");
        let dest = d.join("card.img");
        let e = backup(&mut dev, 4096 * 512, &dest, &AtomicBool::new(false), &mut |_, _| {}).unwrap_err();
        assert!(e.contains("differently"), "{e}");
        assert!(!dest.exists());
        std::fs::remove_dir_all(d).unwrap();
    }
}
