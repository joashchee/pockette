# Screens: text mode, and the menu

## The rule (the maintainer, 2026-12-13)

**Every R36S app and port draws a text-mode screen: 64x24 cells of ANSIapps Mono 10x20, the font's full glyph set, 256 colours, unless it is
granted graphics mode.** This includes Pockette's menu. The pad follows the shared mapping (L1 + R1 main menu, L2 + R2 context menu, L1 + R2
shows what the layout hides, Fn next panel; A accept, B back); errors stay until a key; every wait has a bar.

## Where Pockette stands

| Screen | Today | Meets the rule? |
|---|---|---|
| The menu | LOVE on pockette-theme | yes |
| Its tools (games list, sound check, reports, pagers) | shell scripts on the Linux console: its own 8x16 font, 16 colours | **no** |
| NTTFiles, PlayFont | their own theme screens | yes (their projects' say) |
| LAUNCHER, the DOS prompt | mididos's picture; LAUNCHER calls its cell screen once built with ansiapps' current DOS kit | partly |
| Games and runtimes | the game's own graphics | graphics: a third-party game is not an app of ours |
| Pong (the pad test) | pixels | graphics, a test (to be granted) |

A Linux console cannot meet it: it holds 512 glyphs at most and 16 colours. The games list is the next screen to move into the menu.

## pockette-theme (the maintainer, 2026-12-13)

Pockette's layer over r3i6nos's LOVE theme (which is synced, never edited here): `image/br2-external/package/pockette-theme/pockette/pockette_ui.lua`.
Every Pockette screen follows its rules:

1. **Always use gradients.** A background, bar, window or selected row is never one flat colour.
2. **The drop shadow is monochrome.** Every pop-over window or dialog casts one (two cells right, one row down). What is under it keeps its
   glyphs, drawn in dark grey on a darkened grey: visible, with the light cut off. Never a black or solid block.
3. **Nord is the default.**
4. **Use every glyph of ANSIapps Mono** (icons, buttons, battery, volume, bars), above all where it saves space, unless a screen is restricted to
   CP437.

## The menu

`usr/share/pockette/menu/` (LOVE 11.5): `model.lua` (items and drawing), `main.lua` (LOVE, pad, status). It only chooses: `pockette-session`
runs the chosen tool of `pockette-menu` on the console and starts the menu again. **The text menu is the fallback** (no LOVE, the file
`pockette/console-menu` on BOOT, no first screen in 20 s, or two ends with no choice; `menu.log` in the unit's folder says why).

Top list (the maintainer's to tune until the first release): Games, DOS, Files, PlayFont, Apps; Settings, Tools, Power. Tools holds the checks
and reports; **before the first release, everything for development and debugging moves to a Developer menu, hidden**.

`tests/test_menu_ui.lua`; seen in LOVE 11.4 on a computer (screenshots), **not run on a unit**. The console tools it opens (the games list
included) still use the console's font.
