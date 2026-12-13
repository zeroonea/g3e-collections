extends Node
## AgentHarness — runtime instrumentation for AI-agent driven runs (autoload).
##
## Completely inert unless the game is launched with harness user args, e.g.
##   godot --path games/demo1 -- --harness-out=D:/game-harness/examples/demo1/.harness/runs/x --harness-quit-after=5
## Normally launched by D:/game-harness/gdh/gdh.py (see D:/game-harness/CLAUDE.md). Supported user args:
##   --harness-out=<abs dir>         enable harness, write result.json/screenshots here
##   --harness-quit-after=<sec>      quit after N seconds of game time
##   --harness-quit-frames=<n>       quit after N process frames
##   --harness-shot=<t1,t2,...>      screenshots at game times (seconds); "f120" = frame 120
##   --harness-input=<abs json>      input script to play back (see README.md)
##   --harness-snapshot-every=<sec>  record harness_state() snapshots periodically
##   --harness-no-fail-on-error      exit code 0 even if errors were logged
##   --harness-scene=<res://...tscn> change to this scene at start (for devices, where gdh can't pass --scene)
##   --harness-touch                 emulate touch from mouse (desktop `gdh run --mobile`)
##   --harness-perf                  perf mode: VSync off, no frame cap, no idle sleep, per-frame CPU/GPU
##                                   render time, draw calls, process/physics maxima (result.json "perf")
##   --harness-budget-ms=<ms>        frame budget: perf.budget_ok = p95 frame time <= budget (gdh fails the run)
##   --harness-warmup=<sec>          real seconds of loading / first-use spikes left out of the frame stats (default 1)
##
## On Android, where gdh cannot pass command-line args, it writes the same args as JSON to
## user://gdh_args.json ({"args": [...]}) through `adb run-as`. Debug builds read and delete that file at start.
##
## Game code integration (optional, all safe when the harness is off):
##   * add_to_group("harness_state") + func harness_state() -> Dictionary  => state snapshots
##   * var h = get_node_or_null("/root/AgentHarness"); if h: h.event("name", {...})

const HARNESS_VERSION := "1.0"
const CaptureLogger := preload("res://addons/agent_harness/capture_logger.gd")

var enabled := false
var out_dir := ""
var opts := {}
var logger: CaptureLogger

var _frames := 0
var _game_time := 0.0
var _start_ticks := 0
var _worst_frame_ms := 0.0
var _last_ticks_us := 0
var _quit_after := -1.0
var _quit_frames := -1
var _fail_on_error := true
var _shots: Array[Dictionary] = []
var _screenshots: Array[Dictionary] = []
var _steps: Array[Dictionary] = []
var _pending_releases: Array[Dictionary] = []
var _gestures: Array[Dictionary] = []
var _snapshot_every := -1.0
var _next_snapshot := 0.0
var _snapshots: Array = []
var _events: Array = []
var _finishing := false
var _written := false
var _finish_reason := ""

# Frame statistics (always on, cheap) and perf mode (--harness-perf).
var _perf_mode := false
var _budget_ms := -1.0
var _warmup_us := 1000000
var _frame_ms := PackedFloat32Array()
var _gpu_ms := PackedFloat32Array()
var _render_cpu_ms := PackedFloat32Array()
var _draw_calls := PackedFloat32Array()
var _primitives := PackedFloat32Array()
var _process_ms_max := 0.0
var _physics_ms_max := 0.0
var _next_monitor_us := 0
var _viewport_rid := RID()


func _init() -> void:
	opts = parse_user_args(OS.get_cmdline_user_args())
	if not opts.has("harness-out"):
		opts = _read_args_file()
	enabled = opts.has("harness-out")
	if enabled:
		logger = CaptureLogger.new()
		OS.add_logger(logger)


