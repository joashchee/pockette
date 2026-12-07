//! Writing a card in an order that survives a pulled card, then reading it all back.
//!
//! 1. Sector 0 gets an **empty** table (signature, no partitions; not zeros), and is synced. From here until step 4
//!    a pulled card reads as an empty disk: no system mounts half-written partitions, and the R36S finds no table.
//! 2. Each region is written in order (bootloader, partitions, folders), hashed as it goes, then synced.
//! 3. Every region is **read back** and its hash compared. Reading all of them only after all were written also
//!    catches a fake-capacity card, whose later writes wrap onto earlier ones.
//! 4. The **real table** goes in last, is synced and read back.
//!
//! A failure or cancel anywhere before step 4 leaves the empty table. Works on anything [`Disk`], so it is tested
//! on memory and files; **it has never run on a real card.**

use crate::{mbr, SECTOR};
use sha2::{Digest, Sha256};
use std::fs::File;
use std::io::{self, Cursor, Read, Seek, SeekFrom, Write};
use std::sync::atomic::{AtomicBool, Ordering};
use thiserror::Error;

const CHUNK: usize = 1 << 20;

/// A disk that can be made durable. A raw device's writes go straight to the card, but the sync is still asked for.
pub trait Disk: Read + Write + Seek {
    fn sync(&mut self) -> io::Result<()>;
}

impl Disk for File {
    fn sync(&mut self) -> io::Result<()> {
        self.sync_all()
    }
}

impl Disk for Cursor<Vec<u8>> {
    fn sync(&mut self) -> io::Result<()> {
        Ok(())
    }
}

impl Disk for Cursor<&mut Vec<u8>> {
    fn sync(&mut self) -> io::Result<()> {
        Ok(())
    }
}

/// Where a region's bytes come from.
pub enum Source<'a> {
    Bytes(&'a [u8]),
    /// Must give exactly the region's length: fewer or more is an error (a wrong image is not written short).
    Reader(Box<dyn Read + 'a>),
    /// Zeros, e.g. to clear an old file system's signature at a partition's start.
    Zeros,
}

pub struct Region<'a> {
    /// Said in progress and errors: "bootloader", "BOOT partition".
    pub name: String,
    /// Byte offset on the card; a multiple of 512 and never sector 0 (the table is written apart).
    pub offset: u64,
    /// Bytes; a multiple of 512, not zero.
    pub len: u64,
    pub source: Source<'a>,
}

pub struct Plan<'a> {
    /// The card's size as the system reports it; nothing is written past it.
    pub card_bytes: u64,
    /// The real sector 0, written last.
    pub table: [u8; 512],
    pub regions: Vec<Region<'a>>,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Phase {
    /// The empty table.
    Prepare,
    Write,
    ReadBack,
    /// The real table.
    Table,
}

