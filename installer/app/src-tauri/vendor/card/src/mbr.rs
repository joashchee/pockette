//! MBR partition tables: reading the four primary entries of sector 0, and making the two tables a write needs
//! (the empty one written first, the real one last). Only MBR: the R36S boot ROM and every stock card use it.

use crate::SECTOR;
use thiserror::Error;

#[derive(Debug, Error, PartialEq, Eq)]
pub enum MbrError {
    #[error("sector 0 is shorter than 512 bytes")]
    Short,
    #[error("no MBR signature in sector 0")]
    NoSignature,
    #[error("an MBR holds at most four primary partitions")]
    TooMany,
    #[error("partition {0} is empty or starts at sector 0")]
    Empty(u8),
    #[error("partition {0} does not fit an MBR (32-bit sectors)")]
    TooBig(u8),
    #[error("partitions {0} and {1} overlap")]
    Overlap(u8, u8),
    #[error("partition {0} ends past the card's last sector")]
    PastEnd(u8),
}

/// One primary partition. `number` is its slot, 1 to 4.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Entry {
    pub number: u8,
    pub bootable: bool,
    pub ptype: u8,
    pub start: u64,
    pub sectors: u64,
}

impl Entry {
    pub fn end(&self) -> u64 {
        self.start + self.sectors
    }
}

/// The used entries of sector 0 (type and size both non-zero), in slot order.
pub fn read_entries(sector0: &[u8]) -> Result<Vec<Entry>, MbrError> {
    if sector0.len() < SECTOR as usize {
        return Err(MbrError::Short);
    }
    if sector0[510..512] != [0x55, 0xaa] {
        return Err(MbrError::NoSignature);
    }
    let mut out = Vec::new();
    for i in 0..4usize {
        let e = &sector0[446 + 16 * i..446 + 16 * (i + 1)];
        let (ptype, start, sectors) = (
            e[4],
            u32::from_le_bytes(e[8..12].try_into().unwrap()) as u64,
            u32::from_le_bytes(e[12..16].try_into().unwrap()) as u64,
        );
        if ptype == 0 || sectors == 0 {
            continue;
        }
        out.push(Entry { number: i as u8 + 1, bootable: e[0] == 0x80, ptype, start, sectors });
    }
    Ok(out)
}

/// A table with the signature and no partitions: what a write puts in sector 0 first. A card pulled before the
/// real table is written reads as an empty disk, not as partitions over half-written data.
pub fn empty() -> [u8; 512] {
    let mut s = [0u8; 512];
    s[510] = 0x55;
    s[511] = 0xaa;
    s
}

/// A sector 0 with these partitions. `bootstrap` (up to 440 bytes) and `disk_id` are kept from an image when it has
/// them; CHS fields are the "use LBA" values every current system reads past. `card_sectors` bounds the table.
pub fn build(bootstrap: &[u8], disk_id: u32, entries: &[Entry], card_sectors: u64) -> Result<[u8; 512], MbrError> {
    let mut sorted: Vec<&Entry> = entries.iter().collect();
    sorted.sort_by_key(|e| e.start);
    if entries.len() > 4 || entries.iter().any(|e| !(1..=4).contains(&e.number)) {
        return Err(MbrError::TooMany);
    }
    for e in entries {
        if e.sectors == 0 || e.start == 0 || e.ptype == 0 {
            return Err(MbrError::Empty(e.number));
        }
        if e.start > u32::MAX as u64 || e.sectors > u32::MAX as u64 {
            return Err(MbrError::TooBig(e.number));
        }
        if e.end() > card_sectors {
            return Err(MbrError::PastEnd(e.number));
        }
    }
    for w in sorted.windows(2) {
        if w[0].end() > w[1].start {
            return Err(MbrError::Overlap(w[0].number, w[1].number));
        }
    }
    let mut s = empty();
    let n = bootstrap.len().min(440);
    s[..n].copy_from_slice(&bootstrap[..n]);
    s[440..444].copy_from_slice(&disk_id.to_le_bytes());
    for e in entries {
        let o = 446 + 16 * (e.number as usize - 1);
        if s[o + 4] != 0 {
            return Err(MbrError::TooMany);
        }
        s[o] = if e.bootable { 0x80 } else { 0 };
        s[o + 1..o + 4].copy_from_slice(&[0xfe, 0xff, 0xff]);
        s[o + 4] = e.ptype;
        s[o + 5..o + 8].copy_from_slice(&[0xfe, 0xff, 0xff]);
        s[o + 8..o + 12].copy_from_slice(&(e.start as u32).to_le_bytes());
        s[o + 12..o + 16].copy_from_slice(&(e.sectors as u32).to_le_bytes());
    }
    Ok(s)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn e(number: u8, ptype: u8, start: u64, sectors: u64) -> Entry {
        Entry { number, bootable: false, ptype, start, sectors }
    }

    #[test]
    fn built_table_reads_back() {
        let parts = [e(1, 0x0c, 32768, 229_376), e(2, 0x83, 262_144, 4_000_000), e(3, 0x07, 4_262_144, 1_000_000)];
        let s = build(&[0xaa; 500], 0x1234_5678, &parts, 6_000_000).unwrap();
        assert_eq!(read_entries(&s).unwrap(), parts);
        assert_eq!(&s[..440], &[0xaa; 440][..]);
        assert_eq!(&s[440..444], &0x1234_5678u32.to_le_bytes());
        assert_eq!(s[510..512], [0x55, 0xaa]);
    }

    #[test]
    fn the_empty_table_has_a_signature_and_no_partitions() {
        assert_eq!(read_entries(&empty()).unwrap(), []);
        assert_eq!(read_entries(&[0u8; 512]), Err(MbrError::NoSignature));
        assert_eq!(read_entries(&[0u8; 10]), Err(MbrError::Short));
    }

    #[test]
    fn bad_tables_are_refused() {
        let big = 10_000_000;
        assert_eq!(build(&[], 0, &[e(1, 0x83, 100, 100), e(2, 0x83, 150, 100)], big), Err(MbrError::Overlap(1, 2)));
        assert_eq!(build(&[], 0, &[e(1, 0x83, 0, 100)], big), Err(MbrError::Empty(1)));
        assert_eq!(build(&[], 0, &[e(1, 0x83, 100, 0)], big), Err(MbrError::Empty(1)));
        assert_eq!(build(&[], 0, &[e(1, 0x83, 100, 1 << 33)], u64::MAX), Err(MbrError::TooBig(1)));
        assert_eq!(build(&[], 0, &[e(1, 0x83, 100, 100)], 150), Err(MbrError::PastEnd(1)));
        assert_eq!(build(&[], 0, &[e(5, 0x83, 100, 100)], big), Err(MbrError::TooMany));
        assert_eq!(build(&[], 0, &[e(1, 0x83, 100, 10), e(1, 0x83, 200, 10)], big), Err(MbrError::TooMany));
    }
}