func _ready() -> void:
	if not enabled:
		set_process(false)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000  # run before game nodes so injected input is seen this frame
	out_dir = ProjectSettings.globalize_path(str(opts["harness-out"]).replace("\\", "/"))
	DirAccess.make_dir_recursive_absolute(out_dir)
	if opts.has("harness-touch"):
		Input.emulate_touch_from_mouse = true
	_quit_after = float(opts.get("harness-quit-after", -1.0))
	_quit_frames = int(opts.get("harness-quit-frames", -1))
	_fail_on_error = not opts.has("harness-no-fail-on-error")
	_snapshot_every = float(opts.get("harness-snapshot-every", -1.0))
	_parse_shots(str(opts.get("harness-shot", "")))
	if opts.has("harness-input"):
		_load_input_script(str(opts["harness-input"]))
	_perf_mode = opts.has("harness-perf") or opts.has("harness-budget-ms")
	_budget_ms = float(opts.get("harness-budget-ms", -1.0))
	_warmup_us = int(float(opts.get("harness-warmup", 1.0)) * 1000000.0)
	if _perf_mode:
		_start_perf_mode()
	_start_ticks = Time.get_ticks_msec()
	_last_ticks_us = Time.get_ticks_usec()
	get_tree().root.close_requested.connect(func(): _finish("window_closed"))
	if opts.has("harness-scene"):
		get_tree().change_scene_to_file.call_deferred(str(opts["harness-scene"]))
	print("[harness] enabled v%s out=%s display=%s os=%s" % [HARNESS_VERSION, out_dir, DisplayServer.get_name(), OS.get_name()])


func _process(delta: float) -> void:
	if _finishing:
		return
	_frames += 1
	_game_time += delta
	var now_us := Time.get_ticks_usec()
	var frame_ms := (now_us - _last_ticks_us) / 1000.0
	_worst_frame_ms = maxf(_worst_frame_ms, frame_ms) if _frames > 5 else 0.0
	_last_ticks_us = now_us
	if now_us - _start_ticks * 1000 >= _warmup_us and _frames > 5:
		_sample_perf(frame_ms, now_us)

	_play_input()

	for shot in _shots:
		if shot.done:
			continue
		var due: bool = (shot.frame >= 0 and _frames >= shot.frame) or (shot.frame < 0 and _game_time >= shot.at)
		if due:
			shot.done = true
			screenshot(shot.name)

	if _snapshot_every > 0.0 and _game_time >= _next_snapshot:
		_next_snapshot += _snapshot_every
		_snapshots.append(collect_state())

	if (_quit_after >= 0.0 and _game_time >= _quit_after) or (_quit_frames >= 0 and _frames >= _quit_frames):
		_finish("quit_after")


## Public API: record a semantic game event (shows up in result.json "events").
func event(name: String, data := {}) -> void:
	if enabled:
		_events.append({"t": snappedf(_game_time, 0.001), "frame": _frames, "name": name, "data": to_json_safe(data)})


## Public API: take a screenshot now (async). Returns the absolute PNG path or "".
func screenshot(name := "") -> String:
	if not enabled:
		return ""
	if name.is_empty():
		name = "shot_%02d_%.2fs" % [_screenshots.size() + 1, _game_time]
	if DisplayServer.get_name() == "headless":
		push_warning("[harness] screenshot '%s' skipped: headless mode has no renderer" % name)
		return ""
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		push_warning("[harness] screenshot '%s' failed: empty viewport image" % name)
		return ""
	var path := out_dir.path_join(name + ".png")
	var err := img.save_png(path)
	if err != OK:
		push_error("[harness] could not save screenshot %s (err %d)" % [path, err])
		return ""
	_screenshots.append({"name": name, "path": path, "t": snappedf(_game_time, 0.001), "frame": _frames})
	print("[harness] screenshot %s" % path)
	return path


## Collects harness_state() from every node in group "harness_state".
func collect_state() -> Dictionary:
	var nodes := {}
	for node in get_tree().get_nodes_in_group("harness_state"):
		if node.has_method("harness_state"):
			nodes[str(node.get_path())] = to_json_safe(node.harness_state())
	return {"t": snappedf(_game_time, 0.001), "frame": _frames, "state": nodes}


# --- frame statistics / perf mode -------------------------------------------

func _start_perf_mode() -> void:
	# Uncapped frames: VSync and frame caps hide headroom (a 4 ms and a 15 ms frame both read 60 FPS).
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		_viewport_rid = get_tree().root.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(_viewport_rid, true)
	Engine.max_fps = 0
	OS.low_processor_usage_mode = false
	# Without a drawable window Godot sleeps this long every frame (6.9 ms default), which would be counted.
	OS.low_processor_usage_mode_sleep_usec = 0
	print("[harness] perf mode: vsync off, max_fps 0, budget %s ms, warmup %.1fs"
			% [str(_budget_ms) if _budget_ms > 0.0 else "none", _warmup_us / 1000000.0])


