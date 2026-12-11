import { useCallback, useEffect, useRef, useState } from "react";
import { StartupScreen } from "./ui/startup/StartupScreen";
import { ErrorToasts } from "./ui/errors/ErrorToasts";
import { reportError } from "./ui/errors/errors";
import { useActivities } from "./ui/progress/activity";
import { ActivityStatus } from "./ui/progress/ActivityStatus";
import { PALETTES } from "./ui/theme/palettes";
import { theme } from "./theme";
import { open as openFile, save as saveFile } from "@tauri-apps/plugin-dialog";
import {
  appInfo,
  backupCard,
  cardKind,
  finishCard,
  inspectImage,
  libmaliCached,
  libmaliCancel,
  libmaliDownload,
  libmaliLicence,
  listCards,
  onQuitRequested,
  panels as listPanels,
  quitNow,
  releaseDownload,
  releaseNewest,
  downloadCancel,
  sizeText,
  writeCancel,
  writeCard,
  type AppInfo,
  type Card,
  type CardKind,
  type ImageInfo,
  type WritePhase,
  type WrittenInfo,
  type NewestRelease,
} from "./backend";

/** Launch-time calls; the splash shows their share done and the one still running. */
const STARTUP_STEPS = ["Reading the version…", "Checking for downloaded files…", "Reading the panel list…"] as const;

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
  /** What the chosen card holds, once looked at. */
  const [holds, setHolds] = useState<{ id: string; kind: CardKind } | null>(null);
  /** Where the chosen card was backed up this run. */
  const [backedUp, setBackedUp] = useState<{ id: string; path: string } | null>(null);
  const [confirming, setConfirming] = useState(false);
  const [panelList, setPanelList] = useState<[string, string][]>([]);
  const [panel, setPanel] = useState("panel4");
  const [boardName, setBoardName] = useState("");
  const [withLibmali, setWithLibmali] = useState(false);
  /** A card written and checked whose BOOT files are not written yet (finishing failed): Finish tries again. */
  const [unfinished, setUnfinished] = useState<{ card: Card; image: ImageInfo; written: WrittenInfo } | null>(null);
  const [askQuit, setAskQuit] = useState(false);
  const [newest, setNewest] = useState<NewestRelease | null>(null);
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
      await listPanels().then(setPanelList, fail);
      setStepsDone(3);
    })();
    const stop = onQuitRequested(() => setAskQuit(true));
    return () => {
      stop.then((f) => f());
    };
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
        setWithLibmali(true);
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

  const lookForRelease = () =>
    runActivity("Looking for the newest Pockette…", async () => {
      try {
        setNewest(await releaseNewest());
      } catch (e) {
        reportError(e);
      }
    }, "release");

  const downloadRelease = () => {
    if (!newest?.image) return;
    runActivity(`Downloading ${newest.image}…`, async (update) => {
      try {
        setImage(await releaseDownload(newest, (value) => update({ value }), (label) => update({ label })));
        say(`${newest.version} is downloaded and checked.`);
      } catch (e) {
        reportError(e);
      }
    }, "release");
  };

  const card = cards?.find((c) => c.id === cardId) ?? null;
  const tooSmall = !!card && !!image && image.size_bytes > card.size_bytes;

  const boardNameOk = /^[\x20-\x7e]{0,64}$/.test(boardName);

  const kind = card && holds?.id === card.id ? holds.kind : null;
  const backup = card && backedUp?.id === card.id ? backedUp.path : null;

  // look at what a card holds when it is chosen, so the original firmware is never erased without saying so
  useEffect(() => {
    setHolds(null);
    if (!card) return;
    const chosen = card;
    runActivity("Looking at the card…", async () => {
      try {
        setHolds({ id: chosen.id, kind: await cardKind(chosen) });
      } catch (e) {
        reportError(e);
      }
    }, "look");
  }, [card?.id, card?.size_bytes]);

  const backUp = async () => {
    if (!card) return;
    const chosen = card;
    let dest: string | null;
    try {
      dest = await saveFile({ defaultPath: "r36s-card-backup.img", filters: [{ name: "Card image", extensions: ["img"] }] });
    } catch (e) {
      reportError(e);
      return;
    }
    if (!dest) return;
    const path = dest;
    await runActivity("Backing up the card (it is read twice)…", async (update) => {
      try {
        await backupCard(chosen, path, (value) => update({ value }));
        setBackedUp({ id: chosen.id, path });
        say("The card is backed up and checked.");
      } catch (e) {
        reportError(e);
      }
    }, "write");
  };

  /** The BOOT files (board file, Arm's driver when chosen, the setup log), then eject. */
  const finish = async (job: { card: Card; image: ImageInfo; written: WrittenInfo }, update: (u: { label?: string }) => void) => {
    update({ label: "Adding the board file and setup log…" });
    try {
      const { ejected } = await finishCard(job.card, { panel, board_name: boardName.trim() }, withLibmali && graphics === "ready", job.image, job.written);
      setUnfinished(null);
      setCards(null);
      setCardId(null);
      say(
        ejected
          ? `Pockette is on ${job.card.name} and checked. The card is ejected: put it in the R36S.`
          : `Pockette is on ${job.card.name} and checked, but macOS would not eject it. Eject it in the Finder before you take it out.`,
      );
    } catch (e) {
      setUnfinished(job);
      reportError(e);
    }
  };

  const startWrite = () => {
    setConfirming(false);
    if (!card || !image) return;
    runActivity(PHASE_LABEL.write, async (update) => {
      let written: WrittenInfo;
      try {
        written = await writeCard(card, image, (phase, value) => update({ label: PHASE_LABEL[phase], value }));
      } catch (e) {
        reportError(e);
        return;
      }
      await finish({ card, image, written }, update);
    }, "write");
  };

  const retryFinish = () => {
    if (unfinished) runActivity("Adding the board file and setup log…", (update) => finish(unfinished, update), "write");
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
            {kind === "stock" && !backup && (
              <p className="warn">
                This card holds a console's original firmware. It is the only way back to it, so keep the card and use another one, or back it up
                first.
              </p>
            )}
            {kind === "pockette" && <p className="muted">This card already holds Pockette. Writing it again erases your games and saves on it.</p>}
            {backup && <p className="good">Backed up and checked: {backup}</p>}
            <button className="secondary" onClick={lookForCards} disabled={isBusy("cards") || writing}>
              Look again
            </button>
            {card && (
              <button className="secondary" onClick={backUp} disabled={writing || isBusy("look")}>
                Back up this card…
              </button>
            )}
          </li>
          <li className="step">
            <h2>Pockette</h2>
            <p>
              Pockette is a pre-release: no release has been tested as a whole on an R36S yet. Download the newest one here, or choose an image file
              (.img) you already have.
            </p>
            {newest && (
              <p>
                Newest: <strong>{newest.version}</strong> <span className="warn">(pre-release, not yet tested on an R36S)</span>
                {!newest.image && <span className="warn"> · it has no card image this installer can write</span>}
              </p>
            )}
            {newest?.image ? (
              <button onClick={downloadRelease} disabled={isBusy("release") || writing}>
                Download {newest.image}
              </button>
            ) : (
              <button className="secondary" onClick={lookForRelease} disabled={isBusy("release") || writing}>
                Find the newest Pockette
              </button>
            )}
            {isBusy("release") && (
              <button className="secondary" onClick={() => downloadCancel().catch(reportError)}>
                Stop
              </button>
            )}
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
            <h2>Your R36S's screen</h2>
            <p>
              R36S consoles came with different screens. This Pockette knows one so far, Panel 4. The board name is printed under the back cover
              (for example R36S-V20 2023-12-23); it goes in a small file on the card so reports can say which console they came from.
            </p>
            <label className="field">
              Screen{" "}
              <select value={panel} onChange={(e) => setPanel(e.target.value)} disabled={writing}>
                {panelList.map(([id, label]) => (
                  <option key={id} value={id}>
                    {label}
                  </option>
                ))}
              </select>
            </label>
            <label className="field">
              Board name (optional){" "}
              <input type="text" value={boardName} maxLength={64} onChange={(e) => setBoardName(e.target.value)} disabled={writing} placeholder="R36S-V20 2023-12-23" />
            </label>
            {!boardNameOk && <p className="warn">Use plain letters, digits, spaces and punctuation (no accents).</p>}
          </li>
          <li className="step">
            <h2>Faster graphics (optional)</h2>
            <p>
              Pockette draws with the open Panfrost driver. Arm's own Mali driver can be faster in some games; it is Arm's software under
              Arm's licence, so Pockette does not include it. Download it here and it is written to the card with Pockette, with its licence.
            </p>
            {graphics === "ready" ? (
              <label className="field">
                <input type="checkbox" checked={withLibmali} onChange={(e) => setWithLibmali(e.target.checked)} disabled={writing} /> Put Arm's Mali
                driver on the card (downloaded and checked)
              </label>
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
                Erases {card.name} ({sizeText(card.size_bytes)}), writes Pockette, reads all of it back to check it, adds the board file
                {withLibmali && graphics === "ready" ? " and Arm's driver" : ""}, then ejects the card. Your computer asks for your password to write
                the card.
              </p>
            )}
            <button onClick={() => setConfirming(true)} disabled={!card || !image || tooSmall || writing || isBusy("look") || !boardNameOk || !panelList.length}>
              Erase and write…
            </button>
            {unfinished && !writing && (
              <>
                <p className="warn">
                  {unfinished.card.name} holds Pockette, checked, but not the board file yet. Put the card back in if you took it out, then Finish.
                </p>
                <button onClick={retryFinish}>Finish</button>
              </>
            )}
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
            {kind === "stock" && !backup && (
              <p className="warn">
                <strong>This is a console's original firmware, and it is not backed up.</strong> Once erased, this installer cannot bring it back.
              </p>
            )}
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

      {askQuit && (
        <div className="dialog-backdrop">
          <div className="dialog" role="alertdialog" aria-modal="true" aria-labelledby="quit-title" aria-describedby="quit-body">
            <h2 id="quit-title">A card is being written</h2>
            <p id="quit-body">
              If you quit now the write stops and the card is left with an empty partition table: nothing on your computer is harmed, but the
              card will not start an R36S until you write it again.
            </p>
            <div className="dialog-buttons">
              <button className="secondary" autoFocus onClick={() => setAskQuit(false)}>
                Keep writing
              </button>
              <button className="danger" onClick={() => quitNow().catch(reportError)}>
                Stop and quit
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
              <li>ANSIapps Mono, by ANSI Apps, MIT License.</li>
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
