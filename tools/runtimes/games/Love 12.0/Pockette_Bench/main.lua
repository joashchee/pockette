-- Pockette_Bench for LÖVE 11.5 and 12.0 (docs/RUNTIMES.md, "The benchmark games"). Original, public domain (CC0).
-- Runs by itself and quits: four phases of moving squares (0, 200, 1000, 3000), POCKETTE_BENCH_SECONDS each (default 5), and writes
-- what it measured as "pockette runtime bench 1" text: to POCKETTE_BENCH_OUT when set (Pockette's launcher names a file in the unit's
-- folder), else to its own save folder (pockette-bench.txt), and always to standard output, so a run on r3i6nos or a desktop logs too.
-- Select+Start held (the launcher) or Escape leaves early; what was measured so far is still written.

local PHASES = { 0, 200, 1000, 3000 }
local SECS = tonumber(os.getenv("POCKETTE_BENCH_SECONDS") or "") or 5
local phase, t0, frames, ft, objs = 0, 0, 0, {}, {}
local results, lines = {}, {}
local started_ms

local function readfile(p) local f = io.open(p, "r"); if not f then return nil end; local s = f:read("*a"); f:close(); return s end
local function first_line(p) local s = readfile(p); return s and s:match("^[^\n]*") or nil end

-- seconds since this process started, from /proc (the time to the first frame includes the runtime's own start)
local function since_start()
  local up = readfile("/proc/uptime"); local st = readfile("/proc/self/stat")
  if not up or not st then return nil end
  local after = st:match("%) (.*)$"); if not after then return nil end
  local f = {}; for w in after:gmatch("%S+") do f[#f + 1] = w end
  local start = tonumber(f[20]); if not start then return nil end   -- field 22, starttime in clock ticks (100 a second)
  return tonumber(up:match("^(%S+)")) - start / 100
end
local function cpu_seconds()
  local st = readfile("/proc/self/stat"); if not st then return nil end
  local after = st:match("%) (.*)$"); local f = {}; for w in after:gmatch("%S+") do f[#f + 1] = w end
  return ((tonumber(f[12]) or 0) + (tonumber(f[13]) or 0)) / 100
end
local function rss_kb() local s = readfile("/proc/self/status"); return s and tonumber(s:match("VmRSS:%s*(%d+)")) end

local function pct(sorted, p) if #sorted == 0 then return 0 end; return sorted[math.max(1, math.ceil(#sorted * p))] end

local function start_phase(i)
  phase, frames, ft, objs = i, 0, {}, {}
  for k = 1, PHASES[i] do
    objs[k] = { x = (k * 37) % 620, y = (k * 53) % 460, dx = ((k % 7) - 3) * 40 + 20, dy = ((k % 5) - 2) * 40 + 15, c = (k % 6) / 6 }
  end
  t0 = love.timer.getTime()
end

local function finish_phase()
  local secs = love.timer.getTime() - t0
  table.sort(ft)
  local late = 0; for _, d in ipairs(ft) do if d > 1.5 / 60 then late = late + 1 end end
  results[#results + 1] = string.format("phase objects=%d frames=%d seconds=%.2f fps=%.1f ft_ms p50=%.2f p95=%.2f p99=%.2f max=%.2f late=%d",
    PHASES[phase], frames, secs, frames / math.max(secs, 0.001), pct(ft, 0.5) * 1000, pct(ft, 0.95) * 1000, pct(ft, 0.99) * 1000,
    (ft[#ft] or 0) * 1000, late)
end

local function report(why)
  local maj, min, rev, code = love.getVersion()
  local name, version, vendor, device = love.graphics.getRendererInfo()
  local w, h = love.graphics.getDimensions()
  lines = { "# pockette runtime bench 1",
    "runtime: LOVE " .. maj .. "." .. min .. "." .. rev .. " (" .. tostring(code) .. ")",
    "engine: " .. (jit and jit.version or _VERSION) .. (jit and (" " .. jit.arch) or ""),
    "game: Pockette_Bench (LOVE)",
    "os: " .. love.system.getOS() .. " " .. (first_line("/proc/version") or "?"),
    "model: " .. ((readfile("/proc/device-tree/model") or "?"):gsub("%z", "")),
    "cpus: " .. tostring(love.system.getProcessorCount()),
    "renderer: " .. tostring(name) .. " " .. tostring(version) .. " / " .. tostring(vendor) .. " / " .. tostring(device),
    "screen: " .. w .. "x" .. h,
    "first_frame_s: " .. (started_ms and string.format("%.2f", started_ms) or "?"),
    "ended: " .. why }
  for _, r in ipairs(results) do lines[#lines + 1] = r end
  lines[#lines + 1] = "rss_kb: " .. tostring(rss_kb() or "?")
  lines[#lines + 1] = "cpu_s: " .. tostring(cpu_seconds() or "?")
  lines[#lines + 1] = "end"
  local text = table.concat(lines, "\n") .. "\n"
  io.write(text); io.flush()
  local out = os.getenv("POCKETTE_BENCH_OUT")
  local f = out and io.open(out, "w")
  if f then f:write(text); f:close() else love.filesystem.write("pockette-bench.txt", text) end
end

function love.load()
  love.graphics.setBackgroundColor(0.06, 0.07, 0.16)
  start_phase(1)
end

function love.update(dt)
  if not started_ms then started_ms = since_start() or -1 end
  if frames > 0 then ft[#ft + 1] = dt end   -- the first frame of a phase carries the setup
  frames = frames + 1
  for _, o in ipairs(objs) do
    o.x = o.x + o.dx * dt; o.y = o.y + o.dy * dt
    if o.x < 0 or o.x > 628 then o.dx = -o.dx end
    if o.y < 24 or o.y > 468 then o.dy = -o.dy end
  end
  if love.timer.getTime() - t0 >= SECS then
    finish_phase()
    if phase < #PHASES then start_phase(phase + 1) else report("done"); love.event.quit() end
  end
end

function love.draw()
  for _, o in ipairs(objs) do
    love.graphics.setColor(0.4 + o.c * 0.6, 1 - o.c * 0.5, 0.6, 1)
    love.graphics.rectangle("fill", o.x, o.y, 12, 12)
  end
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.print(string.format("Pockette Bench  phase %d/%d  %d squares  %d fps", phase, #PHASES, PHASES[phase], love.timer.getFPS()), 8, 4)
end

function love.keypressed(k) if k == "escape" then finish_phase(); report("escape"); love.event.quit() end end
function love.quit() if #lines == 0 then finish_phase(); report("quit") end end
