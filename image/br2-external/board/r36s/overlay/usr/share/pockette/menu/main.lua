-- Pockette's menu: LOVE 11.5 on r3i6nos's theme with pockette-theme over it (docs/UI.md). It only chooses: the chosen tool's name goes to
-- POCKETTE_NEXT and the menu quits; pockette-session runs it on the console and starts the menu again.
package.path = (os.getenv("R3I6NOS_THEME") or "/usr/share/pockette/theme") .. "/?.lua;" .. package.path
local T = require("r3i6nos_ansiapps")
local input = require("r3i6nos_input")
local model = require("model")

local RUN = os.getenv("POCKETTE_RUN") or "/run/pockette"
local NEXT = os.getenv("POCKETTE_NEXT") or (RUN .. "/next")
local STATE = RUN .. "/menu-state"
local pad, state, scr = input.new(), nil, nil
local info, seen, dirty, age, shot = {}, nil, true, 99, os.getenv("POCKETTE_SHOT")
local toastLeft = 0
local up = nil

local function read(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local s = f:read("*l"); f:close()
  return s
end

local function sample()
  local bat = os.getenv("POCKETTE_BATTERY_DIR") or "/sys/class/power_supply/rk817-battery"
  info.battery = tonumber(read(bat .. "/capacity"))
  info.charging = read(bat .. "/status") == "Charging"
  info.plugged = read((os.getenv("POCKETTE_CHARGER_DIR") or "/sys/class/power_supply/dc-charger") .. "/online") == "1"
  info.volume = tonumber(read(RUN .. "/volume-pct"))
  info.clock = os.date("%H:%M")
  info.connected = read(RUN .. "/connected")
  -- the newest line of the events file, once: "number<TAB>info|error<TAB>text"
  local f = io.open(RUN .. "/events", "r")
  if f then
    local last
    for line in f:lines() do last = line end
    f:close()
    local n, kind, text = (last or ""):match("^(%d+)\t(%a+)\t(.*)$")
    if n and seen and n ~= seen then info.toast, info.toastError, toastLeft = text, kind == "error", 3 end
    local v = n and text:match("^Volume (%d+)%%")
    if v then info.volume = tonumber(v) end
    seen = n or seen or "0"
  else seen = seen or "0" end
end

local function lines(path)
  local out, f = {}, io.open(path, "r")
  if f then for l in f:lines() do out[#out + 1] = l end f:close() end
  return out
end

local function act(a)
  if info.toast and info.toastError then info.toast = nil; dirty = true; return end -- the key dismisses the error and is used up
  local tool = model.key(state, a)
  dirty = true
  if tool then
    local f = io.open(STATE, "w")
    if f then f:write(table.concat(state.path, " "), "\n", table.concat(state.sel, " "), "\n"); f:close() end
    f = assert(io.open(NEXT, "w")); f:write(tool, "\n"); f:close()
    love.event.quit(0)
  end
end

function love.load()
  io.stdout:setvbuf("no")
  T.init()
  local w, h, flags = love.window.getMode()
  print("window", w, h, "fullscreen", tostring(flags.fullscreen), "driver", os.getenv("SDL_VIDEODRIVER"))
  print("renderer", love.graphics.getRendererInfo())
  scr = T.screen()
  local opt = { games = model.parseGames(lines(RUN .. "/games.tsv")), pong = read(RUN .. "/have-pong") == "1",
    developer = read(RUN .. "/developer") == "1", playfont = read(RUN .. "/have-playfont") == "1", hydrolik = read(RUN .. "/have-hydrolik") == "1", now = os.date("*t"), zone = tonumber(read(RUN .. "/timezone")) }
  for _, l in ipairs(lines(RUN .. "/cards")) do opt.card = l:match("^DATA_DISK=(%S+)") or opt.card end
  state = model.new(lines(RUN .. "/apps"), opt)
  local s = lines(STATE) -- come back where the tool was chosen from
  if s[2] then
    local path, sel = {}, {}
    for n in s[1]:gmatch("%d+") do path[#path + 1] = tonumber(n) end
    for n in s[2]:gmatch("%d+") do sel[#sel + 1] = tonumber(n) end
    state.path, state.sel = path, sel
    if not pcall(model.level, state) or not pcall(model.draw, scr, state, info) then state = model.new(lines(RUN .. "/apps"), opt) end
  end
  local v = lines(RUN .. "/view.txt") -- a report the last choice asked to read
  if #v > 0 then model.view(state, read(RUN .. "/view-title") or "", v) end
  if love.mouse then love.mouse.setVisible(false) end
end

function love.joystickpressed(_, b) local a = input.button(pad, b, true); if a then act(a) end end
function love.joystickreleased(_, b) input.button(pad, b, false) end
function love.joystickaxis(_, axis, v) input.axis(pad, axis, v) end
function love.keypressed(k) local a = input.key(pad, k, true); if a then act(a) end end
function love.keyreleased(k) input.key(pad, k, false) end

function love.update(dt)
  for _, a in ipairs(input.tick(pad, dt)) do act(a) end
  age = age + dt
  if info.toast and not info.toastError then
    toastLeft = toastLeft - dt
    if toastLeft <= 0 then info.toast = nil; dirty = true end
  end
  if age >= 1 then
    age = 0
    if info.battery and info.battery < 20 and not info.charging then info.blink = not info.blink; dirty = true end
    if info.charging then info.pulse = not info.pulse; dirty = true end -- a draw a second, only while the charger feeds it
    local before = tostring(info.battery) .. tostring(info.volume) .. tostring(info.clock) .. tostring(info.toast) .. tostring(info.charging) .. tostring(info.plugged) .. tostring(info.connected)
    sample()
    if before ~= tostring(info.battery) .. tostring(info.volume) .. tostring(info.clock) .. tostring(info.toast) .. tostring(info.charging) .. tostring(info.plugged) .. tostring(info.connected) then dirty = true end
  end
end

function love.draw()
  model.draw(scr, state, info)
  T.draw(scr)
end

-- nothing uses CPU when idle: draw only on a change, and sleep between looks
function love.run()
  love.load()
  love.timer.step()
  local frames, todo = 0, 0
  return function()
    love.event.pump()
    for name, a, b, c, d in love.event.poll() do
      if name == "quit" then return a or 0 end
      love.handlers[name](a, b, c, d)
    end
    local dt = love.timer.step()
    love.update(dt)
    -- on the unit a single present stayed on a black screen until the next one (2026-12-13): every change is presented three times
    if dirty then todo, dirty = 3, false end
    if todo > 0 or shot then
      love.graphics.origin()
      love.draw()
      frames = frames + 1
      if shot and frames == 3 then
        love.graphics.captureScreenshot(function(img) img:encode("png", "shot.png"); love.event.quit(0) end)
      end
      love.graphics.present()
      if not up then up = io.open(RUN .. "/menu-up", "w"); if up then up:close() end end -- pockette-session waits for this
      todo = todo - 1
    end
    love.timer.sleep(input.stick_active(pad) and 0.02 or 0.05)
  end
end
