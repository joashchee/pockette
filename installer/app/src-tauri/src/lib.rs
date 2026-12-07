//! The installer's backend. Slow work runs on blocking threads, never on the UI thread; every error is a message for
//! the user (the frontend floats it until acknowledged).

mod boot;
mod flow;

use pockette_fetch::libmali::{fetch, is_verified, BLOB, EULA};
use serde::Serialize;
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, Ordering};
use tauri::{AppHandle, Emitter, Manager};

static CANCEL: AtomicBool = AtomicBool::new(false);
/// The card write's own Stop, apart from the download's.
static WRITE_CANCEL: AtomicBool = AtomicBool::new(false);
/// True while a card is being written or finished: quitting then asks first.
static WRITING: AtomicBool = AtomicBool::new(false);

/// Sets `WRITING` for as long as it lives.
struct Busy;
impl Busy {
    fn new() -> Busy {
        WRITING.store(true, Ordering::SeqCst);
        Busy
    }
}
impl Drop for Busy {
    fn drop(&mut self) {
        WRITING.store(false, Ordering::SeqCst);
    }
}

#[derive(Serialize)]
struct AppInfo {
    version: String,
    commit: String,
}

#[derive(Clone, Serialize)]
struct Progress {
    done: u64,
    total: u64,
}

#[tauri::command]
fn app_info(app: AppHandle) -> AppInfo {
    AppInfo { version: app.package_info().version.to_string(), commit: env!("POCKETTE_COMMIT").into() }
}

/// Where downloads are kept between runs.
fn cache(app: &AppHandle) -> Result<PathBuf, String> {
    app.path().app_cache_dir().map(|d| d.join("libmali")).map_err(|e| format!("Could not find a folder for downloads: {e}."))
}

#[tauri::command]
async fn libmali_cached(app: AppHandle) -> Result<bool, String> {
    let dir = cache(&app)?;
    tauri::async_runtime::spawn_blocking(move || is_verified(&BLOB, &dir.join(BLOB.name)) && is_verified(&EULA, &dir.join(EULA.name)))
        .await
        .map_err(|e| e.to_string())
}

#[tauri::command]
async fn libmali_licence(app: AppHandle) -> Result<String, String> {
    let dir = cache(&app)?;
    tauri::async_runtime::spawn_blocking(move || {
        CANCEL.store(false, Ordering::Relaxed);
        let path = fetch(&EULA, &dir, &mut |_, _| {}, &CANCEL).map_err(|e| e.to_string())?;
        std::fs::read_to_string(&path).map_err(|e| format!("Could not read Arm's licence: {e}."))
    })
    .await
    .map_err(|e| e.to_string())?
}

#[tauri::command]
async fn libmali_download(app: AppHandle) -> Result<(), String> {
    let dir = cache(&app)?;
    let handle = app.clone();
    tauri::async_runtime::spawn_blocking(move || {
        CANCEL.store(false, Ordering::Relaxed);
        // at most about 100 progress events for 60 MB
        let mut last = 0u64;
        let mut progress = |done: u64, total: u64| {
            if done == total || done >= last + total / 100 {
                last = done;
                let _ = handle.emit("libmali-progress", Progress { done, total });
            }
        };
        fetch(&EULA, &dir, &mut |_, _| {}, &CANCEL).map_err(|e| e.to_string())?;
        fetch(&BLOB, &dir, &mut progress, &CANCEL).map(|_| ()).map_err(|e| e.to_string())
    })
    .await
    .map_err(|e| e.to_string())?
}

#[tauri::command]
fn libmali_cancel() {
    CANCEL.store(true, Ordering::Relaxed);
}

/// A card the user may choose, as the frontend shows it.
#[derive(Serialize)]
struct Card {
    id: String,
    name: String,
    size_bytes: u64,
    /// Why it cannot be written now (the lock switch), or none.
    not_writable: Option<String>,
}

/// The cards that may be offered: external, removable, whole, not the system disk, with a size. Anything else is
/// never shown. Listing only: nothing is opened or written.
#[tauri::command]
async fn list_cards() -> Result<Vec<Card>, String> {
    #[cfg(target_os = "macos")]
    {
        use ansiapps_card::card::{listable, writable};
        tauri::async_runtime::spawn_blocking(|| {
            let all = ansiapps_card::macos::list_cards().map_err(|e| format!("Could not list the cards: {e}."))?;
            Ok(all
                .into_iter()
                .filter(|c| listable(c).is_ok())
                .map(|c| Card {
                    not_writable: writable(&c).err().map(|r| r.to_string()),
                    id: c.id,
                    name: c.name,
                    size_bytes: c.size_bytes,
                })
                .collect())
        })
        .await
        .map_err(|e| e.to_string())?
    }
    #[cfg(not(target_os = "macos"))]
    {
        Err("Listing cards works only on macOS for now.".into())
    }
}

