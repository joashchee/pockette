// The completion estimate's rule, with no React in it: the screen's hook
// (estimate.ts) and the cells' bar (cells/progress.ts) share it.
//
// The rate is measured from the first value seen, not from zero, so a bar
// that starts partway isn't skewed. The estimate is held steady and only
// redone when the work crosses a milestone or every 10 seconds. A value that
// drops (a scan moving on to its next pass) starts over.

const MILESTONES = [0.2, 0.4, 0.6, 0.8, 0.9];
const REESTIMATE_MS = 10_000;
/** Measurements over less time than this are noise, and work this short needs no estimate. */
const MIN_ELAPSED_MS = 1_000;

export interface CompletionEstimate {
  /** When the work should finish (ms since epoch). */
  finishAt: number;
  /** Remaining time when the estimate was made. */
  remainingMs: number;
}

function milestonesPassed(value: number): number {
  return MILESTONES.filter((m) => value >= m).length;
}

export class Estimator {
  private baseline: { at: number; value: number } | null = null;
  private last = { at: 0, milestones: 0 };
  /** The estimate as it stands. */
  estimate: CompletionEstimate | null = null;

  /** `value` is 0 to 1, or undefined while the work can't be counted. */
  update(value: number | undefined, now: number): CompletionEstimate | null {
    if (value === undefined || value >= 1) {
      this.baseline = null;
      return (this.estimate = null);
    }
    const base = this.baseline;
    if (!base || value < base.value) {
      this.baseline = { at: now, value };
      this.last = { at: now, milestones: milestonesPassed(value) };
      return (this.estimate = null);
    }
    const elapsed = now - base.at;
    const milestones = milestonesPassed(value);
    const due = milestones > this.last.milestones || now - this.last.at >= REESTIMATE_MS;
    if (!due || elapsed < MIN_ELAPSED_MS) return this.estimate;
    this.last = { at: now, milestones };
    const done = value - base.value;
    // No progress since the baseline: nothing to estimate from yet.
    if (done <= 0) return this.estimate;
    const remainingMs = ((1 - value) * elapsed) / done;
    return (this.estimate = { finishAt: now + remainingMs, remainingMs });
  }
}

/** "About 4 min left, done around 14:32". */
export function describeEstimate(e: CompletionEstimate): string {
  const s = e.remainingMs / 1000;
  let left: string;
  if (s < 10) left = "A few seconds left";
  else if (s < 60) left = `About ${Math.round(s / 5) * 5} seconds left`;
  else if (s < 3600) left = `About ${Math.round(s / 60)} min left`;
  else {
    const h = Math.floor(s / 3600);
    const m = Math.round((s % 3600) / 60);
    left = `About ${h} h${m ? ` ${m} min` : ""} left`;
  }
  if (s < 60) return left;
  const finish = new Date(e.finishAt);
  const sameDay = finish.toDateString() === new Date().toDateString();
  const clock = finish.toLocaleTimeString([], { hour: "numeric", minute: "2-digit" });
  return `${left}, done around ${sameDay ? clock : `${finish.toLocaleDateString([], { weekday: "short" })} ${clock}`}`;
}
