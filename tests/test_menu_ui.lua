-- pockette-theme and the menu's model, without LOVE: luajit tests/test_menu_ui.lua (from the repository root). Not a unit.
local B = "image/br2-external/"
package.path = B .. "package/pockette-theme/theme/?.lua;" .. B .. "package/pockette-theme/pockette/?.lua;"
  .. B .. "board/r36s/overlay/usr/share/pockette/menu/?.lua;" .. package.path
local T = require("r3i6nos_ansiapps")
T.useMono(true)
local P = require("pockette_ui")
local model = require("model")
local bad = 0
local function check(name, ok) print((ok and "ok   " or "FAIL ") .. name); if not ok then bad = 1 end end

local scr, s = T.screen(), model.new({})
local info = { battery = 82, volume = 70, clock = "12:00" }
model.draw(scr, s, info)
check("top list: Games first", s.items[1].label == "Games" and model.key(s, "accept") == "Games")
check("Files runs NTTFiles", s.items[3].label == "Files" and s.items[3].run == "NTTFiles")
-- every window, every page, many battery and volume levels: colours never run out
for i, it in ipairs(s.items) do
  if it.items then
    s = model.new({ "myapp" }); s.sel[1] = i; model.key(s, "accept")
    for k = 1, #model.level(s) do s.sel[2] = k; info.battery = k * 7 % 100; info.toast = k % 2 == 0 and "a toast" or nil
      info.toastError = k % 4 == 0; model.draw(scr, s, info) end
  end
end
check("colours stay within 256 (" .. P.colours() .. ")", P.colours() < 256)
for name, c in pairs(P.NORD) do
  local q = T.RGB[P.rgb(c)]
  if not (q[1] == c[1] and q[2] == c[2] and q[3] == c[3]) then check("exact Nord " .. name, false) end
end
s = model.new({}); s.sel[1] = 8; model.key(s, "accept")
check("Power opens a window", #s.path == 1)
check("B closes it", model.key(s, "back") == nil and #s.path == 0)
s = model.new({ "myapp" }); s.sel[1] = 5; model.key(s, "accept")
check("an added app runs as app:NAME", model.key(s, "accept") == "app:myapp")

-- the shadow keeps the glyph and turns it grey
scr:clear()
P.text(scr, 12, 5, "X", P.rgb(P.NORD.red))
P.shadow(scr, 2, 2, 10, 6)
local i = 5 * T.COLS + 12 + 1
local fg, bg = T.RGB[scr.fg[i]], T.RGB[scr.bg[i]]
check("shadow: the same glyph", scr.ch[i] == string.byte("X"))
check("shadow: monochrome", bg[1] == bg[2] and bg[2] == bg[3] and scr.fg[i] == P.rgb(P.NORD.shade_fg))
-- every tool the menu names is one pockette-menu runs
local sh = io.open(B .. "board/r36s/overlay/usr/bin/pockette-menu"):read("*a")
local missing = {}
local function walk(list)
  for _, it in ipairs(list) do
    if it.items then walk(it.items) elseif not sh:find('"' .. it.run .. '") ', 1, true) and not sh:find('"' .. it.run .. '")', 1, true) then missing[#missing + 1] = it.run end
  end
end
walk(model.items({}))
check("every item is a tool of pockette-menu " .. table.concat(missing, ", "), #missing == 0)
s = model.new({})
model.draw(scr, s, { battery = 10, blink = true })
check("low battery: a red dot at the top left", scr.ch[1] ~= 32 and scr.fg[1] == P.rgb(P.NORD.red))
model.draw(scr, s, { battery = 10, blink = false })
check("and it blinks", scr.ch[1] == 32)
os.exit(bad)
