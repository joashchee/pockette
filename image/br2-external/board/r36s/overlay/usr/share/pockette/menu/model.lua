-- The menu's items and how they are drawn (docs/UI.md). Pure Lua over pockette_ui, tested with luajit; main.lua does the LOVE part.
-- An item either runs a tool of pockette-menu by that tool's name (do = "..."), or opens a window of more items (items = {...}).
local T = require("r3i6nos_ansiapps")
local P = require("pockette_ui")
local N = P.NORD

local M = {}

local function run(label, name, icon, hint) return { label = label, run = name or label, icon = icon, hint = hint } end
local function group(label, icon, hint, items) return { label = label, icon = icon, hint = hint, items = items } end

--- The list and its order are the maintainer's to tune until the first release. apps: names added from a card.
function M.items(apps)
  local added = {}
  for _, a in ipairs(apps or {}) do added[#added + 1] = run(a, "app:" .. a, "icon.sys.packages") end
  if #added == 0 then added[1] = run("Install apps from card", nil, "icon.sys.update") end
  return {
    run("Games", "Games", "icon.sys.pad", "your games, from both cards"),
    run("DOS", "DOS", "icon.file.exec", "programs and the DOS prompt"),
    run("Files", "NTTFiles", "icon.file.folder", "NTTFiles, the file manager"),
    run("PlayFont", "PlayFont", "icon.file.music", "play a SoundFont"),
    group("Apps", "icon.sys.packages", "added from pockette/install", added),
    group("Settings", "icon.sys.settings", "sound, screen, date, cards, battery", {
      run("Output: mono/stereo"), run("Sound status"), run("CPU speed for games"), run("Date and time"), run("Battery status"),
      run("Battery history"), run("Data card status"), run("Eject data card"), run("Format as exFAT"), run("Format as ext4"),
      run("Grow EASYROMS to fill card"), run("Install apps from card"),
    }),
    group("Tools", "icon.sys.report", "checks and reports", {
      run("Device report"), run("Sound check"), run("Pad test (Pong)"), run("Runtime check"), run("DOS IO Check"), run("Full report (2 min)"),
      run("MIDI check"), run("LED check"), run("Memory check"), run("Kernel log"), run("Graphics driver"), run("Graphics compare"),
      run("Speaker loud test"), run("Headphone test (forced)"), run("Jack watch"), run("Jack pin scan"), run("Speaker lab"),
      run("Right earphone lab"), run("Capacity measurements"), run("Gauge readings"), run("Use by app"), run("Clear battery history"),
    }),
    group("Power", "icon.sys.power", "sleep, restart, power off", { run("Sleep"), run("Restart"), run("Power off") }),
  }
end

M.ROWS = 12 -- items a window shows

function M.new(apps) return { items = M.items(apps), path = {}, sel = { 1 } } end

local function level(s)
  local list, title = s.items, nil
  for _, i in ipairs(s.path) do title, list = list[i].label, list[i].items end
  return list, title
end
M.level = level

--- A button: "up", "down", "pageup", "pagedown", "home", "end", "accept", "back". Returns the tool to run, or nil.
function M.key(s, action)
  local list = level(s)
  local d = #s.path + 1
  if action == "accept" then
    local it = list[s.sel[d]]
    if it.items then s.path[#s.path + 1] = s.sel[d]; s.sel[d + 1] = 1 else return it.run end
  elseif action == "back" then
    if #s.path > 0 then s.sel[d] = nil; s.path[#s.path] = nil end
  else
    s.sel[d] = T.listKey(s.sel[d], #list, M.ROWS, action)
  end
  return nil
end

local function battery(scr, col, info)
  if not info.battery then return end
  local n = info.charging and "sys.bat.charge" or ("sys.bat." .. math.min(4, math.floor((info.battery + 12) / 25)))
  local x = P.text(scr, col, 0, T.glyph(n), P.rgb(info.battery < 20 and not info.charging and N.yellow or N.snow2))
  P.text(scr, x, 0, ("%3d%%"):format(info.battery), P.rgb(N.snow2))
end

--- Draws the whole screen for state s. info: battery (percent), charging, volume (percent), clock (text), toast (text), toastError.
function M.draw(scr, s, info)
  info = info or {}
  local top = s.items
  P.gradient(scr, 0, 0, T.COLS, T.ROWS, N.night1, N.dusk)
  P.hgradient(scr, 0, 0, T.COLS, N.deep, N.night1, "  Pockette", P.rgb(N.snow2))
  if info.volume then
    local n = info.volume == 0 and "sys.mute" or ("sys.vol." .. math.min(3, math.floor(info.volume / 26)))
    local x = P.text(scr, 37, 0, T.glyph(n), P.rgb(N.snow2))
    P.text(scr, x, 0, ("%3d%%"):format(info.volume), P.rgb(N.snow2))
  end
  battery(scr, 46, info)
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

  local foot = T.ROWS - 1
  P.hgradient(scr, 0, foot, T.COLS, N.night3, N.night0, "", P.rgb(N.snow0))
  local x = P.text(scr, 2, foot, T.glyph("pad.btn.A.on"), P.rgb(N.green))
  x = P.text(scr, x, foot, " open", P.rgb(N.snow0))
  if #s.path > 0 then
    x = P.text(scr, x + 3, foot, T.glyph("pad.btn.B.on"), P.rgb(N.yellow))
    P.text(scr, x, foot, " back", P.rgb(N.snow0))
  end

  -- under 20 % and not charging: a small red dot blinking at the top left (info.blink, turned by main.lua)
  if info.battery and info.battery < 20 and not info.charging and info.blink then P.text(scr, 0, 0, T.glyph("ui.badge.dot"), P.rgb(N.red)) end

  if info.toast then -- over the top bar; an error stays until a button (main.lua)
    P.hgradient(scr, 0, 0, T.COLS, info.toastError and N.red or N.green, info.toastError and N.night2 or N.teal, "  " .. info.toast,
      P.rgb(info.toastError and N.snow2 or N.night0))
  end
end

return M
