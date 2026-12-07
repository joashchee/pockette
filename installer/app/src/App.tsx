import { useCallback, useEffect, useRef, useState } from "react";
import { StartupScreen } from "./ui/startup/StartupScreen";
import { ErrorToasts } from "./ui/errors/ErrorToasts";
import { reportError } from "./ui/errors/errors";
import { useActivities } from "./ui/progress/activity";
import { ActivityStatus } from "./ui/progress/ActivityStatus";
import { PALETTES } from "./ui/theme/palettes";
import { theme } from "./theme";
import { open as openFile } from "@tauri-apps/plugin-dialog";
import {
  appInfo,
  inspectImage,
  libmaliCached,
  libmaliCancel,
  libmaliDownload,
  libmaliLicence,
  listCards,
  sizeText,
  writeCancel,
  writeCard,
  type AppInfo,
  type Card,
  type ImageInfo,
  type WritePhase,
} from "./backend";

/** Launch-time calls; the splash shows their share done and the one still running. */
const STARTUP_STEPS = ["Reading the version…", "Checking for downloaded files…"] as const;

type Graphics = "unknown" | "absent" | "ready";

const PHASE_LABEL: Record<WritePhase, string> = {
  write: "Writing the card…",
  check: "Checking what was written…",
  finish: "Finishing…",
};

export default function App() {
  const [stepsDone, setStepsDone] = useState(0);
  const [startupErrors, setStartupErrors] = useState<string[]>([]);
  const [info, setInfo] = useState<AppInfo | null>(null);
  const [graphics, setGraphics] = useState<Graphics>("unknown");
  const [licence, setLicence] = useState<string | null>(null);
  const [flash, setFlash] = useState<string | null>(null);
  const [cards, setCards] = useState<Card[] | null>(null);
  const [cardId, setCardId] = useState<string | null>(null);
  const [image, setImage] = useState<ImageInfo | null>(null);
  const [confirming, setConfirming] = useState(false);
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
        say("Arm's Mali driver is downloaded and checked.");
      } catch (e) {
        reportError(e);
      }
    }, "graphics");
  };

  const lookForCards = () =>
    runActivity("Looking for cards…", async () => {
      try {
        const found = await listCards();
        setCards(found);
        setCardId((id) => (found.some((c) => c.id === id && !c.not_writable) ? id : null));
      } catch (e) {
        reportError(e);
      }
    }, "cards");

  // one look for cards once the splash is gone; the button looks again
  useEffect(() => {
    if (stepsDone >= STARTUP_STEPS.length) lookForCards();
  }, [stepsDone]);

  const chooseImage = async () => {
    let path: string | null;
    try {
      path = await openFile({ multiple: false, directory: false, filters: [{ name: "Card image", extensions: ["img"] }] });
    } catch (e) {
      reportError(e);
      return;
    }
    if (!path) return;
    setImage(null);
    await runActivity("Checking the image…", async () => {
      try {
        setImage(await inspectImage(path));
      } catch (e) {
        reportError(e);
      }
    }, "image");
  };

  const card = cards?.find((c) => c.id === cardId) ?? null;
  const tooSmall = !!card && !!image && image.size_bytes > card.size_bytes;

  const startWrite = () => {
    setConfirming(false);
    if (!card || !image) return;
    runActivity(PHASE_LABEL.write, async (update) => {
      try {
        const { ejected } = await writeCard(card, image, (phase, value) => update({ label: PHASE_LABEL[phase], value }));
        setCards(null);
        setCardId(null);
        say(
          ejected
            ? `Pockette is on ${card.name} and checked. The card is ejected: put it in the R36S.`
            : `Pockette is on ${card.name} and checked, but macOS would not eject it. Eject it in the Finder before you take it out.`,
        );
      } catch (e) {
        reportError(e);
      }
    }, "write");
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
  const writing = isBusy("write");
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
          <li className="step">
            <h2>Choose the card</h2>
            <p>Put the microSD card in the computer's reader, lock switch up. Only removable cards are shown, never the computer's own disks.</p>
            {cards !== null && cards.length === 0 && <p className="muted">No card found.</p>}
            {cards !== null && cards.length > 0 && (
              <ul className="choices" role="radiogroup" aria-label="Cards">
                {cards.map((c) => (
                  <li key={c.id}>
                    <label className={c.not_writable ? "choice off" : "choice"}>
                      <input
                        type="radio"
                        name="card"
                        checked={cardId === c.id}
                        disabled={!!c.not_writable || writing}
                        onChange={() => setCardId(c.id)}
                      />
                      <span>
                        {c.name}, {sizeText(c.size_bytes)} <span className="muted">({c.id})</span>
                        {c.not_writable && <span className="warn"> · {c.not_writable}</span>}
                      </span>
                    </label>
                  </li>
                ))}
              </ul>
            )}
            <button className="secondary" onClick={lookForCards} disabled={isBusy("cards") || writing}>
              Look again
            </button>
          </li>
          <li className="step">
            <h2>Pockette</h2>
            <p>Pockette is a pre-release: it has not yet started on an R36S. Choose the Pockette image file (.img).</p>
            {image && (
              <p>
                {image.name}, {sizeText(image.size_bytes)}
                <br />
                {image.release ? (
                  <span className="good">Signed Pockette release: {image.release}.</span>
                ) : (
                  <span className="warn">Not a signed release (no signed list beside it). Write it only if you trust where it came from.</span>
                )}
              </p>
            )}
            <button className="secondary" onClick={chooseImage} disabled={isBusy("image") || writing}>
              {image ? "Choose another image…" : "Choose the image…"}
            </button>
          </li>
          <li className="step">
            <h2>Faster graphics (optional)</h2>
            <p>
              Pockette draws with the open Panfrost driver. Arm's own Mali driver can be faster in some games; it is Arm's software under
              Arm's licence, so Pockette does not include it. You can download it here; writing it to the card with Pockette comes in a later build.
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
          <li className="step">
            <h2>Write</h2>
            {!card || !image ? (
              <p className="muted">Choose the card and the image first.</p>
            ) : tooSmall ? (
              <p className="warn">
                {card.name} holds {sizeText(card.size_bytes)}; this image needs {sizeText(image.size_bytes)}. Use a bigger card.
              </p>
            ) : (
              <p>
                Erases {card.name} ({sizeText(card.size_bytes)}), writes Pockette, reads all of it back to check it, then ejects the card. Your
                computer asks for your password to write the card.
              </p>
            )}
            <button onClick={() => setConfirming(true)} disabled={!card || !image || tooSmall || writing}>
              Erase and write…
            </button>
            {writing && (
              <button className="secondary" onClick={() => writeCancel().catch(reportError)}>
                Stop
              </button>
            )}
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

      {confirming && card && image && (
        <div className="dialog-backdrop">
          <div className="dialog" role="alertdialog" aria-modal="true" aria-labelledby="erase-title" aria-describedby="erase-body">
            <h2 id="erase-title">Erase {card.name}?</h2>
            <p id="erase-body">
              Everything on this card is erased: <strong>{card.name}, {sizeText(card.size_bytes)}</strong> ({card.id}). This cannot be undone. If
              anything on it matters, copy it off first.
            </p>
            <p>Then {image.name} is written to it{image.release ? ` (${image.release})` : ", a file that is not a signed release"}.</p>
            <div className="dialog-buttons">
              <button className="secondary" autoFocus onClick={() => setConfirming(false)}>
                Cancel
              </button>
              <button className="danger" onClick={startWrite}>
                Erase and write
              </button>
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
