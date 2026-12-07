/**
 * Errors the user must see (docs/ui-rules.md, "Errors"): an error floats at
 * the top of the window, over panels, menus and dialogs, and goes only when
 * it is acknowledged with a touch, a click or a key press. No timer and no
 * next action clears it. `reportError` is the one way in; ErrorToasts.tsx
 * shows them. No React and no Tauri here, so an app without either can use it.
 */

export interface AppError {
  id: number;
  text: string;
  /** Times the same text was reported while it was showing. */
  count: number;
  /** When it first showed (ms), so the key press or click that caused it doesn't also dismiss it. */
  at: number;
}

/** How long an error is on screen before any input dismisses it. */
export const SEEN_AFTER_MS = 600;

const MODIFIER_KEYS = new Set(["Shift", "Control", "Alt", "Meta", "CapsLock", "Fn", "OS"]);

let errors: AppError[] = [];
let next = 1;
const listeners = new Set<() => void>();
const lastByKey = new Map<string, string>();

function set(kept: AppError[]) {
  errors = kept;
  for (const l of listeners) l();
}

/** The errors showing now, oldest first. */
export const currentErrors = (): AppError[] => errors;

export function subscribeErrors(listener: () => void): () => void {
  listeners.add(listener);
  return () => void listeners.delete(listener);
}

/** The words of anything thrown. */
export function errorText(problem: unknown): string {
  if (problem === null || problem === undefined) return "";
  const message = typeof problem === "object" && "message" in problem ? (problem as { message: unknown }).message : problem;
  return String(message).trim();
}

/** Shows an error until it is acknowledged. The same text again only raises its count. */
export function reportError(problem: unknown, now = Date.now()) {
  const text = errorText(problem);
  if (!text) return;
  const same = errors.find((e) => e.text === text);
  set(same ? errors.map((e) => (e === same ? { ...e, count: e.count + 1 } : e)) : [...errors, { id: next++, text, count: 1, at: now }]);
}

/**
 * For an error that is a state read again and again (a sound output's, a
 * sync's): reported when it appears or changes, not on every read. `null`
 * when the state is well.
 */
export function reportState(key: string, text: string | null | undefined, now = Date.now()) {
  const t = text?.trim() ?? "";
  if (t === (lastByKey.get(key) ?? "")) return;
  lastByKey.set(key, t);
  if (t) reportError(t, now);
}

/**
 * Acknowledges errors that have been on screen at least `minVisibleMs`: the
 * ones named in `ids`, or all of them.
 */
export function acknowledgeErrors(minVisibleMs = 0, ids?: number[], now = Date.now()) {
  const kept = errors.filter((e) => (ids !== undefined && !ids.includes(e.id)) || now - e.at < minVisibleMs);
  if (kept.length !== errors.length) set(kept);
}

/** One error's own OK. */
export const acknowledge = (id: number) => acknowledgeErrors(0, [id]);

/** The user pressed a key or touched the screen: everything on screen long enough to be seen goes. */
export const acknowledgeSeen = (now = Date.now()) => acknowledgeErrors(SEEN_AFTER_MS, undefined, now);

/**
 * Whether a key press acknowledges: not a bare modifier, not a held key
 * repeating, and not the copy shortcut (the user is taking the text away).
 */
export function keyAcknowledges(e: { key: string; repeat?: boolean; metaKey?: boolean; ctrlKey?: boolean }): boolean {
  if (e.repeat || MODIFIER_KEYS.has(e.key)) return false;
  return !((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === "c");
}

/**
 * The safety net for a failure nothing caught: a rejected promise is shown
 * too. A cancelled picker or request isn't a failure. Returns the remover.
 */
export function reportUnhandledRejections(target: Pick<Window, "addEventListener" | "removeEventListener">): () => void {
  const listener = (event: PromiseRejectionEvent) => {
    const reason: unknown = event.reason;
    if ((reason as { name?: unknown } | null)?.name === "AbortError") return;
    const text = errorText(reason);
    if (text) reportError(`Something failed unexpectedly: ${text}. Try again, or restart the app if it keeps happening.`);
  };
  target.addEventListener("unhandledrejection", listener);
  return () => target.removeEventListener("unhandledrejection", listener);
}

/** For tests. */
export function resetErrors() {
  lastByKey.clear();
  set([]);
}
