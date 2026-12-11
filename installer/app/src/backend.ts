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

/** What is on a card: the console's original firmware, Pockette, or something else. */
export type CardKind = "stock" | "pockette" | "other";
export const cardKind = (card: Card) => invoke<CardKind>("card_kind", { id: card.id });
/** Copies the card to the file `dest`, checked by reading both again; `onProgress` gets 0 to 1. */
export async function backupCard(card: Card, dest: string, onProgress: (share: number) => void): Promise<{ bytes: number; sha256: string }> {
  const stop = await listen<{ done: number; total: number }>("backup-progress", (e) => {
    if (e.payload.total > 0) onProgress(e.payload.done / e.payload.total);
  });
  try {
    return await invoke("backup_card", { id: card.id, sizeBytes: card.size_bytes, dest });
  } finally {
    stop();
  }
}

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
/** What was written and read back: kept until the BOOT files are written. */
export interface WrittenInfo {
  regions: [string, number, number, string][];
  table_sha256: string;
}
/** Erases the confirmed card and writes the image, with a full read-back. The card stays in for `finishCard`. */
export async function writeCard(
  card: Card,
  image: ImageInfo,
  onProgress: (phase: WritePhase, share: number) => void,
): Promise<WrittenInfo> {
  const stop = await listen<{ phase: WritePhase; done: number; total: number }>("card-progress", (e) => {
    if (e.payload.total > 0) onProgress(e.payload.phase, e.payload.done / e.payload.total);
  });
  try {
    return await invoke<WrittenInfo>("write_card", { id: card.id, sizeBytes: card.size_bytes, image: image.path });
  } finally {
    stop();
  }
}
export const writeCancel = () => invoke("write_cancel");

/** The panels the board step offers, as [id, label]. */
export const panels = () => invoke<[string, string][]>("panels");
export interface Board {
  panel: string;
  board_name: string;
}
/** Adds the board file, Arm's driver (when chosen) and the setup log to the card's BOOT drive, then ejects it. */
export const finishCard = (card: Card, board: Board, libmali: boolean, image: ImageInfo, written: WrittenInfo) =>
  invoke<{ ejected: boolean }>("finish_card", { id: card.id, board, libmali, imageName: image.name, release: image.release, written });

/** Calls `onAsk` when the window is closed or the app quit while a card is being written. */
export const onQuitRequested = (onAsk: () => void) => listen("quit-requested", () => onAsk());
/** Stops the write and quits (after the user said so). */
export const quitNow = () => invoke("quit_now");

/** The newest published release (pre-releases included until the beta), its signed list checked. */
export interface NewestRelease {
  tag: string;
  /** The signed version, e.g. "pockette 0.1.0". */
  version: string;
  /** The card image in it, or null if it has none this installer can write. */
  image: string | null;
}
export const releaseNewest = () => invoke<NewestRelease>("release_newest");
/** Downloads the release's image, checked against its signed list; resolves to what the image step shows. */
export async function releaseDownload(r: NewestRelease, onProgress: (share: number) => void, onPhase?: (label: string) => void): Promise<ImageInfo> {
  const stop = await listen<{ done: number; total: number }>("release-progress", (e) => {
    if (e.payload.total > 0) onProgress(e.payload.done / e.payload.total);
  });
  const stopPhase = await listen<string>("release-phase", (e) => onPhase?.(e.payload));
  try {
    return await invoke<ImageInfo>("release_download", { tag: r.tag, image: r.image });
  } finally {
    stop();
    stopPhase();
  }
}
/** Stops a download (Arm's driver or a release). */
export const downloadCancel = () => invoke("libmali_cancel");

/** "62.7 GB", as the Finder counts. */
export function sizeText(bytes: number): string {
  return bytes >= 1e9 ? `${(bytes / 1e9).toFixed(1)} GB` : `${Math.round(bytes / 1e6)} MB`;
}
