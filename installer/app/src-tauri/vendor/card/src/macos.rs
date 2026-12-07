//! macOS disk discovery from `diskutil` plists. The parsing is pure and tested on **hand-made fixtures** that
//! follow diskutil's documented keys; **not yet checked against a real diskutil's output** (it cannot run in the
//! build sandbox). The thin runners at the bottom call the real tool.

use crate::card::CardInfo;
use plist::Value;
use std::process::Command;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum MacError {
    #[error("diskutil's answer could not be read: {0}")]
    Plist(String),
    #[error("diskutil's answer has no {0}")]
    Missing(&'static str),
    #[error("could not run diskutil: {0}")]
    Run(String),
    #[error("diskutil failed: {0}")]
    Failed(String),
}

fn dict(bytes: &[u8]) -> Result<plist::Dictionary, MacError> {
    Value::from_reader(std::io::Cursor::new(bytes))
        .map_err(|e| MacError::Plist(e.to_string()))?
        .into_dictionary()
        .ok_or(MacError::Plist("not a dictionary".into()))
}

/// Whole-disk ids from `diskutil list -plist external physical`.
pub fn parse_list(bytes: &[u8]) -> Result<Vec<String>, MacError> {
    let d = dict(bytes)?;
    let ids = d.get("WholeDisks").and_then(Value::as_array).ok_or(MacError::Missing("WholeDisks"))?;
    Ok(ids.iter().filter_map(|v| v.as_string().map(str::to_owned)).collect())
}

fn whole_of(id: &str) -> String {
    // disk3s1s1 -> disk3
    match id.strip_prefix("disk").and_then(|n| n.find('s')) {
        Some(i) => id[..4 + i].to_owned(),
        None => id.to_owned(),
    }
}

/// The physical whole disks the running system lives on, from `diskutil info -plist /`: the parent disk, and
/// for an APFS volume the disks holding its container.
pub fn parse_system_disks(root_info: &[u8]) -> Result<Vec<String>, MacError> {
    let d = dict(root_info)?;
    let mut out = Vec::new();
    if let Some(p) = d.get("ParentWholeDisk").and_then(Value::as_string) {
        out.push(p.to_owned());
    }
    if let Some(stores) = d.get("APFSPhysicalStores").and_then(Value::as_array) {
        for s in stores {
            if let Some(id) = s.as_dictionary().and_then(|s| s.get("APFSPhysicalStore")).and_then(Value::as_string) {
                out.push(whole_of(id));
            }
        }
    }
    if out.is_empty() {
        return Err(MacError::Missing("ParentWholeDisk"));
    }
    Ok(out)
}

/// One disk from `diskutil info -plist diskN`. `system_disks` comes from [`parse_system_disks`].
pub fn parse_card(info: &[u8], system_disks: &[String]) -> Result<CardInfo, MacError> {
    let d = dict(info)?;
    let s = |k: &'static str| d.get(k).and_then(Value::as_string).map(str::to_owned);
    let b = |k: &str| d.get(k).and_then(Value::as_boolean);
    let id = s("DeviceIdentifier").ok_or(MacError::Missing("DeviceIdentifier"))?;
    let size = d
        .get("TotalSize")
        .or_else(|| d.get("Size"))
        .and_then(Value::as_unsigned_integer)
        .ok_or(MacError::Missing("TotalSize"))?;
    Ok(CardInfo {
        name: s("MediaName").or_else(|| s("IORegistryEntryName")).unwrap_or_default(),
        size_bytes: size,
        // Missing keys count against the card: a disk that does not say it is removable is not treated as one.
        removable: b("RemovableMediaOrExternalDevice").or_else(|| b("RemovableMedia")).unwrap_or(false),
        internal: b("Internal").unwrap_or(true),
        whole_disk: b("WholeDisk").unwrap_or(false),
        system_disk: system_disks.contains(&id),
        // A reader or card that reports read-only media (the lock switch down) is not writable.
        write_locked: b("WritableMedia") == Some(false),
        id,
    })
}

fn diskutil(args: &[&str]) -> Result<Vec<u8>, MacError> {
    let out = Command::new("/usr/sbin/diskutil").args(args).output().map_err(|e| MacError::Run(e.to_string()))?;
    if !out.status.success() {
        return Err(MacError::Failed(String::from_utf8_lossy(&out.stderr).trim().to_owned()));
    }
    Ok(out.stdout)
}

/// Every external physical whole disk, with the rules of `card::listable` still to be applied by the caller.
pub fn list_cards() -> Result<Vec<CardInfo>, MacError> {
    let system = parse_system_disks(&diskutil(&["info", "-plist", "/"])?)?;
    let ids = parse_list(&diskutil(&["list", "-plist", "external", "physical"])?)?;
    ids.iter().map(|id| parse_card(&diskutil(&["info", "-plist", id])?, &system)).collect()
}

/// Look at one disk again (the write-time recheck).
pub fn card_now(id: &str) -> Result<CardInfo, MacError> {
    let system = parse_system_disks(&diskutil(&["info", "-plist", "/"])?)?;
    parse_card(&diskutil(&["info", "-plist", id])?, &system)
}

/// Unmount every volume of the disk without ejecting it, so the raw device can be opened. Spotlight and other
/// background services often dissent from a plain unmount of a freshly inserted card, so on refusal it is
/// forced: this program holds nothing open on the card's volumes and never writes to them.
pub fn unmount_disk(id: &str) -> Result<(), MacError> {
    match diskutil(&["unmountDisk", id]) {
        Ok(_) => Ok(()),
        Err(_) => diskutil(&["unmountDisk", "force", id]).map(|_| ()),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::card::{listable, Refusal};

    fn plist(body: &str) -> Vec<u8> {
        format!("<?xml version=\"1.0\" encoding=\"UTF-8\"?><plist version=\"1.0\"><dict>{body}</dict></plist>").into_bytes()
    }

    fn sd(extra: &str) -> Vec<u8> {
        plist(&format!(
            "<key>DeviceIdentifier</key><string>disk4</string><key>MediaName</key><string>Generic SD</string>\
             <key>TotalSize</key><integer>64023257088</integer><key>WholeDisk</key><true/>\
             <key>Internal</key><false/><key>RemovableMediaOrExternalDevice</key><true/>{extra}"
        ))
    }

    #[test]
    fn list_gives_whole_disks() {
        let l = plist("<key>WholeDisks</key><array><string>disk4</string><string>disk5</string></array>");
        assert_eq!(parse_list(&l).unwrap(), ["disk4", "disk5"]);
        assert!(parse_list(&plist("")).is_err());
    }

    #[test]
    fn a_card_in_a_reader() {
        let c = parse_card(&sd("<key>WritableMedia</key><true/>"), &["disk0".into()]).unwrap();
        assert_eq!((c.id.as_str(), c.size_bytes, c.write_locked), ("disk4", 64_023_257_088, false));
        assert_eq!(listable(&c), Ok(()));
    }

    #[test]
    fn lock_switch_down_is_write_locked() {
        let c = parse_card(&sd("<key>WritableMedia</key><false/>"), &[]).unwrap();
        assert!(c.write_locked);
    }

    #[test]
    fn missing_keys_count_against_the_disk() {
        let c = parse_card(&plist("<key>DeviceIdentifier</key><string>disk9</string><key>TotalSize</key><integer>5</integer>"), &[]).unwrap();
        assert_eq!(listable(&c), Err(Refusal::NotWholeDisk));
        assert!(c.internal && !c.removable);
    }

    #[test]
    fn the_system_disk_is_refused_even_when_it_looks_external() {
        let root = plist(
            "<key>ParentWholeDisk</key><string>disk3</string><key>APFSPhysicalStores</key>\
             <array><dict><key>APFSPhysicalStore</key><string>disk4s2</string></dict></array>",
        );
        let sys = parse_system_disks(&root).unwrap();
        assert_eq!(sys, ["disk3", "disk4"]);
        let c = parse_card(&sd(""), &sys).unwrap();
        assert_eq!(listable(&c), Err(Refusal::SystemDisk));
    }

    #[test]
    fn whole_of_strips_slices() {
        assert_eq!(whole_of("disk3s1s1"), "disk3");
        assert_eq!(whole_of("disk12s2"), "disk12");
        assert_eq!(whole_of("disk4"), "disk4");
    }

    #[test]
    fn garbage_is_an_error() {
        assert!(parse_card(b"nonsense", &[]).is_err());
    }
}
