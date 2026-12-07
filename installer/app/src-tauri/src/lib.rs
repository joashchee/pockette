//! The installer's backend. Slow work runs on blocking threads, never on the UI thread; every error is a message for
//! the user (the frontend floats it until acknowledged).

use pockette_fetch::libmali::{fetch, is_verified, BLOB, EULA};
use serde::Serialize;
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, Ordering};
use tauri::{AppHandle, Emitter, Manager};

static CANCEL: AtomicBool = AtomicBool::new(false);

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

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    tauri::Builder::default()
        .invoke_handler(tauri::generate_handler![app_info, libmali_cached, libmali_licence, libmali_download, libmali_cancel, list_cards])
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
        .run(tauri::generate_context!())
        .expect("error while running the Pockette Installer");
}