#[derive(Debug, Error)]
pub enum WriteError {
    #[error("the new partition table is not valid: {0}")]
    Table(#[from] mbr::MbrError),
    #[error("{0} is not on whole sectors")]
    Unaligned(String),
    #[error("{0} would overwrite the partition table")]
    OverTable(String),
    #[error("{0} is past the end of the card ({1} bytes): the card is too small")]
    PastEnd(String, u64),
    #[error("{0} and {1} overlap")]
    Overlap(String, String),
    #[error("{0} ended early: the image is shorter than it says")]
    SourceShort(String),
    #[error("{0} is longer than it says")]
    SourceLong(String),
    #[error("{0} read back differently from what was written: this card cannot be trusted (it may be failing or fake)")]
    Mismatch(String),
    #[error("cancelled; the card holds an empty partition table and can be written again")]
    Cancelled,
    #[error("{0}")]
    Io(#[from] io::Error),
}

/// What was written, for the setup log: each region's name, offset, length and SHA-256, and the table's.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Written {
    pub regions: Vec<(String, u64, u64, String)>,
    pub table_sha256: String,
}

fn hex(d: impl AsRef<[u8]>) -> String {
    d.as_ref().iter().map(|b| format!("{b:02x}")).collect()
}

/// Every check that needs no disk: table valid, regions aligned, inside the card, past sector 0, apart.
pub fn check(plan: &Plan) -> Result<(), WriteError> {
    let card_end = plan.card_bytes - plan.card_bytes % SECTOR;
    let entries = mbr::read_entries(&plan.table)?;
    // read_entries does not judge the table; rebuilding it does (overlaps, size).
    mbr::build(&plan.table[..440], 0, &entries, card_end / SECTOR)?;
    let mut spans: Vec<(u64, u64, &str)> = Vec::new();
    for r in &plan.regions {
        if r.offset % SECTOR != 0 || r.len % SECTOR != 0 || r.len == 0 {
            return Err(WriteError::Unaligned(r.name.clone()));
        }
        if r.offset < SECTOR {
            return Err(WriteError::OverTable(r.name.clone()));
        }
        if r.offset.checked_add(r.len).is_none_or(|end| end > card_end) {
            return Err(WriteError::PastEnd(r.name.clone(), plan.card_bytes));
        }
        spans.push((r.offset, r.offset + r.len, &r.name));
    }
    spans.sort();
    for w in spans.windows(2) {
        if w[0].1 > w[1].0 {
            return Err(WriteError::Overlap(w[0].2.to_owned(), w[1].2.to_owned()));
        }
    }
    Ok(())
}

fn stop(cancel: &AtomicBool) -> Result<(), WriteError> {
    if cancel.load(Ordering::Relaxed) {
        Err(WriteError::Cancelled)
    } else {
        Ok(())
    }
}

fn fill(src: &mut Source, buf: &mut [u8], name: &str) -> Result<(), WriteError> {
    match src {
        Source::Bytes(_) => unreachable!(),
        Source::Zeros => buf.fill(0),
        Source::Reader(r) => r.read_exact(buf).map_err(|e| match e.kind() {
            io::ErrorKind::UnexpectedEof => WriteError::SourceShort(name.to_owned()),
            _ => WriteError::Io(e),
        })?,
    }
    Ok(())
}

/// Write the plan to `dev` (opened read and write, after `card::recheck_for_write`). `progress` gets the phase,
/// the region's name, and bytes done and total for the phase.
pub fn write<D: Disk>(
    dev: &mut D,
    plan: Plan,
    cancel: &AtomicBool,
    progress: &mut dyn FnMut(Phase, &str, u64, u64),
) -> Result<Written, WriteError> {
    check(&plan)?;
    let total: u64 = plan.regions.iter().map(|r| r.len).sum();

    progress(Phase::Prepare, "partition table", 0, SECTOR);
    dev.seek(SeekFrom::Start(0))?;
    dev.write_all(&mbr::empty())?;
    dev.sync()?;
    progress(Phase::Prepare, "partition table", SECTOR, SECTOR);

    let mut done = 0u64;
    let mut sums = Vec::new();
    let mut buf = vec![0u8; CHUNK];
    for mut r in plan.regions {
        stop(cancel)?;
        dev.seek(SeekFrom::Start(r.offset))?;
        let mut h = Sha256::new();
        let mut left = r.len;
        let mut at = 0usize;
        while left > 0 {
            stop(cancel)?;
            let n = left.min(CHUNK as u64) as usize;
            let chunk: &[u8] = match &r.source {
                Source::Bytes(b) => {
                    let piece = b.get(at..at + n).ok_or_else(|| WriteError::SourceShort(r.name.clone()))?;
                    at += n;
                    piece
                }
                _ => {
                    fill(&mut r.source, &mut buf[..n], &r.name)?;
                    &buf[..n]
                }
            };
            h.update(chunk);
            dev.write_all(chunk)?;
            left -= n as u64;
            done += n as u64;
            progress(Phase::Write, &r.name, done, total);
        }
        let long = match &mut r.source {
            Source::Bytes(b) => b.len() > at,
            Source::Reader(rd) => rd.read(&mut [0u8; 1])? > 0,
            Source::Zeros => false,
        };
        if long {
            return Err(WriteError::SourceLong(r.name));
        }
        sums.push((r.name, r.offset, r.len, h.finalize()));
    }
    dev.sync()?;

    let mut done = 0u64;
    for (name, offset, len, sum) in &sums {
        dev.seek(SeekFrom::Start(*offset))?;
        let mut h = Sha256::new();
        let mut left = *len;
        while left > 0 {
            stop(cancel)?;
            let n = left.min(CHUNK as u64) as usize;
            dev.read_exact(&mut buf[..n])?;
            h.update(&buf[..n]);
            left -= n as u64;
            done += n as u64;
            progress(Phase::ReadBack, name, done, total);
        }
        if h.finalize() != *sum {
            return Err(WriteError::Mismatch(name.clone()));
        }
    }

    stop(cancel)?;
    progress(Phase::Table, "partition table", 0, SECTOR);
    dev.seek(SeekFrom::Start(0))?;
    dev.write_all(&plan.table)?;
    dev.sync()?;
    let mut back = [0u8; 512];
    dev.seek(SeekFrom::Start(0))?;
    dev.read_exact(&mut back)?;
    if back != plan.table {
        return Err(WriteError::Mismatch("partition table".into()));
    }
    progress(Phase::Table, "partition table", SECTOR, SECTOR);
    Ok(Written {
        regions: sums.into_iter().map(|(n, o, l, s)| (n, o, l, hex(s))).collect(),
        table_sha256: hex(Sha256::digest(plan.table)),
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::mbr::Entry;

    const CARD: u64 = 8 << 20; // 8 MiB, 16384 sectors

    fn table() -> [u8; 512] {
        let e = [
            Entry { number: 1, bootable: false, ptype: 0x0c, start: 2048, sectors: 4096 },
            Entry { number: 2, bootable: false, ptype: 0x83, start: 6144, sectors: 8192 },
        ];
        mbr::build(&[], 7, &e, CARD / SECTOR).unwrap()
    }

    fn data(n: usize, seed: u8) -> Vec<u8> {
        (0..n).map(|i| (i as u8).wrapping_mul(31).wrapping_add(seed)).collect()
    }

    fn plan<'a>(loader: &'a [u8], boot: Vec<u8>) -> Plan<'a> {
        Plan {
            card_bytes: CARD,
            table: table(),
            regions: vec![
                Region { name: "bootloader".into(), offset: 64 * 512, len: loader.len() as u64, source: Source::Bytes(loader) },
                Region { name: "BOOT".into(), offset: 2048 * 512, len: boot.len() as u64, source: Source::Reader(Box::new(Cursor::new(boot))) },
                Region { name: "root start".into(), offset: 6144 * 512, len: 4096, source: Source::Zeros },
            ],
        }
    }

    #[test]
    fn writes_everything_then_the_table() {
        let loader = data(64 * 512, 1);
        let boot = data(2 << 20, 2);
        let mut card = vec![0xeeu8; CARD as usize];
        let mut phases = Vec::new();
        let w = write(&mut Cursor::new(&mut card), plan(&loader, boot.clone()), &AtomicBool::new(false), &mut |p, _, _, _| {
            if phases.last() != Some(&p) {
                phases.push(p)
            }
        })
        .unwrap();
        assert_eq!(phases, [Phase::Prepare, Phase::Write, Phase::ReadBack, Phase::Table]);
        assert_eq!(card[..512], table());
        assert_eq!(card[64 * 512..128 * 512], loader[..]);
        assert_eq!(card[2048 * 512..2048 * 512 + boot.len()], boot[..]);
        assert!(card[6144 * 512..6144 * 512 + 4096].iter().all(|&b| b == 0));
        assert_eq!(card[6144 * 512 + 4096], 0xee, "nothing past a region is touched");
        assert_eq!(w.regions[1].3, hex(Sha256::digest(&boot)));
        assert_eq!(w.table_sha256, hex(Sha256::digest(table())));
    }

    /// A card that stops taking writes after `limit` bytes, as when it is pulled.
    struct Pulled {
        inner: Cursor<Vec<u8>>,
        written: usize,
        limit: usize,
    }
    impl Read for Pulled {
        fn read(&mut self, b: &mut [u8]) -> io::Result<usize> {
            self.inner.read(b)
        }
    }
    impl Write for Pulled {
        fn write(&mut self, b: &[u8]) -> io::Result<usize> {
            if self.written + b.len() > self.limit {
                return Err(io::Error::new(io::ErrorKind::NotFound, "the card is gone"));
            }
            self.written += b.len();
            self.inner.write(b)
        }
        fn flush(&mut self) -> io::Result<()> {
            Ok(())
        }
    }
    impl Seek for Pulled {
        fn seek(&mut self, p: SeekFrom) -> io::Result<u64> {
            self.inner.seek(p)
        }
    }
    impl Disk for Pulled {
        fn sync(&mut self) -> io::Result<()> {
            Ok(())
        }
    }

    #[test]
    fn a_pulled_card_holds_the_empty_table_whenever_it_is_pulled() {
        let loader = data(64 * 512, 1);
        let boot = data(2 << 20, 2);
        // Start from a card that had partitions, so the empty table must really have replaced them.
        let mut old = vec![0u8; CARD as usize];
        old[..512].copy_from_slice(&table());
        for limit in [512, 600, 40_000, 1 << 20, 2 << 20, (2 << 20) + 36_000] {
            let mut d = Pulled { inner: Cursor::new(old.clone()), written: 0, limit };
            assert!(matches!(write(&mut d, plan(&loader, boot.clone()), &AtomicBool::new(false), &mut |_, _, _, _| {}), Err(WriteError::Io(_))));
            assert_eq!(d.inner.get_ref()[..512], mbr::empty(), "pulled after {limit} bytes");
        }
    }

    #[test]
    fn cancel_leaves_the_empty_table() {
        let loader = data(64 * 512, 1);
        let mut card = vec![0u8; CARD as usize];
        let cancel = AtomicBool::new(false);
        let e = write(&mut Cursor::new(&mut card), plan(&loader, data(2 << 20, 2)), &cancel, &mut |p, _, _, _| {
            if p == Phase::ReadBack {
                cancel.store(true, Ordering::Relaxed)
            }
        })
        .unwrap_err();
        assert!(matches!(e, WriteError::Cancelled));
        assert_eq!(card[..512], mbr::empty());
    }

    /// A fake-capacity card: only the first `real` bytes exist and every offset wraps onto them.
    struct Fake {
        mem: Vec<u8>,
        pos: u64,
    }
    impl Read for Fake {
        fn read(&mut self, b: &mut [u8]) -> io::Result<usize> {
            for x in b.iter_mut() {
                *x = self.mem[(self.pos % self.mem.len() as u64) as usize];
                self.pos += 1;
            }
            Ok(b.len())
        }
    }
    impl Write for Fake {
        fn write(&mut self, b: &[u8]) -> io::Result<usize> {
            for x in b {
                let n = self.mem.len() as u64;
                self.mem[(self.pos % n) as usize] = *x;
                self.pos += 1;
            }
            Ok(b.len())
        }
        fn flush(&mut self) -> io::Result<()> {
            Ok(())
        }
    }
    impl Seek for Fake {
        fn seek(&mut self, p: SeekFrom) -> io::Result<u64> {
            if let SeekFrom::Start(n) = p {
                self.pos = n;
            }
            Ok(self.pos)
        }
    }
    impl Disk for Fake {
        fn sync(&mut self) -> io::Result<()> {
            Ok(())
        }
    }

    #[test]
    fn a_fake_capacity_card_is_caught_by_the_read_back() {
        let loader = data(64 * 512, 1);
        let mut d = Fake { mem: vec![0u8; 2 << 20], pos: 0 };
        let e = write(&mut d, plan(&loader, data(2 << 20, 2)), &AtomicBool::new(false), &mut |_, _, _, _| {}).unwrap_err();
        assert!(matches!(e, WriteError::Mismatch(_)), "{e}");
        assert_ne!(d.mem[..512], table(), "the real table is never written to a card that failed");
    }

    #[test]
    fn plans_that_would_harm_the_card_are_refused_before_anything_is_written() {
        let loader = data(1024, 1);
        type Change = Box<dyn Fn(&mut Plan)>;
        let cases: Vec<(Change, &str)> = vec![
            (Box::new(|p| p.regions[0].offset = 0), "partition table"),
            (Box::new(|p| p.regions[0].offset = 100), "whole sectors"),
            (Box::new(|p| p.regions[2].offset = CARD - 512), "past the end"),
            (Box::new(|p| p.regions[1].offset = 64 * 512), "overlap"),
            (Box::new(|p| p.table = [0u8; 512]), "not valid"),
            (Box::new(|p| p.card_bytes = 4 << 20), "not valid"),
        ];
        for (change, says) in cases {
            let mut card = vec![0x11u8; CARD as usize];
            let mut p = plan(&loader, data(1 << 20, 2));
            change(&mut p);
            let e = write(&mut Cursor::new(&mut card), p, &AtomicBool::new(false), &mut |_, _, _, _| {}).unwrap_err();
            assert!(e.to_string().contains(says), "{e} should say {says}");
            assert!(card.iter().all(|&b| b == 0x11), "{says}: nothing written");
        }
    }

    #[test]
    fn a_source_of_the_wrong_length_is_an_error() {
        let loader = data(1024, 1);
        let mut short = plan(&loader, data(1 << 20, 2));
        short.regions[1].len = 2 << 20;
        let e = write(&mut Cursor::new(vec![0u8; CARD as usize]), short, &AtomicBool::new(false), &mut |_, _, _, _| {}).unwrap_err();
        assert!(matches!(e, WriteError::SourceShort(_)));
        let mut long = plan(&loader, data(1 << 20, 2));
        long.regions[1].len = 512;
        let e = write(&mut Cursor::new(vec![0u8; CARD as usize]), long, &AtomicBool::new(false), &mut |_, _, _, _| {}).unwrap_err();
        assert!(matches!(e, WriteError::SourceLong(_)));
    }
}
