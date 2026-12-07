//! What the installer writes to the card's BOOT partition after the image: the board file (`docs/BOARD-FILE.md`,
//! format 1), Arm's driver when the user fetched it, and the setup log. Each file is written whole to a `.tmp`, read
//! back, then renamed over the real name, so a pulled card leaves the old file or none. Platform-free: the caller
//! mounts BOOT and passes its folder.

use ansiapps_card::write::Written;
use serde::Deserialize;
use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};

pub const BOARD_DIR: &str = "pockette";
pub const BOARD_FILE: &str = "board.txt";
pub const SETUP_LOG: &str = "setup-log.txt";

/// The panels the installer may name: the first slice knows only Panel 4 (`docs/PANELS.md`).
pub const PANELS: &[(&str, &str)] = &[("panel4", "Panel 4 (the one tested)")];

/// What the user chose in the board step.
#[derive(Clone, Debug, Deserialize)]
pub struct Board {
    pub panel: String,
    /// What the user typed from the back of the console; may be empty.
    pub board_name: String,
}

/// The board file's text, or why it cannot be written (a message for the user).
pub fn board_text(board: &Board, written_utc: &str, by: &str) -> Result<String, String> {
    if !PANELS.iter().any(|(id, _)| *id == board.panel) {
        return Err(format!("This installer does not know the panel \"{}\".", board.panel));
    }
    let name = board.board_name.trim();
    if name.len() > 64 || !name.chars().all(|c| c.is_ascii_graphic() || c == ' ') {
        return Err("The board name can have up to 64 letters, digits, spaces and plain punctuation (no accents).".into());
    }
    let mut t = format!("format: 1\npanel: {}\nconfirmed-by: installer\n", board.panel);
    if !name.is_empty() {
        t.push_str(&format!("board-name: {name}\n"));
    }
    t.push_str(&format!("written: {written_utc}\nby: {by}\n"));
    Ok(t)
}

/// Writes `text` to `dir/name` through a `.tmp` that is read back before the rename.
pub fn write_checked(dir: &Path, name: &str, text: &str) -> Result<PathBuf, String> {
    fs::create_dir_all(dir).map_err(|e| format!("Could not make the folder {name} goes in on the card: {e}."))?;
    let tmp = dir.join(format!("{name}.tmp"));
    let dst = dir.join(name);
    {
        let mut f = fs::File::create(&tmp).map_err(|e| format!("Could not write {name} to the card: {e}."))?;
        f.write_all(text.as_bytes()).and_then(|_| f.sync_all()).map_err(|e| format!("Could not write {name} to the card: {e}."))?;
    }
    let back = fs::read(&tmp).map_err(|e| format!("Could not read {name} back from the card: {e}."))?;
    if back != text.as_bytes() {
        let _ = fs::remove_file(&tmp);
        return Err(format!("{name} read back from the card differs from what was written: the card may be failing."));
    }
    fs::rename(&tmp, &dst).map_err(|e| format!("Could not put {name} in place on the card: {e}."))?;
    Ok(dst)
}

/// The setup log: what ran, the image and its hashes as written and read back, the board file and the driver.
pub fn setup_log(lines: &[String], image: &str, release: Option<&str>, written: &Written) -> String {
    let mut t = String::from("Pockette setup log\n");
    t.push_str(&format!("image: {image}\nrelease: {}\n", release.unwrap_or("none (a file with no signed list beside it)")));
    for (name, offset, len, sha) in &written.regions {
        t.push_str(&format!("region: {name} at {offset} bytes, {len} bytes, sha256 {sha}\n"));
    }
    t.push_str(&format!("table: sha256 {}\n", written.table_sha256));
    for l in lines {
        t.push_str(l);
        t.push('\n');
    }
    t.push_str("end\n");
    t
}

/// Everything after the image, on BOOT mounted at `boot`: the board file, Arm's driver (when `libmali` names the
/// downloaded blob and licence), then the setup log last, which says what the others were. `stamp` is (UTC time, writer).
pub fn write_boot_files(
    boot: &Path,
    board: &Board,
    libmali: Option<(&Path, &Path)>,
    image: &str,
    release: Option<&str>,
    written: &Written,
    stamp: (&str, &str),
) -> Result<(), String> {
    let (now_utc, by) = stamp;
    let mut log = vec![format!("written: {now_utc}"), format!("by: {by}")];
    let dir = boot.join(BOARD_DIR);
    write_checked(&dir, BOARD_FILE, &board_text(board, now_utc, by)?)?;
    log.push(format!("board file: {BOARD_DIR}/{BOARD_FILE}, panel {}", board.panel));
    match libmali {
        Some((blob, eula)) => {
            pockette_fetch::libmali::write_to_card(boot, blob, eula).map_err(|e| format!("Arm's driver could not be written to the card: {e}"))?;
            log.push(format!("arm driver: {} {} written with its licence", pockette_fetch::libmali::CARD_DIR, pockette_fetch::libmali::DRIVER_VERSION));
        }
        None => log.push("arm driver: not chosen (Panfrost)".into()),
    }
    write_checked(&dir, SETUP_LOG, &setup_log(&log, image, release, written))?;
    Ok(())
}

