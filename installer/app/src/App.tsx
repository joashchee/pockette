import { useCallback, useEffect, useRef, useState } from "react";
import { StartupScreen } from "./ui/startup/StartupScreen";
import { ErrorToasts } from "./ui/errors/ErrorToasts";
import { reportError } from "./ui/errors/errors";
import { useActivities } from "./ui/progress/activity";
import { ActivityStatus } from "./ui/progress/ActivityStatus";
import { PALETTES } from "./ui/theme/palettes";
import { theme } from "./theme";
import { appInfo, libmaliCached, libmaliCancel, libmaliDownload, libmaliLicence, type AppInfo } from "./backend";

/** Launch-time calls; the splash shows their share done and the one still running. */
const STARTUP_STEPS = ["Reading the version…", "Checking for downloaded files…"] as const;

type Graphics = "unknown" | "absent" | "ready";

export default function App() {
  const [stepsDone, setStepsDone] = useState(0);
  const [startupErrors, setStartupErrors] = useState<string[]>([]);
  const [info, setInfo] = useState<AppInfo | null>(null);
  const [graphics, setGraphics] = useState<Graphics>("unknown");
  const [licence, setLicence] = useState<string | null>(null);
  const [flash, setFlash] = useState<string | null>(null);
  const [menu, setMenu] = useState(false);
  const [about, setAbout] = useState(false);
  const [ansiapps, setAnsiapps] = useState(theme.loadTheme() === "ansiapps");
  const [palette, setPalette] = useState(theme.loadPalette());
  const { activities, runActivity, isBusy } = useActivities();
  const flashTimer = useRef<number | undefined>(undefined);

  useEffect(() => {
    const fail = (e: unknown) => {
      setStartupErrors((list) => [...list, String(e)]);
      reportError(e);
    };
    (async () => {
      await appInfo().then(setInfo, fail);
      setStepsDone(1);
      await libmaliCached().then((ok) => setGraphics(ok ? "ready" : "absent"), fail);
      setStepsDone(2);
    })();
  }, []);

  const say = useCallback((text: string) => {
    setFlash(text);
    window.clearTimeout(flashTimer.current);
    flashTimer.current = window.setTimeout(() => setFlash(null), 5000);
  }, []);

  const readLicence = () =>
    runActivity("Getting Arm's licence…", async () => {
      try {
        setLicence(await libmaliLicence());
      } catch (e) {
        reportError(e);
      }
    }, "graphics");

  const accept = () => {
    setLicence(null);
    runActivity("Downloading Arm's Mali driver…", async (update) => {
      try {
        await libmaliDownload((value) => update({ value }));
        setGraphics("ready");
        say("Arm's Mali driver is downloaded and checked. It will be written to the card with Pockette.");
      } catch (e) {
        reportError(e);
      }
    }, "graphics");
  };

  const toggleTheme = (on: boolean) => {
    setAnsiapps(on);
    theme.applyTheme(on ? "ansiapps" : "modern");
  };
  const pickPalette = (id: string) => {
    setPalette(id);
    theme.applyPalette(id);
  };

  const busy = isBusy("graphics");
  const done = stepsDone >= STARTUP_STEPS.length;

  return (
    <>
      <StartupScreen
        name="Pockette Installer"
        mark={<img className="startup-mark" src="/favicon.svg" alt="" />}
        progress={stepsDone / STARTUP_STEPS.length}
        label={done ? "" : STARTUP_STEPS[stepsDone]}
        done={done}
        errors={startupErrors}
        footer={info ? `${info.version} (${info.commit})` : undefined}
      />
      <ErrorToasts />
      <header className="bar">
        <span className="bar-title">Pockette Installer</span>
        <button className="gear" aria-haspopup="menu" aria-expanded={menu} onClick={() => setMenu((m) => !m)} title="Settings">
          ⚙
        </button>
        {menu && (
          <div className="menu" role="menu">
            <label className="menu-item">
              <input type="checkbox" data-testid="ansiapps-theme-toggle" checked={ansiapps} onChange={(e) => toggleTheme(e.target.checked)} />
              ANSIapps theme (old-school DOS look)
            </label>
            {ansiapps && (
              <label className="menu-item">
                Colour theme
                <select value={palette} onChange={(e) => pickPalette(e.target.value)}>
                  {PALETTES.map((p) => (
                    <option key={p.id} value={p.id}>
                      {p.name}
                    </option>
                  ))}
                </select>
              </label>
            )}
            <button className="menu-item" role="menuitem" onClick={() => { setAbout(true); setMenu(false); }}>
              About Pockette Installer
            </button>
          </div>
        )}
      </header>

      <main className="steps">
        <p className="lead">Puts Pockette on a microSD card for a genuine R36S (RK3326). Only the card you choose is erased, after you confirm.</p>
        <ol>
          <li className="step later">
            <h2>Choose the card</h2>
            <p>Coming in a later build.</p>
          </li>
          <li className="step later">
            <h2>Pockette</h2>
            <p>Coming in a later build.</p>
          </li>
          <li className="step">
            <h2>Faster graphics (optional)</h2>
            <p>
              Pockette draws with the open Panfrost driver. Arm's own Mali driver can be faster in some games; it is Arm's software under
              Arm's licence, so Pockette does not include it. You can download it here and it is written to your card with Pockette.
            </p>
            {graphics === "ready" ? (
              <p className="good">Downloaded and checked.</p>
            ) : (
              <button onClick={readLicence} disabled={busy || graphics === "unknown"}>
                Read Arm's licence…
              </button>
            )}
            {busy && (
              <button className="secondary" onClick={() => libmaliCancel().catch(reportError)}>
                Stop
              </button>
            )}
          </li>
          <li className="step later">
            <h2>Write</h2>
            <p>Coming in a later build.</p>
          </li>
        </ol>
        <ActivityStatus activities={activities} />
        {flash && (
          <div className="flash" role="status">
            {flash}
          </div>
        )}
      </main>

      {licence !== null && (
        <div className="dialog-backdrop">
          <div className="dialog" role="dialog" aria-modal="true" aria-labelledby="licence-title">
            <h2 id="licence-title">Arm's licence for the Mali driver</h2>
            <pre className="licence">{licence}</pre>
            <p>Downloading the driver means you accept this licence. About 60 MB.</p>
            <div className="dialog-buttons">
              <button className="secondary" onClick={() => setLicence(null)}>
                Decline
              </button>
              <button onClick={accept}>Accept and download</button>
            </div>
          </div>
        </div>
      )}

      {about && (
        <div className="dialog-backdrop">
          <div className="dialog" role="dialog" aria-modal="true" aria-labelledby="about-title">
            <h2 id="about-title">Pockette Installer</h2>
            <p>{info ? `Version ${info.version} (${info.commit})` : ""}</p>
            <p>Free, MIT licence. By ANSI Apps.</p>
            <h3>Credits</h3>
            <ul>
              <li>ANSIapps Mono, by ANSI Apps, SIL Open Font License 1.1.</li>
              <li>Arm's Mali driver, when you download it, is Arm's, under Arm's licence.</li>
            </ul>
            <div className="dialog-buttons">
              <button onClick={() => setAbout(false)}>Close</button>
            </div>
          </div>
        </div>
      )}
    </>
  );
}
