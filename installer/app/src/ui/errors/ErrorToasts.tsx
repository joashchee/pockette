/**
 * Errors floating at the top of the window (errors.ts): over panels, menus
 * and dialogs, never scrolled away, never timed out. Any key, click or touch
 * acknowledges those on screen long enough to be seen, and still does its own
 * job; each also has an OK button. Pressing on an error's own text doesn't
 * dismiss it, so it can be selected and copied. Mount it once, at the root.
 */
import { useEffect } from "react";
import { acknowledge, acknowledgeSeen, keyAcknowledges, reportUnhandledRejections } from "./errors";
import { useErrors } from "./useErrors";

export function ErrorToasts() {
  const errors = useErrors();
  const any = errors.length > 0;

  useEffect(() => reportUnhandledRejections(window), []);

  useEffect(() => {
    if (!any) return;
    const onKey = (e: KeyboardEvent) => {
      if (keyAcknowledges(e)) acknowledgeSeen();
    };
    const onPointer = (e: PointerEvent) => {
      const target = e.target as Element | null;
      if (!target?.closest?.(".error-toast p, .error-toast button")) acknowledgeSeen();
    };
    window.addEventListener("keydown", onKey, true);
    window.addEventListener("pointerdown", onPointer, true);
    return () => {
      window.removeEventListener("keydown", onKey, true);
      window.removeEventListener("pointerdown", onPointer, true);
    };
  }, [any]);

  if (!any) return null;
  return (
    <div className="error-toasts" role="alert" data-testid="error-toasts">
      {errors.map((e) => (
        <div key={e.id} className="error-toast" data-testid="error-toast">
          <p>
            {e.text}
            {e.count > 1 && ` (happened ${e.count} times)`}
          </p>
          <div className="error-toast-foot">
            <span>Press any key or tap to dismiss.</span>
            <button type="button" className="small" onClick={() => acknowledge(e.id)}>
              OK
            </button>
          </div>
        </div>
      ))}
    </div>
  );
}
