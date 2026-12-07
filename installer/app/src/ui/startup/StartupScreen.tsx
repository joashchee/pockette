/**
 * The launch screen shown over an app until its startup steps have answered
 * (docs/ui-rules.md, "Fast start"). It continues the static splash in the
 * app's index.html (splash.html here: the same markup and classes, so the
 * window is never blank), adds the progress bar once React mounts, fades out
 * when `done` turns true, then unmounts. The name and mark are props.
 *
 * `errors` shows what failed while the splash is up. The splash goes away, so
 * report each with `reportError` too: that one stays until acknowledged.
 */
import { useEffect, useState, type ReactNode } from "react";
import { describeEstimate, useCompletionEstimate } from "../progress/estimate";
import { ProgressBar } from "../progress/ProgressBar";

/** Must match `.startup-screen.leaving`'s transition in the static splash. */
export const FADE_MS = 200;

export interface StartupScreenProps {
  name: string;
  /** The app's mark: an `<img className="startup-mark">`, or a glyph. */
  mark: ReactNode;
  /** The accent full stop after the name. */
  accent?: boolean;
  /** 0 to 1 share of startup steps finished. */
  progress: number;
  /** What's still loading, e.g. "Loading the library…". */
  label: string;
  /** Dresses the label (an animation, say). */
  renderLabel?: (label: string) => ReactNode;
  done: boolean;
  /** Steps that failed, in words. */
  errors?: string[];
  /** A small line under the label (a version, a commit). */
  footer?: string;
}

export function StartupScreen({ name, mark, accent = true, progress, label, renderLabel, done, errors = [], footer }: StartupScreenProps) {
  const [gone, setGone] = useState(false);
  // Shown in the label line: the bar's own estimate line has no room here.
  const estimate = useCompletionEstimate(done ? undefined : progress);

  useEffect(() => {
    if (!done) return;
    const t = setTimeout(() => setGone(true), FADE_MS);
    return () => clearTimeout(t);
  }, [done]);

  if (gone) return null;
  return (
    <div className={`startup-screen${done ? " leaving" : ""}`} aria-busy={!done}>
      {mark}
      <div className="startup-name">
        {name}
        {accent && <span className="startup-accent">.</span>}
      </div>
      <div className="startup-progress">
        <ProgressBar value={progress} label={`Starting ${name}`} hideEstimate />
      </div>
      <div className="startup-label">
        {renderLabel ? renderLabel(label) : label}
        {estimate && ` ${describeEstimate(estimate)}`}
      </div>
      {errors.length > 0 && (
        <div className="startup-label startup-error" role="alert">
          {errors.join(" · ")}
        </div>
      )}
      {footer && <div className="startup-label startup-version">{footer}</div>}
    </div>
  );
}
