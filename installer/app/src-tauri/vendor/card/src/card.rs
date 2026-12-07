//! Card-safety rules. The installer erases only the card the user chose and confirmed (r3i6nos rule 7).

use thiserror::Error;

/// What the operating system says about a disk, filled in by the platform code.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct CardInfo {
    /// Stable id for this session (`disk4` on macOS). The recheck compares it.
    pub id: String,
    pub name: String,
    pub size_bytes: u64,
    pub removable: bool,
    pub internal: bool,
    /// The whole disk, not one partition of it.
    pub whole_disk: bool,
    /// The disk the computer is running from, or one holding it.
    pub system_disk: bool,
    /// The card's lock switch is down (the reader reports read-only).
    pub write_locked: bool,
}

#[derive(Debug, Error, PartialEq, Eq)]
pub enum Refusal {
    #[error("this is not a whole disk")]
    NotWholeDisk,
    #[error("this is an internal disk")]
    Internal,
    #[error("this is not removable media")]
    NotRemovable,
    #[error("this is the disk the computer runs from")]
    SystemDisk,
    #[error("the card reports no size")]
    NoSize,
    #[error("the card's lock switch is down: slide it up and put the card back")]
    WriteLocked,
    #[error("the card is not the one you confirmed (it was {confirmed}, now {now})")]
    Swapped { confirmed: String, now: String },
}

/// Whether a disk may be listed at all. Anything refused here is never shown as a choice.
pub fn listable(c: &CardInfo) -> Result<(), Refusal> {
    if !c.whole_disk {
        return Err(Refusal::NotWholeDisk);
    }
    if c.system_disk {
        return Err(Refusal::SystemDisk);
    }
    if c.internal {
        return Err(Refusal::Internal);
    }
    if !c.removable {
        return Err(Refusal::NotRemovable);
    }
    if c.size_bytes == 0 {
        return Err(Refusal::NoSize);
    }
    Ok(())
}

/// Reading (backup) needs only a listable card. A locked card is fine to read.
pub fn readable(c: &CardInfo) -> Result<(), Refusal> {
    listable(c)
}

/// Writing needs a listable card whose lock switch is up. A locked card is shown but not chosen.
pub fn writable(c: &CardInfo) -> Result<(), Refusal> {
    listable(c)?;
    if c.write_locked {
        return Err(Refusal::WriteLocked);
    }
    Ok(())
}

/// The card the user confirmed: id and size as shown on the confirm screen.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Confirmed {
    pub id: String,
    pub size_bytes: u64,
}

impl Confirmed {
    pub fn new(c: &CardInfo) -> Self {
        Confirmed { id: c.id.clone(), size_bytes: c.size_bytes }
    }
}

/// Run just before opening the disk for writing, with a fresh look at the disk. A card swapped in the same
/// reader has the same id but a different size (or the id moved), and is refused.
pub fn recheck_for_write(confirmed: &Confirmed, now: &CardInfo) -> Result<(), Refusal> {
    if confirmed.id != now.id || confirmed.size_bytes != now.size_bytes {
        return Err(Refusal::Swapped {
            confirmed: format!("{}, {} bytes", confirmed.id, confirmed.size_bytes),
            now: format!("{}, {} bytes", now.id, now.size_bytes),
        });
    }
    writable(now)
}

/// The target must not be the stock card that was backed up, unless the user chose to overwrite it
/// (the one-card install), in which case the caller passes `backup_verified = true`.
pub fn target_allowed(source: &CardInfo, target: &CardInfo, backup_verified: bool) -> Result<(), Refusal> {
    writable(target)?;
    if source.id == target.id && source.size_bytes == target.size_bytes && !backup_verified {
        return Err(Refusal::Swapped { confirmed: "the backed-up card".into(), now: "no verified backup".into() });
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    pub fn card() -> CardInfo {
        CardInfo {
            id: "disk4".into(),
            name: "SD Card".into(),
            size_bytes: 64_000_000_000,
            removable: true,
            internal: false,
            whole_disk: true,
            system_disk: false,
            write_locked: false,
        }
    }

    #[test]
    fn a_normal_card_is_ok() {
        assert_eq!(writable(&card()), Ok(()));
    }

    #[test]
    fn refuses_system_internal_fixed_partition_and_empty() {
        let mut c = card();
        c.system_disk = true;
        assert_eq!(listable(&c), Err(Refusal::SystemDisk));
        let mut c = card();
        c.internal = true;
        assert_eq!(listable(&c), Err(Refusal::Internal));
        let mut c = card();
        c.removable = false;
        assert_eq!(listable(&c), Err(Refusal::NotRemovable));
        let mut c = card();
        c.whole_disk = false;
        assert_eq!(listable(&c), Err(Refusal::NotWholeDisk));
        let mut c = card();
        c.size_bytes = 0;
        assert_eq!(listable(&c), Err(Refusal::NoSize));
    }

    #[test]
    fn locked_card_can_be_read_not_written() {
        let mut c = card();
        c.write_locked = true;
        assert_eq!(readable(&c), Ok(()));
        assert_eq!(writable(&c), Err(Refusal::WriteLocked));
    }

    #[test]
    fn swapped_card_is_refused_at_write_time() {
        let c = card();
        let confirmed = Confirmed::new(&c);
        assert_eq!(recheck_for_write(&confirmed, &c), Ok(()));
        let mut other = c.clone();
        other.size_bytes = 32_000_000_000;
        assert!(matches!(recheck_for_write(&confirmed, &other), Err(Refusal::Swapped { .. })));
        let mut moved = c.clone();
        moved.id = "disk5".into();
        assert!(matches!(recheck_for_write(&confirmed, &moved), Err(Refusal::Swapped { .. })));
    }

    #[test]
    fn recheck_still_refuses_a_card_that_became_the_system_disk_or_locked() {
        let c = card();
        let confirmed = Confirmed::new(&c);
        let mut now = c.clone();
        now.write_locked = true;
        assert_eq!(recheck_for_write(&confirmed, &now), Err(Refusal::WriteLocked));
        let mut now = c.clone();
        now.system_disk = true;
        assert_eq!(recheck_for_write(&confirmed, &now), Err(Refusal::SystemDisk));
    }

    #[test]
    fn overwriting_the_backed_up_card_needs_a_verified_backup() {
        let c = card();
        assert!(target_allowed(&c, &c, false).is_err());
        assert_eq!(target_allowed(&c, &c, true), Ok(()));
        let mut other = c.clone();
        other.id = "disk5".into();
        assert_eq!(target_allowed(&c, &other, false), Ok(()));
    }
}
