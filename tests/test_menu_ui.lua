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

-- Every screen the tests draw also goes through the theme's own drawing (T.draw), on a stand-in for LOVE that refuses what LOVE refuses: a cell
-- with no picture stopped the menu on the unit (2026-12-24), and the screen's contents alone did not show it.
local function object() return setmetatable({}, { __index = function() return function() end end }) end
local quads = {}
local function batch()
  local b = object()
  rawset(b, "add", function(_, quad, x, y) assert(quads[quad] and x and y, "SpriteBatch:add: no Quad (a cell that is neither CP437 nor T.cell)") end)
  return b
end
love = { image = { newImageData = object }, graphics = setmetatable({
  newQuad = function() local q = {}; quads[q] = true; return q end, newSpriteBatch = batch, newImage = object, newCanvas = object,
  getDimensions = function() return 640, 480 end }, { __index = function() return function() end end }) }
T.init()
local drawn, contents = 0, model.draw
model.draw = function(scr, s, info)
  contents(scr, s, info)
  local ok, err = pcall(T.draw, scr)
  if ok then drawn = drawn + 1 elseif bad == 0 then check("the theme draws every cell: " .. tostring(err), false) end
end

local ALL = { pong = true, developer = true, playfont = true, hydrolik = true }
local scr, s = T.screen(), model.new({}, ALL)
local info = { battery = 82, volume = 70, clock = "12:00", connected = "jack usbaudio midi keys net storage usb" }
model.draw(scr, s, info)
check("top list: Games first", s.items[1].label == "Games" and model.key(s, "accept") == "Games")
check("Files runs NTT-Files", s.items[3].label == "Files" and s.items[3].run == "NTTFiles")
-- every window, every page, many battery and volume levels: colours never run out
for i, it in ipairs(s.items) do
  if it.items then
    s = model.new({ "myapp" }, ALL); s.sel[1] = i; model.key(s, "accept")
    for k = 1, #model.level(s) do s.sel[2] = k; info.battery = k * 7 % 100; info.toast = k % 2 == 0 and "a toast" or nil
      info.toastError = k % 4 == 0; model.draw(scr, s, info) end
  end
end
check("colours stay within 256 (" .. P.colours() .. ")", P.colours() < 256)
for name, c in pairs(P.NORD) do
  local q = T.RGB[P.rgb(c)]
  if not (q[1] == c[1] and q[2] == c[2] and q[3] == c[3]) then check("exact Nord " .. name, false) end
