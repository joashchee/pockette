/**
 * The ANSIapps theme's grid (docs/ansiapps-theme.md, "The grid"): every
 * character sits in a cell of the 8 by 16 grid. The stylesheet does the
 * placing; this file does the two things CSS can't. It serves both kinds of
 * window: a fixed stage that is scaled to fit, and a window that resizes and
 * a page that scrolls.
 */

export const CELL_WIDTH = 8;
export const CELL_HEIGHT = 16;

/**
 * Scrolling comes to rest on a whole row, so scrolled text is on the grid
 * too. One listener for every scrolling box, the page included; it does
 * nothing in the modern theme. Returns the function that removes it.
 */
export function installRowSnap(): () => void {
  const timers = new Map<Element, number>();
  const onScroll = (e: Event) => {
    if (document.documentElement.dataset.theme !== "ansiapps") return;
    const el = e.target === document ? document.scrollingElement : e.target;
    if (!(el instanceof HTMLElement)) return;
    window.clearTimeout(timers.get(el));
    // Once the scrolling has stopped, not during it: that would fight the trackpad.
    timers.set(
      el,
      window.setTimeout(() => {
        timers.delete(el);
        const snapped = Math.round(el.scrollTop / CELL_HEIGHT) * CELL_HEIGHT;
        if (snapped !== el.scrollTop) el.scrollTop = snapped;
      }, 120),
    );
  };
  document.addEventListener("scroll", onScroll, true);
  return () => {
    document.removeEventListener("scroll", onScroll, true);
    timers.forEach((t) => window.clearTimeout(t));
  };
}

/** Whether a position or size is off its cell. */
export function offCell(value: number, cell: number): boolean {
  const r = ((value % cell) + cell) % cell;
  return Math.min(r, cell - r) > 0.05;
}

export interface GridReport {
  checked: number;
  /** What's off the grid, in words: the text and the cell its first character is in. */
  off: string[];
}

export interface GridOptions {
  /** A fixed stage: cells are counted from its top left, at its own scale. Left out, from the window's. */
  stage?: HTMLElement;
  /** The elements besides text whose box must be whole cells. */
  controls?: string;
}

const MARK = "grid-off";
const CONTROLS = "input, textarea, select, button, .progress-bar";

/**
 * Dev-only (a "Check the Grid" menu item): measures every piece of text and
 * control showing and lists the ones that aren't on a cell boundary,
 * outlining them (`.grid-off`). Run it on each screen and dialog after
 * changing the theme's CSS or the markup.
 */
export function checkGrid({ stage, controls = CONTROLS }: GridOptions = {}): GridReport {
  const root = stage ?? document.body;
  document.querySelectorAll(`.${MARK}`).forEach((el) => el.classList.remove(MARK));
  const frame = stage?.getBoundingClientRect();
  const scale = stage && frame ? frame.width / (stage.offsetWidth || frame.width) : 1;
  const place = (rect: DOMRect) => ({
    x: (rect.left - (frame?.left ?? 0)) / scale,
    y: (rect.top - (frame?.top ?? 0)) / scale,
    width: rect.width / scale,
    height: rect.height / scale,
  });
  const showing = (el: Element | null) => {
    for (let e = el; e && e !== document.documentElement; e = e.parentElement) {
      const style = getComputedStyle(e);
      if (style.display === "none" || style.visibility === "hidden" || (e as HTMLElement).inert) return false;
      // Kept for screen readers only.
      if (e.classList.contains("sr-only") || style.clipPath === "inset(50%)") return false;
      if (e.classList.contains("dialog-overlay") && !e.classList.contains("open")) {
        if (style.opacity === "0") return false;
      }
    }
    return true;
  };
  // Clipped away past the window's edge (a frame's long runs): not shown.
  const outside = (rect: DOMRect) => rect.width === 0 || rect.left >= window.innerWidth || rect.top >= window.innerHeight || rect.bottom <= 0;
  const report: GridReport = { checked: 0, off: [] };
  const flag = (el: Element, what: string, x: number, y: number) => {
    el.classList.add(MARK);
    report.off.push(`"${what}" at ${(x / CELL_WIDTH + 1).toFixed(2)}, ${(y / CELL_HEIGHT + 1).toFixed(2)}`);
  };

  const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
  for (let node = walker.nextNode(); node; node = walker.nextNode()) {
    const text = node as Text;
    const first = text.data.search(/\S/);
    if (first < 0 || !text.parentElement || !showing(text.parentElement)) continue;
    const range = document.createRange();
    range.setStart(text, first);
    range.setEnd(text, text.data.length);
    for (const rect of range.getClientRects()) {
      if (outside(rect)) continue;
      report.checked++;
      const { x, y, width } = place(rect);
      // A width that isn't whole cells means a character came from another font.
      if (offCell(x, CELL_WIDTH) || offCell(y, CELL_HEIGHT) || offCell(width, CELL_WIDTH)) {
        flag(text.parentElement, text.data.trim().slice(0, 24), x, y);
        break;
      }
    }
  }
  for (const el of root.querySelectorAll(controls)) {
    if (!showing(el)) continue;
    const rect = el.getBoundingClientRect();
    if (outside(rect)) continue;
    report.checked++;
    const { x, y, width, height } = place(rect);
    if (offCell(x, CELL_WIDTH) || offCell(y, CELL_HEIGHT) || offCell(width, CELL_WIDTH) || offCell(height, CELL_HEIGHT)) {
      flag(el, el.getAttribute("aria-label") ?? el.getAttribute("placeholder") ?? el.tagName.toLowerCase(), x, y);
    }
  }
  return report;
}
