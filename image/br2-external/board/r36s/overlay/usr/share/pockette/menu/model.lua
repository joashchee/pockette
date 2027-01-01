-- The menu's items and how they are drawn (docs/UI.md). Pure Lua over pockette_ui, tested with luajit; main.lua does the LOVE part.
-- An item either runs a tool of pockette-menu by that tool's name (do = "..."), or opens a window of more items (items = {...}).
local T = require("r3i6nos_ansiapps")
local P = require("pockette_ui")
local N = P.NORD

local M = {}

local function run(label, name, icon, hint) return { label = label, run = name or label, icon = icon, hint = hint } end
local function view(label) return { label = label, run = "view:" .. label } end -- read in a window of this menu
local function sure(label, ask) return { label = label, run = "yes:" .. label, ask = ask } end -- asked here before it runs
local function erase(label, fs, card) -- Format asks twice; the first window says what is lost
  return { label = label, run = "yes:" .. label, ask = "This ERASES everything on the data card" .. (card and (" (" .. card .. ")") or "")
    .. ". The boot card is not touched." .. (fs == "ext4" and " ext4 is read only by Linux." or ""), again = "Erase the data card now?" }
end
local function group(label, icon, hint, items) return { label = label, icon = icon, hint = hint, items = items } end

local RUNTIMES = { love115 = "LÖVE 11.5", love120 = "LÖVE 12.0", pyxel = "Pyxel", renpy = "Ren'Py", solarus = "Solarus", ags = "AGS",
  dos = "DOS", godot = "Godot" }
local ORDER = { "love115", "love120", "pyxel", "renpy", "solarus", "ags", "dos", "godot" }
local CARDS = { S = "games card", D = "data card", B = "built in" }

