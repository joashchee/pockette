-- Pockette_Bench for Solarus (docs/RUNTIMES.md, "The benchmark games"). Original, public domain (CC0).
-- Runs by itself and quits: four phases of moving squares (0, 200, 1000, 3000), POCKETTE_BENCH_SECONDS each (default 5). Solarus updates its
-- world at a fixed 100 a second and draws when it can, so a frame here is a call of on_draw, timed by the wall clock (LuaJIT's ffi when
-- there is one, else /proc/uptime in hundredths). Writes "pockette runtime bench 1" text to POCKETTE_BENCH_OUT when set, else
-- pockette-bench.txt in the quest's write folder, and always to standard output.
local PHASES = { 0, 200, 1000, 3000 }
local SECS = tonumber(os.getenv and os.getenv("POCKETTE_BENCH_SECONDS") or "") or 5
local W, H = 320, 240

local function readfile(p)
  if not io or not io.open then return nil end
  local f = io.open(p, "r"); if not f then return nil end
  local s = f:read("*a"); f:close(); return s
end

local now
do
  local ok, ffi = pcall(require, "ffi")
  if ok then
    pcall(ffi.cdef, "typedef struct { long tv_sec; long tv_nsec; } pb_timespec; int clock_gettime(int, pb_timespec *);")
    local ts = ffi.new("pb_timespec")
    now = function() ffi.C.clock_gettime(1, ts); return tonumber(ts.tv_sec) + tonumber(ts.tv_nsec) / 1e9 end
  else
    now = function() local u = readfile("/proc/uptime"); return u and tonumber(u:match("^(%S+)")) or sol.main.get_elapsed_time() / 1000 end
  end
end

local function fields()
  local st = readfile("/proc/self/stat"); if not st then return nil end
  local f = {}; for w in st:match("%) (.*)$"):gmatch("%S+") do f[#f + 1] = w end; return f
end
local function since_start()
  local f, up = fields(), readfile("/proc/uptime")
  if not f or not up then return nil end
  return tonumber(up:match("^(%S+)")) - tonumber(f[20]) / 100
end
local function pct(s, p) if #s == 0 then return 0 end; return s[math.max(1, math.ceil(#s * p))] end

local square = sol.surface.create(6, 6)
square:fill_color({ 140, 220, 140 })
local background = sol.surface.create(W, H)
background:fill_color({ 16, 18, 40 })

local phase, t0, frames, ft, last, objs, results, first_frame, finished = 1, 0, 0, {}, nil, {}, {}, nil, false

local function start_phase(i)
  phase, frames, ft, last, objs = i, 0, {}, nil, {}
  for k = 1, PHASES[i] do
    objs[k] = { (k * 37) % (W - 8), (k * 53) % (H - 8), ((k % 7) - 3 ~= 0) and ((k % 7) - 3) or 1, ((k % 5) - 2 ~= 0) and ((k % 5) - 2) or 1 }
  end
  t0 = now()
end

local function finish_phase()
  local secs = now() - t0
  table.sort(ft)
  local late = 0; for _, d in ipairs(ft) do if d > 1.5 / 60 then late = late + 1 end end
  results[#results + 1] = string.format("phase objects=%d frames=%d seconds=%.2f fps=%.1f ft_ms p50=%.2f p95=%.2f p99=%.2f max=%.2f late=%d",
    PHASES[phase], frames, secs, frames / math.max(secs, 0.001), pct(ft, 0.5) * 1000, pct(ft, 0.95) * 1000, pct(ft, 0.99) * 1000,
    (ft[#ft] or 0) * 1000, late)
end

local function report(why)
  local f = fields()
  local st = readfile("/proc/self/status") or ""
  local lines = { "# pockette runtime bench 1",
    "runtime: Solarus " .. tostring(sol.main.get_solarus_version and sol.main.get_solarus_version() or "?"),
    "engine: " .. (jit and jit.version or _VERSION),
    "game: Pockette_Bench (Solarus)",
    "os: " .. tostring(sol.main.get_os and sol.main.get_os() or "?") .. " " .. ((readfile("/proc/version") or "?"):match("^[^\n]*")),
    "model: " .. ((readfile("/proc/device-tree/model") or "?"):gsub("%z", "")),
    "renderer: ? (Solarus 1.6 gives Lua no renderer; the engine logs it: engine_renderer in the system section)",
    "screen: " .. W .. "x" .. H .. " (quest size)",
    "first_frame_s: " .. (first_frame and string.format("%.2f", first_frame) or "?"),
    "ended: " .. why }
  for _, r in ipairs(results) do lines[#lines + 1] = r end
  lines[#lines + 1] = "rss_kb: " .. tostring(st:match("VmRSS:%s*(%d+)") or "?")
  lines[#lines + 1] = "cpu_s: " .. (f and string.format("%.2f", (tonumber(f[12]) + tonumber(f[13])) / 100) or "?")
  lines[#lines + 1] = "end"
  local text = table.concat(lines, "\n") .. "\n"
  print(text)
  local out = os.getenv and os.getenv("POCKETTE_BENCH_OUT")
  local fh = out and io and io.open(out, "w")
  if fh then fh:write(text); fh:close()
  else local q = sol.file.open("pockette-bench.txt", "w"); if q then q:write(text); q:close() end end
end

local function finish(why)
  if finished then return end
  finished = true; finish_phase(); report(why); sol.main.exit()
end

function sol.main:on_started()
  start_phase(1)
end

function sol.main:on_draw(screen)
  local t = now()
  if not first_frame then first_frame = since_start() or -1 end
  if last then ft[#ft + 1] = t - last end
  last = t
  frames = frames + 1
  background:draw(screen)
  for _, o in ipairs(objs) do
    o[1] = o[1] + o[3]; o[2] = o[2] + o[4]
    if o[1] < 0 or o[1] > W - 8 then o[3] = -o[3] end
    if o[2] < 10 or o[2] > H - 8 then o[4] = -o[4] end
    square:draw(screen, o[1], o[2])
  end
  if finished then return end
  if t - t0 >= SECS then
    if phase < #PHASES then finish_phase(); start_phase(phase + 1) else finish("done") end
  end
end

function sol.main:on_key_pressed(key)
  if key == "escape" then finish("escape") return true end
  return false
end
