/**
 * One named glyph in ANSIapps Mono, in either theme. Most glyphs are private
 * use characters that assistive tech can't read, so a glyph is hidden from it
 * unless it carries a `label`.
 */
import { glyphRows, type GlyphName } from "./glyphs";

export function Glyph({ name, label, className }: { name: GlyphName; label?: string; className?: string }) {
  return (
    <span
      className={className ? `glyph ${className}` : "glyph"}
      title={label}
      {...(label ? { role: "img", "aria-label": label } : { "aria-hidden": true })}
    >
      {glyphRows(name).join("\n")}
    </span>
  );
}
