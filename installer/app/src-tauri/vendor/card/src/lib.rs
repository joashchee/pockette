//! Card code shared by the ansiapps R36S card installers (r3i6nos-installer and Pockette's installer): what may be
//! listed, read and written (`card`), the disk listing (`macos`, Windows and Linux to come), raw opens (`rawdev`),
//! MBR tables (`mbr`) and the write itself, in an order that survives a pulled card, with read-back (`write`).
//! The rules decide on values; the platform code only feeds them. The installer erases only the card the user chose
//! and confirmed.

pub mod card;
pub mod macos;
pub mod mbr;
#[cfg(unix)]
pub mod rawdev;
pub mod write;

pub const SECTOR: u64 = 512;
