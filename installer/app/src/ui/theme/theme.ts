/**
 * The two ansiapps themes, "modern" and "ansiapps", and the ANSIapps theme's
 * colour theme (docs/ansiapps-theme.md). The choices are the `data-theme` and
 * `data-palette` attributes on <html>, which ansiapps-base.css and
 * palettes.css key off. index.html's inline script (startup/splash.html)
 * applies the stored choices before first paint, so it must use the same keys
 * and values.
 */
import { DEFAULT_PALETTE, findPalette } from "./palettes";

export type Theme = "modern" | "ansiapps";

export interface ThemeStorage {
  getItem(key: string): string | null;
  setItem(key: string, value: string): void;
}

export interface ThemeOptions {
  /** The storage key, `<app>.theme`. */
  key: string;
  /** The theme when nothing is stored. */
  defaultTheme?: Theme;
  /** Where the choice is kept; `localStorage` when left out. A trial that must not save passes its own. */
  storage?: ThemeStorage;
}

export function createTheme({ key, defaultTheme = "modern", storage }: ThemeOptions) {
  const paletteKey = `${key.replace(/\.theme$/, "")}.palette`;
  return {
    loadPalette(): string {
      try {
        return findPalette((storage ?? localStorage).getItem(paletteKey))?.id ?? DEFAULT_PALETTE;
      } catch {
        return DEFAULT_PALETTE;
      }
    },
    /** Call at start with `loadPalette()`, and when the person picks one. An unknown id is the default. */
    applyPalette(id: string) {
      const palette = findPalette(id)?.id ?? DEFAULT_PALETTE;
      document.documentElement.dataset.palette = palette;
      try {
        (storage ?? localStorage).setItem(paletteKey, palette);
      } catch {
        // Storage unavailable: the choice just won't persist across launches.
      }
    },
    loadTheme(): Theme {
      try {
        const stored = (storage ?? localStorage).getItem(key);
        return stored === "modern" || stored === "ansiapps" ? stored : defaultTheme;
      } catch {
        return defaultTheme;
      }
    },
    applyTheme(theme: Theme) {
      if (theme === "ansiapps") document.documentElement.dataset.theme = "ansiapps";
      else delete document.documentElement.dataset.theme;
      try {
        (storage ?? localStorage).setItem(key, theme);
      } catch {
        // Storage unavailable: the choice just won't persist across launches.
      }
    },
  };
}