/// Looks at an image file the user picked (`flow::inspect`): a card image, and a signed release when its signed list is beside it.
#[tauri::command]
async fn inspect_image(path: String) -> Result<flow::ImageInfo, String> {
    tauri::async_runtime::spawn_blocking(move || flow::inspect(std::path::Path::new(&path), pockette_fetch::release::RELEASE_PUBLIC_KEY))
        .await
        .map_err(|e| e.to_string())?
}

#[derive(Clone, Serialize)]
struct WriteProgress {
    /// "write", "check" or "finish"
    phase: &'static str,
    done: u64,
    total: u64,
}

/// What was written and read back, kept by the page until the BOOT files are written (`finish_card`).
#[derive(Clone, Serialize, serde::Deserialize)]
struct WrittenInfo {
    regions: Vec<(String, u64, u64, String)>,
    table_sha256: String,
}

#[derive(Serialize)]
struct FinishDone {
    /// False when the card was finished but macOS would not eject it.
    ejected: bool,
}

/// Erases the card the user confirmed (`id`, with the size they saw) and writes the image to it, with a full
/// read-back. The card stays in; `finish_card` adds the BOOT files and ejects it.
/// The card is looked at again first: a different card, or one now locked, is refused before anything is opened.
#[tauri::command]
async fn write_card(app: AppHandle, id: String, size_bytes: u64, image: String) -> Result<WrittenInfo, String> {
    #[cfg(target_os = "macos")]
    {
        use ansiapps_card::card::{recheck_for_write, Confirmed};
        use ansiapps_card::write::Phase;
        tauri::async_runtime::spawn_blocking(move || {
            let _busy = Busy::new();
            WRITE_CANCEL.store(false, Ordering::Relaxed);
            let now = ansiapps_card::macos::card_now(&id).map_err(|_| "The card is not there any more. Put it back and choose it again.".to_string())?;
            recheck_for_write(&Confirmed { id: id.clone(), size_bytes }, &now).map_err(|r| format!("Nothing was written: {r}."))?;
            ansiapps_card::macos::unmount_disk(&id).map_err(|e| format!("Nothing was written: the card's volumes could not be closed ({e}). Quit any app using the card and try again."))?;
            let mut dev = ansiapps_card::rawdev::open_write(&id).map_err(|e| match e.kind() {
                std::io::ErrorKind::PermissionDenied => "Nothing was written: writing a card needs your password, and it was not given.".to_string(),
                _ => format!("Nothing was written: the card could not be opened for writing ({e})."),
            })?;
            let mut last = (Phase::Prepare, 0u64);
            let mut progress = |phase: Phase, _: &str, done: u64, total: u64| {
                if phase != last.0 || done == total || done >= last.1 + total / 200 {
                    last = (phase, done);
                    let phase = match phase {
                        Phase::Prepare | Phase::Write => "write",
                        Phase::ReadBack => "check",
                        Phase::Table => "finish",
                    };
                    let _ = app.emit("card-progress", WriteProgress { phase, done, total });
                }
            };
            let w = flow::write_image(&mut dev, std::path::Path::new(&image), now.size_bytes, &WRITE_CANCEL, &mut progress)?;
            drop(dev);
            Ok(WrittenInfo { regions: w.regions, table_sha256: w.table_sha256 })
        })
        .await
        .map_err(|e| e.to_string())?
    }
    #[cfg(not(target_os = "macos"))]
    {
        let _ = (app, id, size_bytes, image);
        Err("Writing cards works only on macOS for now.".into())
    }
}

#[tauri::command]
fn write_cancel() {
    WRITE_CANCEL.store(true, Ordering::Relaxed);
}

/// The panels the board step offers: (id, label).
#[tauri::command]
fn panels() -> Vec<(String, String)> {
    boot::PANELS.iter().map(|(a, b)| (a.to_string(), b.to_string())).collect()
}