func _sample_perf(frame_ms: float, now_us: int) -> void:
	_frame_ms.append(frame_ms)
	if not _perf_mode:
		return
	_draw_calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_primitives.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	if _viewport_rid.is_valid():
		_gpu_ms.append(RenderingServer.viewport_get_measured_render_time_gpu(_viewport_rid))
		_render_cpu_ms.append(RenderingServer.viewport_get_measured_render_time_cpu(_viewport_rid)
				+ RenderingServer.get_frame_setup_time_cpu())
	# TIME_PROCESS / TIME_PHYSICS_PROCESS are the worst step of the last second (seconds), so read once a second,
	# the first time one second after the warmup (an earlier read would still cover the warmup).
	if _next_monitor_us == 0:
		_next_monitor_us = now_us + 1000000
	elif now_us >= _next_monitor_us:
		_next_monitor_us = now_us + 1000000
		_process_ms_max = maxf(_process_ms_max, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		_physics_ms_max = maxf(_physics_ms_max, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)


## avg / p50 / p95 / p99 / max of a sample array (ms or counts), rounded.
static func distribution(values: PackedFloat32Array, step := 0.01) -> Dictionary:
	if values.is_empty():
		return {}
	var v := values.duplicate()
	v.sort()
	var total := 0.0
	for x in v:
		total += x
	var n := v.size()
	return {
		"avg": snappedf(total / n, step),
		"p50": snappedf(v[int(n * 0.50)], step),
		"p95": snappedf(v[mini(int(n * 0.95), n - 1)], step),
		"p99": snappedf(v[mini(int(n * 0.99), n - 1)], step),
		"max": snappedf(v[n - 1], step),
	}


## The frame-time part of result.json "perf" (empty until frames were sampled after the warmup).
func perf_stats() -> Dictionary:
	if _frame_ms.is_empty():
		return {}
	var frame := distribution(_frame_ms)
	var out := {
		"perf_mode": _perf_mode,
		"warmup_s": _warmup_us / 1000000.0,
		"samples": _frame_ms.size(),
		"frame_ms": frame,
		"fps_from_avg": snappedf(1000.0 / frame["avg"], 0.1) if frame["avg"] > 0.0 else 0.0,
	}
	if _budget_ms > 0.0:
		var over := 0
		for x in _frame_ms:
			if x > _budget_ms:
				over += 1
		out["budget_ms"] = _budget_ms
		out["over_budget"] = over
		out["over_budget_pct"] = snappedf(100.0 * over / _frame_ms.size(), 0.1)
		out["budget_ok"] = frame["p95"] <= _budget_ms
	if _perf_mode:
		out["vsync"] = "off" if _viewport_rid.is_valid() else "headless"
		out["draw_calls_frame"] = distribution(_draw_calls, 1.0)
		out["primitives_frame"] = distribution(_primitives, 1.0)
		out["process_ms_max"] = snappedf(_process_ms_max, 0.01)
		out["physics_ms_max"] = snappedf(_physics_ms_max, 0.01)
		out["pipeline_compilations"] = {
			"canvas": Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS),
			"mesh": Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH),
			"surface": Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE),
			"draw": Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW),
			"specialization": Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION),
		}
		if not _gpu_ms.is_empty():
			var gpu := distribution(_gpu_ms)
			out["gpu_ms"] = gpu
			out["render_cpu_ms"] = distribution(_render_cpu_ms)
			# Uncapped, the frame waits for the slower side: GPU time close to the frame time = GPU-bound.
			out["bound"] = "gpu" if gpu["p50"] >= 0.85 * frame["p50"] else "cpu"
		else:
			out["bound"] = "cpu (headless: no GPU measured)"
	return out


func _finish(reason: String) -> void:
	if _finishing:
		return
	_finishing = true
	_finish_reason = reason
	_write_result()
	var code := 1 if (_fail_on_error and logger.error_count() > 0) else 0
	print("[harness] finished reason=%s frames=%d game_time=%.2fs errors=%d exit=%d"
			% [reason, _frames, _game_time, logger.error_count(), code])
	get_tree().quit(code)


func _exit_tree() -> void:
	# Covers the game quitting by itself (get_tree().quit()) or being closed.
	if enabled and not _written:
		_finish_reason = _finish_reason if _finish_reason else "game_exit"
		_write_result()


