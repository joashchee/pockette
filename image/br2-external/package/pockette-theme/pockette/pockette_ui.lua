-- pockette-theme: Pockette's own layer over r3i6nos's LOVE theme (which is synced, never edited). docs/UI.md. MIT.
--
-- Two rules (the maintainer, 2026-12-13):
--   1. ALWAYS USE GRADIENTS: a bar, a window, a selected row or a background is never one flat colour (M.gradient, M.hgradient).
--   2. THE DROP SHADOW IS MONOCHROME: every pop-over window or dialog casts one, and what is under it stays readable: the same glyphs,
--      drawn in dark grey on a darkened grey of what was there (M.shadow), never a black block.
-- Nord is the default. Colours are palette entries in the theme's table: 0-15 stay the VGA colours, 16-255 are ours.
-- Pure Lua (no LOVE calls), so it is tested with luajit.

local T = require("r3i6nos_ansiapps")

local M = {}

M.NORD = {
  night0 = { 0x2E, 0x34, 0x40 }, night1 = { 0x3B, 0x42, 0x52 }, night2 = { 0x43, 0x4C, 0x5E }, night3 = { 0x4C, 0x56, 0x6A },
  snow0 = { 0xD8, 0xDE, 0xE9 }, snow1 = { 0xE5, 0xE9, 0xF0 }, snow2 = { 0xEC, 0xEF, 0xF4 },
  teal = { 0x8F, 0xBC, 0xBB }, ice = { 0x88, 0xC0, 0xD0 }, blue = { 0x81, 0xA1, 0xC1 }, deep = { 0x5E, 0x81, 0xAC },
  red = { 0xBF, 0x61, 0x6A }, yellow = { 0xEB, 0xCB, 0x8B }, green = { 0xA3, 0xBE, 0x8C },
  dusk = { 0x24, 0x29, 0x33 },        -- below night0, for the background's foot
  shade_fg = { 0x7A, 0x80, 0x8C },    -- text under a shadow
}

local index, count = {}, 16
--- The palette index of an r, g, b. Up to 240 colours beside the 16; past that, the nearest one already there.
function M.rgb(c)
  local r, g, b = math.floor(c[1] + 0.5), math.floor(c[2] + 0.5), math.floor(c[3] + 0.5)
  local key = r * 65536 + g * 256 + b
  if index[key] then return index[key] end
  if count < 256 then
    T.RGB[count] = { r, g, b }
    index[key] = count
    count = count + 1
    return count - 1
  end
  local best, bd = 0, math.huge
  for i = 0, 255 do
    local p = T.RGB[i]
    local d = (p[1] - r) ^ 2 + (p[2] - g) ^ 2 + (p[3] - b) ^ 2
    if d < bd then best, bd = i, d end
  end
  return best
end

function M.colours() return count end

local function mix(a, b, t) return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t } end
M.mix = mix
-- a gradient's steps are rounded to multiples of 4 (not seen on the panel), so a screen's colours stay well within the 256
local STEP = 4
local function step(c) return { math.floor(c[1] / STEP + 0.5) * STEP, math.floor(c[2] / STEP + 0.5) * STEP, math.floor(c[3] / STEP + 0.5) * STEP } end
local function blend(a, b, t) return M.rgb(step(mix(a, b, t))) end
-- the theme's own colours are taken first, so they are always exact
local names = {}
for n in pairs(M.NORD) do names[#names + 1] = n end
table.sort(names)
for _, n in ipairs(names) do M.rgb(M.NORD[n]) end

local HALF = 223 -- the upper half block: foreground above, background below, so a cell holds two steps of a vertical gradient

--- A vertical gradient over a rectangle, two steps a cell, top colour to bottom colour. Text written on it later takes the cell's background.
function M.gradient(scr, col, row, w, h, top, bottom)
  for r = 0, h - 1 do
    local a = blend(top, bottom, (2 * r) / math.max(1, 2 * h - 1))
    local b = blend(top, bottom, (2 * r + 1) / math.max(1, 2 * h - 1))
    for c = col, col + w - 1 do scr:put(c, row + r, a == b and 32 or HALF, a, b) end
  end
end

--- A horizontal gradient over one row (a title bar, a selected row), with text on it: fg for every character.
function M.hgradient(scr, col, row, w, left, right, text, fg)
  local g = T.decode(text or "")
  for i = 0, w - 1 do
    scr:put(col + i, row, g[i + 1] or 32, fg, blend(left, right, i / math.max(1, w - 1)))
  end
end

--- Text that keeps the backgrounds already there (so it sits on a gradient). A half-block cell under it takes the two halves' mean.
function M.text(scr, col, row, s, fg)
  for _, ch in ipairs(T.decode(s)) do
    if col >= T.COLS then break end
    if col >= 0 and row >= 0 and row < T.ROWS then
      local i = row * T.COLS + col + 1
      local bg = scr.bg[i]
      if scr.ch[i] == HALF then bg = blend(T.RGB[scr.fg[i]], T.RGB[scr.bg[i]], 0.5) end
      scr:put(col, row, ch, fg, bg)
    end
    col = col + 1
  end
  return col
end

local function grey(c, k) local y = (0.2126 * c[1] + 0.7152 * c[2] + 0.0722 * c[3]) * k; return step({ y, y, y }) end
local BLOCKS = { [219] = true, [220] = true, [223] = true, [221] = true, [222] = true }

local DIM = 0.7 -- how much of the light is left under a shadow

--- One cell in shadow: the same glyph, monochrome.
local function shade(scr, col, row)
  if col < 0 or col >= T.COLS or row < 0 or row >= T.ROWS then return end
  local i = row * T.COLS + col + 1
  local under = T.RGB[scr.bg[i]]
  scr.bg[i] = M.rgb(grey(under, DIM))
  if BLOCKS[scr.ch[i]] then scr.fg[i] = M.rgb(grey(T.RGB[scr.fg[i]], DIM))  -- part of a gradient or a fill: just darker
  else scr.fg[i] = M.rgb(M.NORD.shade_fg) end                                   -- text and icons: dark grey, still readable
end

--- The drop shadow of a window at col, row, w by h: two cells to the right, one row down. Call it before the window is drawn.
function M.shadow(scr, col, row, w, h)
  for r = row + 1, row + h do
    shade(scr, col + w, r); shade(scr, col + w + 1, r)
  end
  for c = col + 2, col + w - 1 do shade(scr, c, row + h) end
end

--- A pop-over window: its shadow, a gradient body, a gradient title bar.
function M.window(scr, col, row, w, h, title)
  M.shadow(scr, col, row, w, h)
  M.gradient(scr, col, row, w, h, M.NORD.night2, M.NORD.night0)
  M.hgradient(scr, col, row, w, M.NORD.deep, M.NORD.night2, "  " .. (title or ""), M.rgb(M.NORD.snow2))
end

return M
