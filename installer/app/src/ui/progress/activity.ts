/**
 * Feedback for anything the user sets off (docs/ui-rules.md, "Progress and
 * feedback"). Wrap the work in `runActivity` and it shows in the activity
 * area (ActivityStatus.tsx) with a ProgressBar until it settles:
 *
 * - Countable work: call `update({ value })` with 0 to 1 as it goes.
 * - Work with no knowable length: leave `value` unset and the bar sweeps.
 * - Work of a known duration: pass `durationMs` and the bar fills over it.
 *
 * `key` names the thing being worked on, so its own control can show it is
 * busy through `isBusy(key)`. The result is the caller's to report (a status
 * message, or `reportError` on failure); this only covers the wait.
 */
import { useCallback, useRef, useState } from "react";

export interface Activity {
  id: number;
  label: string;
  /** 0–1 once the work is countable; unset keeps the bar indeterminate. */
  value?: number;
  /** Set when the work's duration is known in advance: a timed bar. */
  durationMs?: number;
  key?: string;
}

export type ActivityUpdate = (patch: { label?: string; value?: number }) => void;

export type RunActivity = <T>(label: string, task: (update: ActivityUpdate) => Promise<T>, key?: string, durationMs?: number) => Promise<T>;

export function useActivities() {
  const [activities, setActivities] = useState<Activity[]>([]);
  const nextId = useRef(0);

  const runActivity: RunActivity = useCallback(async (label, task, key, durationMs) => {
    const id = ++nextId.current;
    setActivities((list) => [...list, { id, label, key, durationMs }]);
    const update: ActivityUpdate = (patch) => setActivities((list) => list.map((a) => (a.id === id ? { ...a, ...patch } : a)));
    try {
      return await task(update);
    } finally {
      setActivities((list) => list.filter((a) => a.id !== id));
    }
  }, []);

  const isBusy = useCallback((key: string) => activities.some((a) => a.key === key), [activities]);

  return { activities, runActivity, isBusy };
}