/// The volume name and mount point from `diskutil info <partition>` (its text form: `   Volume Name:   BOOT`).
pub fn volume_and_mount(info: &str) -> (String, Option<String>) {
    let field = |key: &str| {
        info.lines().find_map(|l| l.trim_start().strip_prefix(key).and_then(|r| r.strip_prefix(':')).map(|v| v.trim().to_string()))
    };
    let mount = field("Mount Point").filter(|m| m.starts_with('/'));
    (field("Volume Name").unwrap_or_default(), mount)
}

/// UTC now as ISO 8601, without a date crate.
pub fn now_utc() -> String {
    let s = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0);
    iso_utc(s)
}

pub fn iso_utc(secs: u64) -> String {
    let (days, rem) = (secs / 86400, secs % 86400);
    // civil from days (Howard Hinnant's algorithm)
    let z = days as i64 + 719_468;
    let era = z.div_euclid(146_097);
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = if mp < 10 { mp + 3 } else { mp - 9 };
    let y = yoe + era * 400 + if m <= 2 { 1 } else { 0 };
    format!("{y:04}-{m:02}-{d:02}T{:02}:{:02}:{:02}Z", rem / 3600, rem % 3600 / 60, rem % 60)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn dir(name: &str) -> PathBuf {
        let d = std::env::temp_dir().join(format!("pockette-boot-{name}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&d);
        fs::create_dir_all(&d).unwrap();
        d
    }

    fn board(name: &str) -> Board {
        Board { panel: "panel4".into(), board_name: name.into() }
    }

    #[test]
    fn board_file_is_format_1() {
        let t = board_text(&board(" R36S-V20 2023-12-23 "), "2026-12-07T10:15:00Z", "pockette-installer 0.1.0").unwrap();
        assert_eq!(t, "format: 1\npanel: panel4\nconfirmed-by: installer\nboard-name: R36S-V20 2023-12-23\nwritten: 2026-12-07T10:15:00Z\nby: pockette-installer 0.1.0\n");
        let t = board_text(&board(""), "x", "y").unwrap();
        assert!(!t.contains("board-name"));
    }

    #[test]
    fn unknown_panel_and_bad_names_are_refused() {
        assert!(board_text(&Board { panel: "panel9".into(), board_name: String::new() }, "x", "y").is_err());
        assert!(board_text(&board("R36S\nformat: 2"), "x", "y").is_err());
        assert!(board_text(&board("Ré"), "x", "y").is_err());
        assert!(board_text(&board(&"x".repeat(65)), "x", "y").is_err());
    }

    #[test]
    fn written_whole_and_no_tmp_left() {
        let d = dir("whole");
        write_checked(&d, "board.txt", "old\n").unwrap();
        write_checked(&d, "board.txt", "new\n").unwrap();
        assert_eq!(fs::read_to_string(d.join("board.txt")).unwrap(), "new\n");
        assert!(!d.join("board.txt.tmp").exists());
    }

    #[test]
    fn boot_files_without_the_driver() {
        let d = dir("files");
        let w = Written { regions: vec![("Pockette".into(), 512, 1024, "ab".repeat(32))], table_sha256: "cd".repeat(32) };
        write_boot_files(&d, &board("R36S"), None, "pockette-0.1.0.img", Some("pockette 0.1.0"), &w, ("2026-12-07T10:15:00Z", "test")).unwrap();
        let b = fs::read_to_string(d.join("pockette/board.txt")).unwrap();
        assert!(b.starts_with("format: 1\npanel: panel4\n"));
        let log = fs::read_to_string(d.join("pockette/setup-log.txt")).unwrap();
        assert!(log.contains("release: pockette 0.1.0"));
        assert!(log.contains(&format!("sha256 {}", "ab".repeat(32))) && log.contains(&format!("table: sha256 {}", "cd".repeat(32))));
        assert!(log.contains("arm driver: not chosen"));
        assert!(log.ends_with("end\n"));
        assert!(!d.join("pockette/libmali").exists());
    }

    #[test]
    fn a_bad_board_writes_nothing() {
        let d = dir("bad");
        let w = Written { regions: vec![], table_sha256: String::new() };
        assert!(write_boot_files(&d, &Board { panel: "nope".into(), board_name: String::new() }, None, "i", None, &w, ("t", "b")).is_err());
        assert!(!d.join("pockette/board.txt").exists() && !d.join("pockette/setup-log.txt").exists());
    }

    #[test]
    fn diskutil_info_text() {
        let t = "   Device Identifier:         disk4s1\n   Volume Name:               BOOT\n\n   Mounted:                   Yes\n   Mount Point:               /Volumes/BOOT 1\n";
        assert_eq!(volume_and_mount(t), ("BOOT".to_string(), Some("/Volumes/BOOT 1".to_string())));
        let t = "   Volume Name:               Not applicable (no file system)\n   Mounted:                   Not applicable (no file system)\n   Mount Point:               Not applicable (no file system)\n";
        assert_eq!(volume_and_mount(t).1, None);
    }

    #[test]
    fn iso_dates() {
        assert_eq!(iso_utc(0), "1970-01-01T00:00:00Z");
        assert_eq!(iso_utc(1_796_638_500), "2026-12-07T10:15:00Z");
        assert_eq!(iso_utc(951_782_400), "2000-02-29T00:00:00Z");
    }
}
