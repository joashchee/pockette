# Pockette_Bench for Godot 3 (docs/RUNTIMES.md, "The benchmark games"). Original, public domain (CC0).
# Runs by itself and quits: four phases of moving squares (0, 200, 1000, 3000), POCKETTE_BENCH_SECONDS each (default 5), and writes
# "pockette runtime bench 1" text to POCKETTE_BENCH_OUT when set, else user://pockette-bench.txt, and always to standard output.
extends Node2D

const PHASES = [0, 200, 1000, 3000]
var secs = 5.0
var phase = 0
var t0 = 0
var last = 0
var frames = 0
var ft = []
var objs = []
var results = []
var first_frame = -1.0
var finished = false

func read_text(p):
	var f = File.new()
	if f.open(p, File.READ) != OK:
		return ""
	# line by line: get_as_text reads by the file's length, and /proc's files say 0 (the unit's runtime-check-3: first_frame_s -1.00)
	var s = ""
	var n = 0
	while n < 4096:
		var l = f.get_line()
		if f.eof_reached() and l == "":
			break
		s += l + "\n"
		n += 1
		if f.eof_reached():
			break
	f.close()
	return s

func proc_fields():
	var st = read_text("/proc/self/stat")
	if st == "":
		return []
	return st.substr(st.find_last(") ") + 2).split(" ", false)

func since_start():
	var f = proc_fields()
	var up = read_text("/proc/uptime")
	if f.size() < 20 or up == "":
		return -1.0
	return float(up.split(" ")[0]) - float(f[19]) / 100.0

func pct(xs, p):
	if xs.size() == 0:
		return 0.0
	return xs[clamp(int(ceil(xs.size() * p)) - 1, 0, xs.size() - 1)]

func _ready():
	var e = OS.get_environment("POCKETTE_BENCH_SECONDS")
	if e != "":
		secs = float(e)
	start_phase(0)

func start_phase(i):
	phase = i
	frames = 0
	ft = []
	objs = []
	last = 0
	for k in range(PHASES[i]):
		var dx = (k % 7) - 3
		var dy = (k % 5) - 2
		objs.append([float((k * 37) % 620), float((k * 53) % 460), float(dx if dx != 0 else 1) * 120.0, float(dy if dy != 0 else 1) * 120.0])
	t0 = OS.get_ticks_usec()

func finish_phase():
	var s = (OS.get_ticks_usec() - t0) / 1000000.0
	ft.sort()
	var late = 0
	for d in ft:
		if d > 1.5 / 60.0:
			late += 1
	results.append("phase objects=%d frames=%d seconds=%.2f fps=%.1f ft_ms p50=%.2f p95=%.2f p99=%.2f max=%.2f late=%d" % [
		PHASES[phase], frames, s, frames / max(s, 0.001), pct(ft, 0.5) * 1000.0, pct(ft, 0.95) * 1000.0, pct(ft, 0.99) * 1000.0,
		(ft[ft.size() - 1] if ft.size() > 0 else 0.0) * 1000.0, late])

func report(why):
	var v = Engine.get_version_info()
	var f = proc_fields()
	var st = read_text("/proc/self/status")
	var rss = "?"
	for l in st.split("\n"):
		if l.begins_with("VmRSS:"):
			rss = l.split(":")[1].strip_edges().split(" ")[0]
	var lines = ["# pockette runtime bench 1",
		"runtime: Godot %s" % v.string,
		"engine: %s" % OS.get_current_video_driver(),
		"game: Pockette_Bench (Godot)",
		"os: %s %s" % [OS.get_name(), read_text("/proc/version").split("\n")[0]],
		"model: %s" % read_text("/proc/device-tree/model").replace(char(0), ""),
		"cpus: %d" % OS.get_processor_count(),
		"renderer: %s / %s" % [VisualServer.get_video_adapter_vendor(), VisualServer.get_video_adapter_name()],
		"screen: %dx%d" % [OS.window_size.x, OS.window_size.y],
		"first_frame_s: %.2f" % first_frame,
		"ended: %s" % why]
	lines += results
	lines.append("rss_kb: %s" % rss)
	lines.append("cpu_s: %s" % (str((float(f[11]) + float(f[12])) / 100.0) if f.size() > 12 else "?"))
	lines.append("static_mem_kb: %d" % (OS.get_static_memory_usage() / 1024))
	lines.append("end")
	var text = PoolStringArray(lines).join("\n") + "\n"
	print(text)
	var out = OS.get_environment("POCKETTE_BENCH_OUT")
	if out == "":
		out = "user://pockette-bench.txt"
	var fh = File.new()
	if fh.open(out, File.WRITE) == OK:
		fh.store_string(text)
		fh.close()

func finish(why):
	if finished:
		return
	finished = true
	finish_phase()
	report(why)
	get_tree().quit()

func _process(delta):
	var now = OS.get_ticks_usec()
	if first_frame < 0:
		first_frame = since_start()
	if last != 0:
		ft.append((now - last) / 1000000.0)
	last = now
	frames += 1
	for o in objs:
		o[0] += o[2] * delta
		o[1] += o[3] * delta
		if o[0] < 0 or o[0] > 628:
			o[2] = -o[2]
		if o[1] < 24 or o[1] > 468:
			o[3] = -o[3]
	if Input.is_action_just_pressed("ui_cancel"):
		finish("escape")
		return
	if not finished and (now - t0) / 1000000.0 >= secs:
		if phase < PHASES.size() - 1:
			finish_phase()
			start_phase(phase + 1)
		else:
			finish("done")
	update()

func _draw():
	draw_rect(Rect2(0, 0, 640, 480), Color(0.06, 0.07, 0.16))
	for o in objs:
		draw_rect(Rect2(o[0], o[1], 12, 12), Color(0.55, 0.85, 0.55))
	draw_rect(Rect2(0, 0, 640, 20), Color(0.2, 0.2, 0.35))
	draw_rect(Rect2(0, 0, 160 * (phase + 1), 6), Color(0.9, 0.9, 0.3))
