/**
 * The activity area: one label and ProgressBar per running activity
 * (activity.ts). A row appears only once its activity has run for
 * SHOW_AFTER_MS, so instant actions don't flash a bar. `renderLabel` lets an
 * app dress the label (the bar's accessible name stays the plain text).
 */
import { useEffect, useState, type ReactNode } from "react";
import type { Activity } from "./activity";
import { ProgressBar } from "./ProgressBar";

const SHOW_AFTER_MS = 150;

type RenderLabel = (label: string) => ReactNode;

function ActivityRow({ activity, renderLabel }: { activity: Activity; renderLabel?: RenderLabel }) {
  const [shown, setShown] = useState(false);
  useEffect(() => {
    const timer = window.setTimeout(() => setShown(true), SHOW_AFTER_MS);
    return () => window.clearTimeout(timer);
  }, []);
  if (!shown) return null;
  return (
    <div className="activity-row" data-testid="activity-row">
      <span className="activity-label">{renderLabel ? renderLabel(activity.label) : activity.label}</span>
      {activity.durationMs !== undefined && activity.value === undefined ? (
        <ProgressBar durationMs={activity.durationMs} label={activity.label} />
      ) : (
        <ProgressBar indeterminate={activity.value === undefined} value={activity.value} label={activity.label} />
      )}
    </div>
  );
}

export function ActivityStatus({ activities, renderLabel }: { activities: Activity[]; renderLabel?: RenderLabel }) {
  return (
    <div className="activity" aria-live="polite">
      {activities.map((a) => (
        <ActivityRow key={a.id} activity={a} renderLabel={renderLabel} />
      ))}
    </div>
  );
}
