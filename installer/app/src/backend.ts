/** The Rust side's commands (src-tauri/src/lib.rs). Each rejects with a message written for the user. */
import { invoke } from "@tauri-apps/api/core";
import { listen } from "@tauri-apps/api/event";

export interface AppInfo {
  version: string;
  commit: string;
}

export const appInfo = () => invoke<AppInfo>("app_info");
/** True when Arm's driver and its licence are already downloaded and checked. */
export const libmaliCached = () => invoke<boolean>("libmali_cached");
/** Downloads (or reuses) Arm's licence and returns its text, to show before the driver is fetched. */
export const libmaliLicence = () => invoke<string>("libmali_licence");
/** Downloads Arm's driver; `onProgress` gets 0 to 1. */
export async function libmaliDownload(onProgress: (share: number) => void): Promise<void> {
  const stop = await listen<{ done: number; total: number }>("libmali-progress", (e) => {
    if (e.payload.total > 0) onProgress(e.payload.done / e.payload.total);
  });
  try {
    await invoke("libmali_download");
  } finally {
    stop();
  }
}
export const libmaliCancel = () => invoke("libmali_cancel");
