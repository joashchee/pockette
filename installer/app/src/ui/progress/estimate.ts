/**
 * The completion estimate as a React hook. The rule itself is in
 * estimator.ts, which has no React in it. ProgressBar calls this for every
 * determinate bar, so a new bar gets an estimate without extra work.
 */
import { useEffect, useRef, useState } from "react";
import { Estimator, type CompletionEstimate } from "./estimator";

export { describeEstimate, type CompletionEstimate } from "./estimator";

/** `value` is 0–1, or undefined while the work can't be counted (no estimate then). */
export function useCompletionEstimate(value: number | undefined): CompletionEstimate | null {
  const [estimate, setEstimate] = useState<CompletionEstimate | null>(null);
  const estimator = useRef(new Estimator());
  const latest = useRef(value);
  latest.current = value;
  const check = () => setEstimate(estimator.current.update(latest.current, Date.now()));

  useEffect(check, [value]);

  // The 10-second re-estimate also has to happen when no new value arrives
  // (one big file holding a pass up): the estimate then grows, as it should.
  useEffect(() => {
    const timer = window.setInterval(check, 1_000);
    return () => window.clearInterval(timer);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  return estimate;
}
