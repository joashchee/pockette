/**
 * The ANSIapps theme's colour themes (docs/ansiapps-theme.md, "Colour"): each
 * is the 16 text-mode slots in 24-bit colour, in contrast.ts's DOS_PALETTE
 * order. A slot keeps its job whatever colour it holds. palettes.css is made
 * from this file. No dependencies.
 *
 * The colours are those of the R36S themes, ../r36s/r3i6nos_themes.h; a test
 * compares them, so a theme changes in both.
 * Solarized, Nord, Gruvbox and Dracula are the well-known palettes' look, with
 * colours adjusted for contrast.
 */

export type PaletteLook = "dark" | "light" | "mono";

export interface Palette {
  id: string;
  name: string;
  look: PaletteLook;
  /** 16 `#rrggbb` colours: black, blue, green, ... yellow, white. */
  colors: readonly string[];
}

export const PALETTES: readonly Palette[] = [
  {
    id: "vga-classic", name: "VGA Classic", look: "dark",
    colors: ["#000000", "#0000aa", "#00aa00", "#00aaaa", "#aa0000", "#aa00aa", "#aa5500", "#aaaaaa",
             "#555555", "#5555ff", "#55ff55", "#55ffff", "#ff5555", "#ff55ff", "#ffff55", "#ffffff"],
  },
  {
    id: "dark", name: "Dark", look: "dark",
    colors: ["#1e1e1e", "#264f78", "#4ec9b0", "#7fb8d6", "#a1260d", "#c586c0", "#ce9178", "#d4d4d4",
             "#808080", "#569cd6", "#7ec27a", "#9cdcfe", "#f48771", "#d7ba7d", "#e5c07b", "#ffffff"],
  },
  {
    id: "light", name: "Light", look: "light",
    colors: ["#fafafa", "#bfd9f2", "#1b7a3a", "#2b6b8f", "#f4b6b0", "#8e3a8e", "#8a5a00", "#2b2b2b",
             "#777777", "#0b5cad", "#136a2e", "#0b5c8a", "#b3261e", "#7a2e8c", "#7a5200", "#000000"],
  },
  {
    id: "high-contrast", name: "High Contrast", look: "dark",
    colors: ["#000000", "#0000c8", "#00c800", "#00ffff", "#c80000", "#ff00ff", "#ff8000", "#ffffff",
             "#a0a0a0", "#6ea8ff", "#00ff00", "#00ffff", "#ff6060", "#ff80ff", "#ffff00", "#ffffff"],
  },
  {
    id: "solarized-dark", name: "Solarized Dark", look: "dark",
    colors: ["#002b36", "#073642", "#859900", "#2aa198", "#a82420", "#d33682", "#b58900", "#93a1a1",
             "#586e75", "#268bd2", "#859900", "#2aa198", "#ff7b72", "#d33682", "#b58900", "#eee8d5"],
  },
  {
    id: "solarized-light", name: "Solarized Light", look: "light",
    colors: ["#fdf6e3", "#cfe3d8", "#859900", "#1f6f78", "#e8a39f", "#d33682", "#b58900", "#45595f",
             "#93a1a1", "#1e6fa8", "#5e6e00", "#0f6f68", "#b3201d", "#9e2a63", "#806000", "#002b36"],
  },
  {
    id: "nord", name: "Nord", look: "dark",
    colors: ["#2e3440", "#434c5e", "#a3be8c", "#88c0d0", "#9c3f49", "#b48ead", "#d08770", "#d8dee9",
             "#4c566a", "#81a1c1", "#a3be8c", "#8fbcbb", "#e08a92", "#b48ead", "#ebcb8b", "#eceff4"],
  },
  {
    id: "gruvbox-dark", name: "Gruvbox Dark", look: "dark",
    colors: ["#282828", "#504945", "#b8bb26", "#83a598", "#cc241d", "#d3869b", "#fe8019", "#ebdbb2",
             "#928374", "#83a598", "#b8bb26", "#8ec07c", "#ff6b58", "#d3869b", "#fabd2f", "#fbf1c7"],
  },
  {
    id: "dracula", name: "Dracula", look: "dark",
    colors: ["#282a36", "#44475a", "#50fa7b", "#8be9fd", "#b5303f", "#bd93f9", "#ffb86c", "#f8f8f2",
             "#6272a4", "#bd93f9", "#50fa7b", "#8be9fd", "#ff7979", "#ff79c6", "#f1fa8c", "#ffffff"],
  },
  {
    id: "mono-white", name: "Mono White", look: "mono",
    colors: ["#000000", "#303030", "#c8c8c8", "#d0d0d0", "#606060", "#c8c8c8", "#c8c8c8", "#c8c8c8",
             "#909090", "#c8c8c8", "#ffffff", "#c8c8c8", "#ffffff", "#c8c8c8", "#ffffff", "#ffffff"],
  },
  {
    id: "mono-green", name: "Mono Green", look: "mono",
    colors: ["#001400", "#003a00", "#2bd92b", "#33ff33", "#006000", "#2bd92b", "#2bd92b", "#2bd92b",
             "#1fa01f", "#2bd92b", "#7dff7d", "#2bd92b", "#7dff7d", "#2bd92b", "#7dff7d", "#7dff7d"],
  },
  {
    id: "mono-amber", name: "Mono Amber", look: "mono",
    colors: ["#140c00", "#3a2400", "#e69d00", "#ffb000", "#6a4200", "#e69d00", "#e69d00", "#e69d00",
             "#b07800", "#e69d00", "#ffd060", "#e69d00", "#ffd060", "#e69d00", "#ffd060", "#ffd060"],
  },
  {
    id: "mono-paper", name: "Mono Paper", look: "mono",
    colors: ["#ffffff", "#d8d8d8", "#202020", "#303030", "#9a9a9a", "#202020", "#202020", "#202020",
             "#5a5a5a", "#202020", "#000000", "#202020", "#000000", "#202020", "#000000", "#000000"],
  },
];

export const DEFAULT_PALETTE = "nord";

export const findPalette = (id: string | null | undefined): Palette | undefined => PALETTES.find((p) => p.id === id);