--- pockette-games' lines (type, title, path, card) as { n (the line), type, title, path, card }.
function M.parseGames(lines)
  local out = {}
  for n, l in ipairs(lines or {}) do
    local t, title, path, card = l:match("^([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)$")
    if t then out[#out + 1] = { n = n, type = t, title = title, path = path, card = card } end
  end
  return out
end

-- Games: a window of runtimes, then that runtime's games. With no game at all the item runs the text menu's screen, which says where they go.
local function games(list)
  local label, icon, hint = "Games", "icon.sys.pad", "your games, from both cards"
  if #list == 0 then return run(label, label, icon, hint) end
  local groups = {}
  for _, rt in ipairs(ORDER) do
    local items = {}
    for _, g in ipairs(list) do
      if g.type == rt then
        items[#items + 1] = { label = g.title .. (g.card == "D" and "  D" or ""), run = "game:" .. g.n, game = g }
      end
    end
    if #items > 0 then groups[#groups + 1] = group(("%s (%d)"):format(RUNTIMES[rt], #items), nil, nil, items) end
  end
  if #groups == 0 then return run(label, label, icon, hint) end
  return group(label, icon, hint, groups)
end

--- The list and its order are the maintainer's to tune until the first release. apps: those added from a card, each its name or name<TAB>printed name. opt: games (parsed), pong
--- (the pad test is in the image), developer (the file pockette/developer on BOOT shows the Developer group),
--- playfont and hydrolik (each is there, in the image or from a card).
function M.items(apps, opt)
  opt = opt or {}
  local added = {}
  for _, a in ipairs(apps or {}) do
    local name, title = a:match("^([^\t]+)\t(.+)$")
    added[#added + 1] = run(title or a, "app:" .. (name or a), "icon.sys.packages")
  end
  if #added == 0 then added[1] = run("Install apps from card", nil, "icon.sys.update") end
  local tools = { run("USB devices"), view("Device report"), run("Sound check") }
  if opt.pong then tools[#tools + 1] = run("Pad test (Pong)") end
  for _, it in ipairs({ run("Button check"), run("MIDI check"), view("Use by app"), sure("Clear battery history", "Delete the battery history?") }) do
    tools[#tools + 1] = it
  end
  local top = {
    games(opt.games or {}),
    run("DOS", "DOS", "icon.file.exec", "programs and the DOS prompt"),
    run("Files", "NTTFiles", "icon.file.folder", "NTT-Files, the file manager"),
    run("File transfer", nil, "icon.sys.upload", "to and from a computer or phone"),
    group("Apps", "icon.sys.packages", "added from pockette/install", added),
    group("Settings", "icon.sys.settings", "sound, screen, date, cards, battery", {
      run("Output: mono/stereo"), view("Sound status"), run("CPU speed for games"), { label = "Date and time", date = true }, view("Battery status"),
      view("Battery history"), run("Battery run-down"), view("Run-down results"), view("Data card status"), view("Eject data card"), erase("Format as exFAT", "exfat", opt.card),
      erase("Format as ext4", "ext4", opt.card),
      run("Grow EASYROMS to fill card"), run("Install apps from card"),
    }),
    group("Tools", "icon.sys.report", "checks and reports", tools),
    group("Power", "icon.sys.power", "sleep, restart and power off", { run("Sleep"), sure("Restart", "Restart the unit?"), sure("Power off", "Turn the unit off?"), run("Auto sleep") }),
  }
  local music = {}
  if opt.playfont then music[#music + 1] = run("PlayFont", "PlayFont", "icon.file.music", "play a SoundFont") end
  if opt.hydrolik then music[#music + 1] = run("Hydrolik", "Hydrolik", "icon.file.music", "play your music") end
  for i, it in ipairs(music) do table.insert(top, 4 + i, it) end
  if opt.developer then
    top[#top + 1] = group("Developer", "icon.sys.bug", "for development and debugging", {
      run("Benchmark"), run("Full report (2 min)"), run("Runtime check"), run("DOS IO Check"), run("LED check"), run("USB port check"), run("Memory check"), view("Kernel log"),
      run("Graphics driver"), run("Graphics compare"), run("Speaker loud test"), run("Headphone test (forced)"), run("Jack watch"),
      run("Jack pin scan"), run("Speaker lab"), run("Right earphone lab"), view("Capacity measurements"), view("Gauge readings"),
    })
  end
  return top
end

M.ROWS = 12 -- items a window shows

function M.new(apps, opt)
  return { items = M.items(apps, opt), path = {}, sel = { 1 }, now = opt and opt.now, zone = opt and opt.zone }
end

local function level(s)
  local list, title = s.items, nil
  for _, i in ipairs(s.path) do title, list = list[i].label, list[i].items end
  return list, title
end
M.level = level

M.VIEW_ROWS, M.VIEW_COLS = 16, 58 -- a view window's lines and their width

--- Opens a read-only window over the menu: a report a tool wrote, or what a game is.
function M.view(s, title, lines)
  local out = {}
  for _, l in ipairs(lines) do
    local g = T.decode((l:gsub("\27%[[%d;]*m", ""):gsub("\t", "  "):gsub("\r", "")))
    local i = 1
    repeat
      local part = {}
      for k = i, math.min(#g, i + M.VIEW_COLS - 1) do part[#part + 1] = g[k] end
      out[#out + 1] = part
      i = i + M.VIEW_COLS
    until i > #g
  end
  s.view = { title = title, lines = out, top = 1 }
end

local function viewKey(s, action)
  local v = s.view
  local last = math.max(1, #v.lines - M.VIEW_ROWS + 1)
  local step = { up = -1, down = 1, pageup = -M.VIEW_ROWS, pagedown = M.VIEW_ROWS, home = -#v.lines, ["end"] = #v.lines }
  if action == "back" then s.view = nil
  elseif step[action] then v.top = math.max(1, math.min(last, v.top + step[action])) end
end

local LIMITS = { { 2024, 2099 }, { 1, 12 }, { 1, 31 }, { 0, 23 }, { 0, 59 }, { -12, 14 } } -- year month day hour minute zone

local function monthDays(y, m)
  if m == 2 then return (y % 4 == 0 and (y % 100 ~= 0 or y % 400 == 0)) and 29 or 28 end
  return (m == 4 or m == 6 or m == 9 or m == 11) and 30 or 31
end

--- The date window's value as the tool that sets it: "clock:YYYY-MM-DD HH:MM ZONE".
function M.clockTool(v) return ("clock:%04d-%02d-%02d %02d:%02d %d"):format(v[1], v[2], v[3], v[4], v[5], v[6]) end

local function openDate(s)
  local n = s.now or {}
  local v = { math.max(2026, n.year or 2026), n.month or 1, n.day or 1, n.hour or 12, n.min or 0, s.zone or 0 }
  s.date = { v = v, f = 1 }
end

local function dateKey(s, action)
  local d = s.date
  local by = ({ up = 1, down = -1, pageup = 10, pagedown = -10 })[action]
  if action == "back" then s.date = nil
  elseif action == "accept" then s.date = nil; return M.clockTool(d.v)
  elseif action == "left" then d.f = d.f == 1 and 6 or d.f - 1
  elseif action == "right" then d.f = d.f % 6 + 1
  elseif by then
    local lo, hi = LIMITS[d.f][1], LIMITS[d.f][2]
    if d.f == 3 then hi = monthDays(d.v[1], d.v[2]) end
    d.v[d.f] = (d.v[d.f] - lo + by) % (hi - lo + 1) + lo
  end
  d.v[3] = math.min(d.v[3], monthDays(d.v[1], d.v[2]))
  return nil
end

--- A button: "up", "down", "pageup", "pagedown", "home", "end", "accept", "back", "y". Returns the tool to run, or nil.
function M.key(s, action)
  if s.view then viewKey(s, action); return nil end
  if s.date then return dateKey(s, action) end
  if s.ask then -- a yes or no window: A is yes, B is no, nothing else does anything
    local tool = s.ask.run
    if action == "accept" and s.ask.again then s.ask = { label = s.ask.label, run = tool, ask = s.ask.again }; return nil end
    if action == "accept" then s.ask = nil; return tool end
    if action == "back" then s.ask = nil end
    return nil
  end
  local list = level(s)
  local d = #s.path + 1
  if action == "accept" then
    local it = list[s.sel[d]]
    if it.items then s.path[#s.path + 1] = s.sel[d]; s.sel[d + 1] = 1
    elseif it.ask then s.ask = it
    elseif it.date then openDate(s)
    else return it.run end
  elseif action == "back" then
    if #s.path > 0 then s.sel[d] = nil; s.path[#s.path] = nil end
  elseif action == "y" then
    local g = list[s.sel[d]].game
    if g then
      M.view(s, g.title, { "Runtime:  " .. RUNTIMES[g.type], "Card:     " .. (CARDS[g.card] or g.card), "Path:     " .. g.path, "",
        "Leave a game: hold Select and Start together for", "2 seconds (or the game's own Quit)." })
    end
  else
    s.sel[d] = T.listKey(s.sel[d], #list, M.ROWS, action)
  end
  return nil
end

-- The battery: a dark slot of five cells filled in halves of a cell, its tip, and the percent. Green while the charger is in; while it charges a
-- bolt stands in it and the empty part lights up every other second (info.pulse, turned by main.lua). Yellow under 20 %, red from 8 % down.
M.BATTERY = 5
local function battery(scr, col, info)
  local n = info.battery
  if not n then return end
  local on = info.charging or info.plugged
  local ink = P.rgb(on and N.green or n <= 8 and N.red or n < 20 and N.yellow or N.snow2)
  local slot = P.rgb(info.charging and info.pulse and N.deep or N.dusk)
  local halves = math.max(n > 0 and 1 or 0, math.floor(n / 100 * M.BATTERY * 2 + 0.5))
  for i = 0, M.BATTERY - 1 do
    local k = halves - i * 2
    scr:put(col + i, 0, k >= 2 and 219 or k == 1 and 221 or 32, ink, slot)
  end
  if info.charging then -- the bolt, dark on the fill or light on the slot
    local mid = math.floor(M.BATTERY / 2)
    local over = halves > mid * 2
    scr:put(col + mid, 0, T.glyph("effect.lightning")[1], over and P.rgb(N.dusk) or P.rgb(N.snow2), over and ink or slot)
  end
  P.text(scr, col + M.BATTERY, 0, "\226\150\160", halves >= M.BATTERY * 2 and ink or P.rgb(N.dusk))
  P.text(scr, col + M.BATTERY + 1, 0, (" %d%%"):format(n), P.rgb(on and N.green or N.snow2))
end

-- The volume: the speaker, five steps rising to the right, and the percent. A step is 20 %, half lit in between; at 0 the speaker is crossed out.
M.VOLUME = { 0x2582, 0x2583, 0x2585, 0x2586, 0x2588 } -- lower blocks: 2, 3, 5, 6 and 8 eighths
local function volume(scr, col, info)
  local n = info.volume
  if not n then return end
  local x = P.text(scr, col, 0, T.glyph(n == 0 and "sys.mute" or "sys.vol." .. math.min(3, math.floor(n / 26))), P.rgb(N.snow2))
  local halves = math.max(n > 0 and 1 or 0, math.floor(n / 10 + 0.5))
  for i, u in ipairs(M.VOLUME) do
    local k = halves - (i - 1) * 2
    scr:put(x + i - 1, 0, T.cell(u) or 219, P.rgb(k >= 2 and N.snow2 or k == 1 and N.blue or N.dusk))
  end
  P.text(scr, x + #M.VOLUME, 0, (" %d%%"):format(n), P.rgb(N.snow2))
end

--- The toast's status glyph, from what it says.
function M.toastIcon(text, isError)
  if isError then return "icon.sys.warning" end
  local t = text:lower()
  if t:find("battery") then return "icon.sys.battery" end
  if t:find("data card") then return "icon.sys.datacard" end
  if t:find("headphones") or t:find("volume") or t:find("audio") then return "icon.sys.sound" end
  if t:find("power") then return "icon.sys.power" end
  return "icon.sys.check"
end

--- text in lines of at most width characters, broken between words (plain ASCII).
function M.wrap(text, width)
  local out, line = {}, ""
  for word in text:gmatch("%S+") do
    if line ~= "" and #line + 1 + #word > width then out[#out + 1] = line; line = word
    else line = line == "" and word or line .. " " .. word end
  end
  out[#out + 1] = line
  return out
end

-- What is connected, a mark each on the top bar (connected.sh's words): between the name and the volume.
M.MARKS = { jack = "sys.headphones", usbaudio = "icon.sys.sound", midi = "icon.file.midi", keys = "icon.sys.keyboard",
  net = "icon.sys.network", storage = "sys.card", usb = "sys.usb" }

local function marks(scr, col, info)
  for word in (info.connected or ""):gmatch("%S+") do
    local g = M.MARKS[word]
    if g and col < 32 then col = P.text(scr, col, 0, T.glyph(g), P.rgb(N.green)) + 1 end
  end
end

--- Draws the whole screen for state s. info: battery (percent), charging (current goes in), plugged (the charger is in), pulse, volume (percent), clock (text), toast (text), toastError,
--- connected (the words of /run/pockette/connected).
function M.draw(scr, s, info)
  info = info or {}
  local top = s.items
  P.gradient(scr, 0, 0, T.COLS, T.ROWS, N.night1, N.dusk)
  P.hgradient(scr, 0, 0, T.COLS, N.deep, N.night1, "  Pockette", P.rgb(N.snow2))
  volume(scr, 34, info)
  battery(scr, 46, info)
  marks(scr, 13, info)
  if info.clock then P.text(scr, T.COLS - 1 - T.width(info.clock), 0, info.clock, P.rgb(N.snow2)) end

  for i, it in ipairs(top) do
    local y = 2 + (i - 1) * 2 + (i > 5 and 1 or 0)
    local on = i == s.sel[1]
    if on then P.hgradient(scr, 2, y, 60, N.ice, N.night2, "", P.rgb(N.night0)) end
    local ink = P.rgb(on and N.night0 or N.ice)
    P.text(scr, 4, y, T.glyph(it.icon), ink)
    P.text(scr, 8, y, it.label, P.rgb(on and N.night0 or N.snow2))
    P.text(scr, 22, y, T.fit(it.hint or "", 38), P.rgb(on and N.night0 or N.blue))
    if it.items then P.text(scr, 60, y, T.glyph("ui.chevron.right"), P.rgb(on and N.snow2 or N.blue)) end
  end

  for d = 1, #s.path do -- each open group is a window over what is under it
    local list, title = s.items, nil
    for k = 1, d do title, list = list[s.path[k]].label, list[s.path[k]].items end
    local page, pages, first, last = T.listWindow(#list, s.sel[d + 1], M.ROWS)
    local w, h = 40, math.min(#list, M.ROWS) + 4
    local col, row = 18 + (d - 1) * 4, math.floor((T.ROWS - h) / 2) + (d - 1)
    P.window(scr, col, row, w, h, title)
    if pages > 1 then P.text(scr, col + w - 10, row, ("Page %d/%d"):format(page, pages), P.rgb(N.snow1)) end
    for k = first, last do
      local it, y = list[k], row + 2 + (k - first)
      local on = k == s.sel[d + 1]
      if on then P.hgradient(scr, col + 1, y, w - 2, N.ice, N.deep, "", P.rgb(N.night0)) end
      if it.icon then P.text(scr, col + 2, y, T.glyph(it.icon), P.rgb(on and N.night0 or N.ice)) end
      P.text(scr, col + (it.icon and 5 or 3), y, T.fit(it.label, w - 8), P.rgb(on and N.night0 or N.snow1))
    end
  end

  if s.view then
    local v = s.view
    P.window(scr, 1, 1, 61, M.VIEW_ROWS + 4, v.title)
    if #v.lines > M.VIEW_ROWS then
      local at = ("%d/%d"):format(math.min(#v.lines, v.top + M.VIEW_ROWS - 1), #v.lines)
      P.text(scr, 60 - #at, 1, at, P.rgb(N.snow1))
    end
    for k = v.top, math.min(#v.lines, v.top + M.VIEW_ROWS - 1) do
      local x = 3
      for _, ch in ipairs(v.lines[k]) do scr:put(x, 3 + k - v.top, ch, P.rgb(N.snow1), scr.bg[(3 + k - v.top) * T.COLS + x + 1]); x = x + 1 end
    end
  elseif s.ask then
    local words, row = M.wrap(s.ask.ask, 36), 9
    P.window(scr, 12, 7, 40, #words + 6, s.ask.label)
    for k, l in ipairs(words) do P.text(scr, 14, row + k - 1, l, P.rgb(N.snow2)) end
    local y = row + #words + 1
    local x = P.text(scr, 15, y, T.glyph("pad.btn.A.on"), P.rgb(N.green))
    x = P.text(scr, x, y, " yes", P.rgb(N.snow0))
    x = P.text(scr, x + 4, y, T.glyph("pad.btn.B.on"), P.rgb(N.yellow))
    P.text(scr, x, y, " no", P.rgb(N.snow0))
  elseif s.date then
    local v = s.date.v
    P.window(scr, 8, 6, 48, 11, "Date and time")
    local parts = { { ("%04d"):format(v[1]), 12, 9 }, { ("%02d"):format(v[2]), 19, 9 }, { ("%02d"):format(v[3]), 24, 9 },
      { ("%02d"):format(v[4]), 31, 9 }, { ("%02d"):format(v[5]), 36, 9 }, { ("UTC%+d"):format(v[6]), 23, 11 } }
    P.text(scr, 17, 9, "-", P.rgb(N.snow1)); P.text(scr, 22, 9, "-", P.rgb(N.snow1)); P.text(scr, 34, 9, ":", P.rgb(N.snow1))
    P.text(scr, 12, 11, "Time zone:", P.rgb(N.snow1))
    for k, p in ipairs(parts) do
      if k == s.date.f then P.hgradient(scr, p[2], p[3], #p[1], N.ice, N.ice, p[1], P.rgb(N.night0))
      else P.text(scr, p[2], p[3], p[1], P.rgb(N.snow2)) end
    end
    P.text(scr, 12, 13, "Left/Right choose, Up/Down change", P.rgb(N.blue))
    P.text(scr, 12, 14, "R1 held: by ten.  A set, B back", P.rgb(N.blue))
  end

  local foot = T.ROWS - 1
  P.hgradient(scr, 0, foot, T.COLS, N.night3, N.night0, "", P.rgb(N.snow0))
  local x = P.text(scr, 2, foot, T.glyph("pad.btn.A.on"), P.rgb(N.green))
  x = P.text(scr, x, foot, s.ask and " yes" or s.date and " set" or " open", P.rgb(N.snow0))
  if #s.path > 0 or s.view or s.ask or s.date then
    x = P.text(scr, x + 3, foot, T.glyph("pad.btn.B.on"), P.rgb(N.yellow))
    P.text(scr, x, foot, " back", P.rgb(N.snow0))
  end

  -- under 20 % and not charging: a small red dot blinking at the top left (info.blink, turned by main.lua)
  if info.battery and info.battery < 20 and not info.charging and info.blink then P.text(scr, 0, 0, T.glyph("ui.badge.dot"), P.rgb(N.red)) end

  if info.toast then -- over the top bar; an error stays until a button (main.lua)
    local ink = P.rgb(info.toastError and N.snow2 or N.night0)
    P.hgradient(scr, 0, 0, T.COLS, info.toastError and N.red or N.green, info.toastError and N.night2 or N.teal, "     " .. info.toast, ink)
    P.text(scr, 2, 0, T.glyph(M.toastIcon(info.toast, info.toastError)), ink)
  end
end

return M
