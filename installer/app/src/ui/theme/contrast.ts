/**
 * The 16 text-mode colours and the WCAG contrast between them
 * (docs/ansiapps-color-contrast.md). No dependencies, so any app's test can
 * check its own colour pairs.
 */

export const DOS_PALETTE = {
  black: "#000000",
  blue: "#0000aa",
  green: "#00aa00",
  cyan: "#00aaaa",
  red: "#aa0000",
  magenta: "#aa00aa",
  brown: "#aa5500",
  lightgray: "#aaaaaa",
  darkgray: "#555555",
  lightblue: "#5555ff",
  lightgreen: "#55ff55",
  lightcyan: "#55ffff",
  lightred: "#ff5555",
  lightmagenta: "#ff55ff",
  yellow: "#ffff55",
  white: "#ffffff",
} as const;

export type DosColor = keyof typeof DOS_PALETTE;

/** 4.5:1 for text (AA), 3:1 for icons, borders and focus rings. */
export const TEXT_RATIO = 4.5;
export const GRAPHIC_RATIO = 3;

function luminance(hex: string): number {
  const [r, g, b] = [1, 3, 5].map((i) => {
    const c = parseInt(hex.slice(i, i + 2), 16) / 255;
    return c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

/** The contrast of two `#rrggbb` colours, either way round. */
export function contrastRatio(a: string, b: string): number {
  const [hi, lo] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return (hi + 0.05) / (lo + 0.05);
}

/** Every pair of the 16 colours that passes for text, best first, each once. */
export function textPairs(): [DosColor, DosColor, number][] {
  const names = Object.keys(DOS_PALETTE) as DosColor[];
  const pairs: [DosColor, DosColor, number][] = [];
  names.forEach((a, i) =>
    names.slice(i + 1).forEach((b) => {
      const ratio = contrastRatio(DOS_PALETTE[a], DOS_PALETTE[b]);
      if (ratio >= TEXT_RATIO) pairs.push([a, b, ratio]);
    }),
  );
  return pairs.sort((x, y) => y[2] - x[2]);
}
