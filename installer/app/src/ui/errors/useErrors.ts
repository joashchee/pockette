/** React hooks over errors.ts. */
import { useCallback, useState, useSyncExternalStore } from "react";
import { currentErrors, reportError, subscribeErrors, type AppError } from "./errors";

export function useErrors(): AppError[] {
  return useSyncExternalStore(subscribeErrors, currentErrors, currentErrors);
}

/**
 * A component's own error state that also floats: setting a message reports
 * it (after `what`, when given), and setting null clears only the
 * component's copy, never the floating error. Route every `setError`-style
 * state through this.
 */
export function useReportedError(what = ""): [string | null, (text: string | null) => void] {
  const [error, setError] = useState<string | null>(null);
  const set = useCallback(
    (text: string | null) => {
      setError(text);
      if (text) reportError(what ? `${what}: ${text}` : text);
    },
    [what],
  );
  return [error, set];
}