/// After `write_card`: mounts the card's BOOT drive, writes the board file, Arm's driver when `libmali` is set (it
/// must have been downloaded and checked), and the setup log, each read back; then ejects the card. Can be run
/// again on the same card if it failed (the card already holds the image).
#[tauri::command]
async fn finish_card(
    app: AppHandle,
    id: String,
    board: boot::Board,
    libmali: bool,
    image_name: String,
    release: Option<String>,
    written: WrittenInfo,
) -> Result<FinishDone, String> {
    // checked before anything is touched, so a bad board name never leaves a half-finished card
    boot::board_text(&board, "", "")?;
    let dir = cache(&app)?;
    let by = format!("pockette-installer {}", app.package_info().version);
    #[cfg(target_os = "macos")]
    {
        tauri::async_runtime::spawn_blocking(move || {
            let _busy = Busy::new();
            let (blob, eula) = (dir.join(BLOB.name), dir.join(EULA.name));
            if libmali && !(is_verified(&BLOB, &blob) && is_verified(&EULA, &eula)) {
                return Err("Arm's driver is not downloaded and checked yet: download it first, or turn Faster graphics off.".to_string());
            }
            let mount = mac_boot::mount_boot(&id)?;
            let w = ansiapps_card::write::Written { regions: written.regions, table_sha256: written.table_sha256 };
            let result = boot::write_boot_files(
                &mount,
                &board,
                if libmali { Some((blob.as_path(), eula.as_path())) } else { None },
                &image_name,
                release.as_deref(),
                &w,
                (&boot::now_utc(), &by),
            );
            let ejected = mac_boot::eject(&id);
            result.map(|_| FinishDone { ejected })
        })
        .await
        .map_err(|e| e.to_string())?
    }
    #[cfg(not(target_os = "macos"))]
    {
        let _ = (dir, by, id, libmali, image_name, release, written);
        Err("Finishing cards works only on macOS for now.".into())
    }
}

/// Quitting while a card is being written: the page asked and the user said quit. Stops the write first.
#[tauri::command]
fn quit_now(app: AppHandle) {
    WRITE_CANCEL.store(true, Ordering::SeqCst);
    WRITING.store(false, Ordering::SeqCst);
    app.exit(0);
}

#[cfg(target_os = "macos")]
mod mac_boot {
    use std::path::PathBuf;
    use std::process::Command;

    fn diskutil(args: &[&str]) -> Result<Vec<u8>, String> {
        let o = Command::new("/usr/sbin/diskutil").args(args).output().map_err(|e| e.to_string())?;
        if o.status.success() {
            Ok(o.stdout)
        } else {
            Err(String::from_utf8_lossy(&o.stderr).trim().to_string())
        }
    }

    /// The mount point of the card's first partition, which must be a FAT volume named BOOT.
    pub fn mount_boot(id: &str) -> Result<PathBuf, String> {
        let part = format!("{id}s1");
        let again = "The image is written and checked, but its BOOT drive could not be opened to add the board file. Take the card out, put it back in, and press Finish again.";
        let _ = diskutil(&["mount", &part]);
        let info = diskutil(&["info", &part]).map_err(|_| again.to_string())?;
        let (name, mount) = super::boot::volume_and_mount(&String::from_utf8_lossy(&info));
        if !name.eq_ignore_ascii_case("BOOT") {
            return Err(format!("The card's first partition is \"{name}\", not Pockette's BOOT drive: nothing more was written. Write the image again."));
        }
        mount.map(PathBuf::from).ok_or_else(|| again.to_string())
    }

    pub fn eject(id: &str) -> bool {
        diskutil(&["eject", id]).is_ok()
    }
}
#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    tauri::Builder::default()
        .plugin(tauri_plugin_dialog::init())
        .invoke_handler(tauri::generate_handler![
            app_info, libmali_cached, libmali_licence, libmali_download, libmali_cancel, list_cards, inspect_image, write_card, write_cancel,
            panels, finish_card, quit_now
        ])
        .setup(|app| {
            // the window is made here, after the page's static splash is ready to paint (fast start)
            tauri::WebviewWindowBuilder::new(app, "main", tauri::WebviewUrl::default())
                .title("Pockette Installer")
                .inner_size(820.0, 640.0)
                .min_inner_size(640.0, 480.0)
                .background_color(tauri::window::Color(0x14, 0x16, 0x1a, 0xff))
                .build()?;
            Ok(())
        })
        .on_window_event(|window, event| {
            // closing the window mid-write: ask in the page first (the card would hold an empty table: safe, but unfinished)
            if let tauri::WindowEvent::CloseRequested { api, .. } = event {
                if WRITING.load(Ordering::SeqCst) {
                    api.prevent_close();
                    let _ = window.emit("quit-requested", ());
                }
            }
        })
        .build(tauri::generate_context!())
        .expect("error while running the Pockette Installer")
        .run(|app, event| {
            // Cmd-Q mid-write: the same question
            if let tauri::RunEvent::ExitRequested { api, code, .. } = event {
                if code.is_none() && WRITING.load(Ordering::SeqCst) {
                    api.prevent_exit();
                    let _ = app.emit("quit-requested", ());
                }
            }
        });
}
