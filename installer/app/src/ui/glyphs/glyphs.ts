/**
 * ANSIapps Mono's named glyphs (docs/ansiapps-theme.md, "Glyphs"). Print a
 * glyph by name, never by code point: names never move. No dependencies.
 */
import { GLYPHS } from "./names";

export type GlyphName = keyof typeof GLYPHS;

export const isGlyph = (name: string): name is GlyphName => Object.hasOwn(GLYPHS, name);

/** Cells across. */
export const glyphWidth = (name: GlyphName): number => GLYPHS[name][1];

/** The rows of a glyph, each a string of its cells: one row, or two when the font has `<name>.row2`. */
export function glyphRows(name: GlyphName): string[] {
  return [name, `${name}.row2`].filter(isGlyph).map((row) => {
    const [first, cols] = GLYPHS[row];
    return Array.from({ length: cols }, (_, i) => String.fromCodePoint(first + i)).join("");
  });
}

/** A one-row glyph's text. For a two-row glyph use `glyphRows` or `<Glyph>`. */
export const glyph = (name: GlyphName): string => glyphRows(name)[0];