func _write_result() -> void:
	if _written:
		return
	_written = true
	var real_s := (Time.get_ticks_msec() - _start_ticks) / 1000.0
	var logs := logger.snapshot()
	var result := {
		"harness_version": HARNESS_VERSION,
		"godot_version": Engine.get_version_info().string,
		"project": ProjectSettings.get_setting("application/config/name", ""),
		"scene": get_tree().current_scene.scene_file_path if get_tree().current_scene else "",
		"display": DisplayServer.get_name(),
		"os": OS.get_name(),
		"model": OS.get_model_name(),
		"window_size": to_json_safe(get_window().size) if is_inside_tree() else null,
		"reason": _finish_reason,
		"frames": _frames,
		"game_time": snappedf(_game_time, 0.001),
		"real_time": snappedf(real_s, 0.001),
		"perf": {
			"avg_fps": snappedf(_frames / real_s, 0.1) if real_s > 0.0 else 0.0,
			"worst_frame_ms": snappedf(_worst_frame_ms, 0.01),
			"fps_now": Performance.get_monitor(Performance.TIME_FPS),
			"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			"orphan_nodes": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
			"static_mem_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.01),
			"video_mem_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.01),
		}.merged(perf_stats()),
		"errors": logs.errors,
		"warnings": logs.warnings,
		"screenshots": _screenshots,
		"events": _events,
		"snapshots": _snapshots,
		"final_state": collect_state() if is_inside_tree() else {},
		"tree": dump_tree(get_tree().root, 0) if is_inside_tree() else {},
	}
	var f := FileAccess.open(out_dir.path_join("result.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(result, "  "))
		f.close()


# --- input playback ---------------------------------------------------------

func _load_input_script(path: String) -> void:
	var text := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(text)
	if data == null:
		push_error("[harness] cannot parse input script %s" % path)
		return
	var steps: Array = data.get("steps", []) if data is Dictionary else data
	for s in steps:
		if s is Dictionary:
			var step: Dictionary = s.duplicate()
			step["at"] = float(step.get("at", 0.0))
			step["done"] = false
			_steps.append(step)
	_steps.sort_custom(func(a, b): return a.at < b.at)
	print("[harness] loaded %d input steps from %s" % [_steps.size(), path])


func _play_input() -> void:
	for g in _gestures:
		_step_gesture(g)
	_gestures = _gestures.filter(func(g): return not g.done)
	for rel in _pending_releases:
		if not rel.done and _game_time >= rel.at:
			rel.done = true
			_apply_step(rel)
	for step in _steps:
		if step.done or _game_time < step.at:
			continue
		step.done = true
		_apply_step(step)


func _apply_step(step: Dictionary) -> void:
	var pressed: bool = step.get("pressed", true)
	var tap: bool = not step.has("pressed")  # no "pressed" key => press + auto release
	var hold: float = float(step.get("hold", 0.1))
	if step.has("action"):
		var ev := InputEventAction.new()
		ev.action = StringName(step.action)
		ev.pressed = pressed
		ev.strength = float(step.get("strength", 1.0)) if pressed else 0.0
		Input.parse_input_event(ev)
	elif step.has("key"):
		var ev := InputEventKey.new()
		var code := OS.find_keycode_from_string(str(step.key))
		if code == KEY_NONE:
			push_error("[harness] unknown key '%s' in input script" % step.key)
			return
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
	elif step.has("touch"):
		var ev := InputEventScreenTouch.new()
		ev.index = int(step.get("finger", 0))
		ev.position = _step_pos(step, step.touch)
		ev.pressed = pressed
		Input.parse_input_event(ev)
	elif step.has("swipe"):
		var pts: Array = step.swipe
		_gestures.append({"index": int(step.get("finger", 0)), "from": _step_pos(step, pts.slice(0, 2)),
				"to": _step_pos(step, pts.slice(2, 4)), "start": _game_time,
				"duration": maxf(float(step.get("duration", 0.3)), 0.001), "last": Vector2.INF, "done": false})
		_step_gesture(_gestures.back())  # touch down this frame, at "from"
		return
	elif step.has("click") or step.has("mouse"):
		var pos := _step_pos(step, step.get("click", step.get("mouse")))
		var motion := InputEventMouseMotion.new()
		motion.position = pos
		motion.global_position = pos
		Input.parse_input_event(motion)
		var ev := InputEventMouseButton.new()
		ev.button_index = int(step.get("button", MOUSE_BUTTON_LEFT))
		ev.position = pos
		ev.global_position = pos
		ev.pressed = pressed
		Input.parse_input_event(ev)
	elif step.has("shot"):
		screenshot(str(step.shot))
		return
	elif step.has("snapshot"):
		_snapshots.append(collect_state())
		return
	elif step.has("quit"):
		_finish("input_script_quit")
		return
	else:
		push_warning("[harness] unknown input step %s" % [step])
		return
	if tap and pressed:
		var rel := step.duplicate()
		rel["pressed"] = false
		rel["at"] = _game_time + hold
		rel["done"] = false
		_pending_releases.append(rel)


## Point of a click/touch/swipe step in window pixels; "rel": true means fractions of the window size.
func _step_pos(step: Dictionary, xy: Array) -> Vector2:
	var pos := Vector2(float(xy[0]), float(xy[1]))
	if step.get("rel", false):
		pos *= Vector2(get_window().size)
	return pos


## Swipe: touch down at "from", one drag event per frame towards "to", release after "duration".
func _step_gesture(g: Dictionary) -> void:
	var k := clampf((_game_time - g.start) / g.duration, 0.0, 1.0)
	var pos: Vector2 = g.from.lerp(g.to, k)
	if g.last == Vector2.INF:
		var down := InputEventScreenTouch.new()
		down.index = g.index
		down.position = pos
		down.pressed = true
		Input.parse_input_event(down)
	elif pos != g.last:
		var drag := InputEventScreenDrag.new()
		drag.index = g.index
		drag.position = pos
		drag.relative = pos - g.last
		drag.screen_relative = drag.relative
		var dt := maxf(get_process_delta_time(), 0.001)
		drag.velocity = drag.relative / dt
		drag.screen_velocity = drag.velocity
		Input.parse_input_event(drag)
	g.last = pos
	if k >= 1.0:
		var up := InputEventScreenTouch.new()
		up.index = g.index
		up.position = pos
		up.pressed = false
		Input.parse_input_event(up)
		g.done = true


## Args file written by gdh for Android runs (see the header). Debug builds only; deleted once read.
static func _read_args_file() -> Dictionary:
	const ARGS_FILE := "user://gdh_args.json"
	if not OS.is_debug_build() or not FileAccess.file_exists(ARGS_FILE):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(ARGS_FILE))
	DirAccess.remove_absolute(ARGS_FILE)
	if not data is Dictionary or not data.get("args") is Array:
		push_error("[harness] invalid %s" % ARGS_FILE)
		return {}
	return parse_user_args(PackedStringArray(data.args))


# --- helpers ----------------------------------------------------------------

func _parse_shots(spec: String) -> void:
	for raw in spec.split(",", false):
		var token := raw.strip_edges()
		if token.begins_with("f"):
			_shots.append({"at": -1.0, "frame": int(token.substr(1)), "name": "shot_f%s" % token.substr(1), "done": false})
		else:
			_shots.append({"at": float(token), "frame": -1, "name": "shot_%.2fs" % float(token), "done": false})


static func parse_user_args(args: PackedStringArray) -> Dictionary:
	var out := {}
	for a in args:
		if not a.begins_with("--"):
			continue
		var kv := a.substr(2).split("=", true, 1)
		out[kv[0]] = kv[1] if kv.size() > 1 else true
	return out


static func dump_tree(node: Node, depth: int, max_depth := 8) -> Dictionary:
	var d := {"name": str(node.name), "type": node.get_class()}
	var script: Script = node.get_script()
	if script:
		d["script"] = script.resource_path
	if node is Node3D:
		d["pos"] = to_json_safe(node.global_position) if node.is_inside_tree() else null
		d["visible"] = node.visible
	elif node is Node2D or node is Control:
		d["pos"] = to_json_safe(node.global_position)
		d["visible"] = node.visible
	if node is Label or node is Button:
		d["text"] = node.text
	if node.get_child_count() > 0:
		if depth >= max_depth:
			d["children_truncated"] = node.get_child_count()
		else:
			var kids := []
			for child in node.get_children():
				if kids.size() >= 64:
					d["children_truncated"] = node.get_child_count() - 64
					break
				kids.append(dump_tree(child, depth + 1, max_depth))
			d["children"] = kids
	return d


## Converts engine types (Vector3, Color, Node, ...) into JSON-friendly values.
static func to_json_safe(v: Variant) -> Variant:
	match typeof(v):
		TYPE_VECTOR2, TYPE_VECTOR2I:
			return [snappedf(v.x, 0.001), snappedf(v.y, 0.001)]
		TYPE_VECTOR3, TYPE_VECTOR3I:
			return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]
		TYPE_COLOR:
			return [v.r, v.g, v.b, v.a]
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				d[str(k)] = to_json_safe(v[k])
			return d
		TYPE_ARRAY:
			var a := []
			for item in v:
				a.append(to_json_safe(item))
			return a
		TYPE_OBJECT:
			if v == null:
				return null
			if v is Node:
				return str(v.get_path()) if v.is_inside_tree() else str(v.name)
			return str(v)
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING:
			return v
		_:
			return str(v)