end
s = model.new({}); for i, it in ipairs(s.items) do if it.label == "Power" then s.sel[1] = i end end; model.key(s, "accept")
check("Power opens a window", #s.path == 1)
check("B closes it", model.key(s, "back") == nil and #s.path == 0)
s = model.new({ "myapp" }); for i, it in ipairs(s.items) do if it.label == "Apps" then s.sel[1] = i end end; model.key(s, "accept")
check("an added app runs as app:NAME", model.key(s, "accept") == "app:myapp")

s = model.new({ "nttpiano\tNTT-Piano" }); for i, it in ipairs(s.items) do if it.label == "Apps" then s.sel[1] = i end end; model.key(s, "accept")
check("its printed name shows, its package's name runs", model.level(s)[1].label == "NTT-Piano" and model.key(s, "accept") == "app:nttpiano")
local function has(st, label) for _, it in ipairs(st.items) do if it.label == label then return true end end return false end
check("no PlayFont or Hydrolik where they are not", not has(model.new({}), "PlayFont") and not has(model.new({}), "Hydrolik"))
local both = model.new({}, { playfont = true, hydrolik = true })
check("they stand after File transfer where they are", both.items[4].label == "File transfer" and both.items[5].label == "PlayFont" and both.items[6].label == "Hydrolik")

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
    local tool = it.run and it.run:gsub("^view:", ""):gsub("^yes:", "")
    if it.date then if not sh:find('"clock:"*)', 1, true) then missing[#missing + 1] = "clock:" end
    elseif it.items then walk(it.items) elseif not sh:find('"' .. tool .. '")', 1, true) then missing[#missing + 1] = tool end
  end
end
walk(model.items({}, ALL))
check("every item is a tool of pockette-menu " .. table.concat(missing, ", "), #missing == 0)
s = model.new({})
model.draw(scr, s, { battery = 10, blink = true })
check("low battery: a red dot at the top left", scr.ch[1] ~= 32 and scr.fg[1] == P.rgb(P.NORD.red))
model.draw(scr, s, { battery = 10, blink = false })
check("and it blinks", scr.ch[1] == 32)

-- the battery: five cells, by halves; green, a bolt and a pulse while it charges
local BOLT = T.glyph("effect.lightning")[1]
local function bat(info)
  model.draw(scr, s, info)
  local halves, bolt = 0, false
  for c = 47, 51 do local u = scr.ch[c]; halves = halves + (u == 219 and 2 or u == 221 and 1 or 0); bolt = bolt or u == BOLT end
  return halves, scr.fg[47], scr.bg[51], bolt
end
local function is(i, name) return i == P.rgb(P.NORD[name]) end
check("full, half, 1 % and empty", bat({ battery = 100 }) == 10 and bat({ battery = 50 }) == 5 and bat({ battery = 1 }) == 1 and bat({ battery = 0 }) == 0)
local e, fg, bg, bolt = bat({ battery = 60 }); check("on battery: white in a dark slot, no bolt", e == 6 and is(fg, "snow2") and is(bg, "dusk") and not bolt)
e, fg = bat({ battery = 15 }); local _, fg2 = bat({ battery = 5 }); check("low is yellow, then red", is(fg, "yellow") and is(fg2, "red"))
_, fg, bg, bolt = bat({ battery = 60, charging = true, plugged = true, pulse = true }); local _, _, off = bat({ battery = 60, charging = true, plugged = true })
check("charging: green, a bolt, the empty part lit every other time", is(fg, "green") and bolt and is(bg, "deep") and is(off, "dusk"))
_, fg, bg, bolt = bat({ battery = 80, plugged = true, pulse = true }); check("plugged in and not charging: green, still, no bolt", is(fg, "green") and is(bg, "dusk") and not bolt)
bat({ battery = 100, clock = "12:00", volume = 100 }); local row = {}
for c = 1, T.COLS do row[c] = scr.ch[c] >= 33 and scr.ch[c] < 127 and string.char(scr.ch[c]) or " " end
check("the percent and the clock keep apart", table.concat(row):find("100%% 12:00") ~= nil)

-- the volume: a speaker, five rising steps lit by tens of a percent, the percent right after, next to the battery
local function vol(n)
  model.draw(scr, s, { volume = n, battery = 82, clock = "12:00", connected = "jack usbaudio midi keys net storage usb" })
  local halves, rising = 0, true
  for c = 36, 40 do
    halves = halves + (is(scr.fg[c], "snow2") and 2 or is(scr.fg[c], "blue") and 1 or 0)
    rising = rising and scr.ch[c] == T.EXT + model.VOLUME[c - 35]
  end
  local t = {}
  for c = 41, 63 do t[#t + 1] = scr.ch[c] >= 33 and scr.ch[c] < 127 and string.char(scr.ch[c]) or " " end
  return halves, rising, scr.ch[35], table.concat(t)
end
local h, rising, icon, tail = vol(70)
check("volume 70 %: three steps and a half, rising", h == 7 and rising and icon == T.glyph("sys.vol.2")[1])
check("its percent is right after it", tail:find("^ 70%%") ~= nil and tail:find("82%%") ~= nil)
check("full, 5 % and silent", vol(100) == 10 and vol(5) == 1 and vol(0) == 0 and select(3, vol(0)) == T.glyph("sys.mute")[1])
check("100 % clear of the battery", select(4, vol(100)):find("^ 100%% ") ~= nil)

-- the games list: a window of runtimes, then the games; A starts one by its line, Y says what it is
local games = model.parseGames({ "love115\tMaze\t/roms/Love 11.5/Maze\tS", "pyxel\tSnake\t/roms2/Pyxel/Snake.pyxapp\tD", "love115\tZoo\t/roms/Love 11.5/Zoo\tS" })
check("games parsed", #games == 3 and games[2].n == 2 and games[2].card == "D")
s = model.new({}, { games = games })
model.key(s, "accept"); check("Games opens a window of runtimes", s.items[1].items[1].label == "LÖVE 11.5 (2)" and #s.items[1].items == 2)
model.key(s, "down"); model.key(s, "accept")
check("a data card game is marked D", model.level(s)[1].label == "Snake  D")
model.draw(scr, s, {})
model.key(s, "y"); check("Y says what the game is", s.view and s.view.title == "Snake")
model.draw(scr, s, {})
model.key(s, "back"); check("B closes that", not s.view)
check("A starts it by its line", model.key(s, "accept") == "game:2")
check("no games: the item runs the text screen that says where they go", model.new({}).items[1].run == "Games")
-- a view window scrolls and never draws outside itself
s = model.new({}); local long = {}; for i = 1, 40 do long[i] = "line " .. i .. " " .. string.rep("x", 70) end
model.view(s, "Report", long)
check("long lines wrap", #s.view.lines == 80)
model.key(s, "pagedown"); check("page down", s.view.top == 17)
model.key(s, "end"); check("end", s.view.top == 80 - model.VIEW_ROWS + 1)
model.draw(scr, s, {})
check("B leaves the view", model.key(s, "back") == nil and not s.view)
-- Power off asks here
s = model.new({}); for i, it in ipairs(s.items) do if it.label == "Power" then s.sel[1] = i end end; model.key(s, "accept"); model.key(s, "down"); model.key(s, "down")
check("Power off asks first", model.key(s, "accept") == nil and s.ask ~= nil)
model.draw(scr, s, {})
check("other keys do nothing", model.key(s, "down") == nil and s.ask ~= nil)
check("B says no", model.key(s, "back") == nil and s.ask == nil and #s.path == 1)
model.key(s, "accept"); check("A says yes", model.key(s, "accept") == "yes:Power off")
s = model.new({}); for i, it in ipairs(s.items) do if it.label == "Power" then s.sel[1] = i end end; model.key(s, "accept"); model.key(s, "down")
model.key(s, "accept"); check("Restart asks, then says yes:Restart", s.ask ~= nil and model.key(s, "accept") == "yes:Restart")
-- development items: only with the developer file, the pad test only where it is
local function labels(opt)
  local out = {}
  local function all(l) for _, it in ipairs(l) do out[it.label] = true; if it.items then all(it.items) end end end
  all(model.items({}, opt)); return out
end
local plain = labels({})
check("no Developer group, lab or pad test by default", not plain.Developer and not plain["Speaker lab"] and not plain["Kernel log"] and not plain["Pad test (Pong)"])
check("File transfer is a top item that runs the text menu's screen", plain["File transfer"])
check("the developer file shows them", labels({ developer = true, pong = true })["Speaker lab"] and labels({ pong = true })["Pad test (Pong)"])
check("toast icons", model.toastIcon("Battery low: 15%") == "icon.sys.battery" and model.toastIcon("x", true) == "icon.sys.warning")
for _, n in ipairs({ "icon.sys.warning", "icon.sys.bug", "icon.sys.datacard", "icon.sys.sound" }) do check("glyph " .. n, T.glyph(n)[1] ~= 63) end

-- the date window: fields, wrapping, a month's last day, and the tool it gives
s = model.new({}, { now = { year = 2026, month = 1, day = 31, hour = 23, min = 59 }, zone = 8 })
model.date = nil
for i, it in ipairs(s.items) do if it.label == "Settings" then s.sel[1] = i end end
model.key(s, "accept")
for i, it in ipairs(model.level(s)) do if it.label == "Date and time" then s.sel[2] = i end end
check("Date and time opens a window", model.key(s, "accept") == nil and s.date ~= nil)
model.draw(scr, s, {})
model.key(s, "right"); model.key(s, "up")
check("January 31 to February clamps the day", s.date.v[2] == 2 and s.date.v[3] == 28)
model.key(s, "right"); model.key(s, "right"); model.key(s, "up")
check("the hour wraps", s.date.v[4] == 0)
check("A gives the tool", model.key(s, "accept") == "clock:2026-02-28 00:59 8" and s.date == nil)
-- Format asks twice
for i, it in ipairs(model.level(s)) do if it.label == "Format as exFAT" then s.sel[2] = i end end
check("Format asks, then asks again", model.key(s, "accept") == nil and model.key(s, "accept") == nil and s.ask and model.key(s, "accept") == "yes:Format as exFAT")
model.key(s, "accept"); model.draw(scr, s, {}); check("B at either window keeps the card", model.key(s, "back") == nil and s.ask == nil)
check("wrap breaks between words", table.concat(model.wrap("aaa bbb ccc", 7), "|") == "aaa bbb|ccc")
check("the theme drew every screen (" .. drawn .. ")", bad == 0 and drawn > 50)
os.exit(bad)
