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

/** A card that may be offered (only those the card-safety rules allow). */
export interface Card {
  id: string;
  name: string;
  size_bytes: number;
  /** Why it cannot be written now (the lock switch), or null. */
  not_writable: string | null;
}
export const listCards = () => invoke<Card[]>("list_cards");

export interface ImageInfo {
  path: string;
  name: string;
  size_bytes: number;
  /** The signed version comment ("pockette 0.1.0") of a checked release, or null for a file with no signed list beside it. */
  release: string | null;
}
/** Checks a picked image file: a card image, and a signed release when its signed list is beside it. */
export const inspectImage = (path: string) => invoke<ImageInfo>("inspect_image", { path });

export type WritePhase = "write" | "check" | "finish";
/** Erases the confirmed card and writes the image, with a full read-back, then ejects it. */
export async function writeCard(
  card: Card,
  image: ImageInfo,
  onProgress: (phase: WritePhase, share: number) => void,
): Promise<{ ejected: boolean }> {
  const stop = await listen<{ phase: WritePhase; done: number; total: number }>("card-progress", (e) => {
    if (e.payload.total > 0) onProgress(e.payload.phase, e.payload.done / e.payload.total);
  });
  try {
    return await invoke<{ ejected: boolean }>("write_card", { id: card.id, sizeBytes: card.size_bytes, image: image.path });
  } finally {
    stop();
  }
}
export const writeCancel = () => invoke("write_cancel");

/** "62.7 GB", as the Finder counts. */
export function sizeText(bytes: number): string {
  return bytes >= 1e9 ? `${(bytes / 1e9).toFixed(1)} GB` : `${Math.round(bytes / 1e6)} MB`;
}
