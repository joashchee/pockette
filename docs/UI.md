# Screens: text mode, and the menu

## The rule (the maintainer, 2026-12-13)

**Every R36S app and port draws a text-mode screen: 64x24 cells of ANSIapps Mono 10x20, the font's full glyph set, 256 colours, unless it is
granted graphics mode.** This includes Pockette's menu. The pad follows the shared mapping (L1 + R1 main menu, L2 + R2 context menu, L1 + R2
shows what the layout hides, Fn next panel; A accept, B back); errors stay until a key; every wait has a bar.

## Where Pockette stands (audit of 2026-12-13, read from the code; not seen on a unit)

| Screen | Today | Meets the rule? |
|---|---|---|
| The menu, its games list, report windows and yes/no windows | LOVE on pockette-theme | yes |
| The console's tools: sound check and labs, the checks, the date, format, eject and grow dialogs, the data-moving questions, the panel carousel | shell scripts on the Linux console with ANSIapps Mono 10x20 (`gen-console-font.py`, loaded by `S01base`): 64x24 cells | cells and font yes; **16 colours, and only code page 437's glyphs** |
| The boot's messages | the same console; the first start's phases and long boot waits on big screens (`stage.sh`, `FIRST-RUN.md`, 2026-12-14) | as above; Nord colours on the console |
| NTT-Files, PlayFont | their own theme screens | yes (their projects' say) |
| LAUNCHER, the DOS prompt | mididos's picture; LAUNCHER calls its cell screen once built with ansiapps' current DOS kit | partly |

**Graphics mode, to be granted by the maintainer** (proposed list): games and runtimes (a third-party game is not an app of ours, so it needs no
grant), the benchmark games (tests), Pong (the pad test, pixels), Graphics compare (kmscube), DOS programs under mididos (their own machine).

A Linux console cannot meet the rule fully: with 10-wide glyphs it holds 256 or 512 of them and 16 colours. A screen moves into the menu to meet it.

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

Top list (the maintainer's to tune until the first release): Games, DOS, Files, File transfer, PlayFont and Hydrolik where they are, Apps; Settings, Tools, Power. Tools holds the checks
and reports a user needs.

- **Games** opens a window of runtimes, then that runtime's games (`D`: on the data card); A starts one, Y says what it is.
- **Reports** (the device report, sound, battery, the cards, the kernel log, gauge readings) open in a scrolling window of the menu: the tool
  writes its text (`PK_VIEW`), the menu shows it when it comes back.
- **Power off** and **Clear battery history** ask in a window (`PK_CONFIRMED`); **Format** asks in two; **Eject** shows its result in a window.
  **Date and time** is set in a window. Grow, the checks and the questions about moving data still ask on the console.
- **Developer** (hidden): the development and debugging tools, and only with the file `pockette/developer` on BOOT. The text menu hides the
  same items in their places. The split is proposed, the maintainer's to change.
- The pad test is listed only in an image that has it.
- A toast carries a status icon.

`tests/test_menu_ui.lua`; the first version was seen in LOVE 11.4 on a computer (screenshots); the games list, views and yes/no windows have only
the model's tests. **None has run on a unit.** The console tools it opens still use the console's font.
