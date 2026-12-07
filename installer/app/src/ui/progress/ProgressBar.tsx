/**
 * The one progress bar for every "this is taking a moment" moment
 * (docs/ui-rules.md, "Progress and feedback"). Three modes, by what can be
 * known about the work:
 *
 * - `value` (0 to 1): determinate, for countable work.
 * - `durationMs`: a timed bar that fills over a known duration by a CSS
 *   animation. Change the `key` at the call site to restart it.
 * - `indeterminate`: a sweep, only when nothing can be counted.
 *
 * A determinate or timed bar shows its estimated completion under itself. A
 * bar with no room for that line passes `hideEstimate` and shows
 * `useCompletionEstimate`'s result elsewhere. Styles: progress.css.
 */
import { useState, type CSSProperties } from "react";
import { describeEstimate, useCompletionEstimate, type CompletionEstimate } from "./estimate";

interface ProgressBarProps {
  value?: number;
  durationMs?: number;
  indeterminate?: boolean;
  label: string;
  className?: string;
  hideEstimate?: boolean;
}

export function ProgressBar({ value, durationMs, indeterminate, label, className, hideEstimate }: ProgressBarProps) {
  const mode = indeterminate ? "indeterminate" : durationMs !== undefined ? "timed" : "determinate";
  const pct = value !== undefined ? Math.max(0, Math.min(100, Math.round(value * 100))) : undefined;
  const fillStyle: CSSProperties | undefined =
    mode === "timed" ? { animationDuration: `${durationMs}ms` } : mode === "determinate" ? { width: `${pct ?? 0}%` } : undefined;
  const measured = useCompletionEstimate(mode === "determinate" ? value : undefined);
  // A timed bar knows its finish from the start (remounted per run via `key`).
  const [timed] = useState<CompletionEstimate | null>(() =>
    durationMs !== undefined ? { finishAt: Date.now() + durationMs, remainingMs: durationMs } : null,
  );
  const estimate = mode === "timed" ? timed : mode === "determinate" ? measured : null;
  const estimateText = estimate ? describeEstimate(estimate) : undefined;

  return (
    <>
      <div
        className={`progress-bar progress-bar-${mode}${className ? ` ${className}` : ""}`}
        role="progressbar"
        aria-label={label}
        aria-valuemin={0}
        aria-valuemax={100}
        aria-valuenow={mode === "determinate" ? pct : undefined}
        aria-valuetext={mode === "determinate" && estimateText ? `${pct}%. ${estimateText}` : undefined}
      >
        <div className="progress-bar-fill" style={fillStyle} />
      </div>
      {estimateText && !hideEstimate && <span className="progress-eta">{estimateText}</span>}
    </>
  );
}
