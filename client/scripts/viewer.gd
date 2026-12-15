extends Node3D
## The viewer: a small lit world, an orbit camera (drag / pinch / wheel), the effect's STAGE (chosen by its kind)
## and one toolbar of controls that work for every effect. Top: what it is + its catalogue checks; right: live cost.

signal back

const STAGES := "res://stages/%s.gd"
const StageBase := preload("res://stages/stage.gd")
const SPEEDS := [0.25, 0.5, 1.0, 2.0]
const SCALES := [0.5, 1.0, 2.0]
const STRESS := [0, 10, 30]
const TINTS := [
	["original", {}],
	["red", {"primary_color": Color(1.0, 0.25, 0.15), "secondary_color": Color(1.0, 0.6, 0.2), "tertiary_color": Color(0.5, 0.05, 0.02)}],
	["blue", {"primary_color": Color(0.25, 0.55, 1.0), "secondary_color": Color(0.6, 0.85, 1.0), "tertiary_color": Color(0.05, 0.1, 0.5)}],
	["green", {"primary_color": Color(0.3, 1.0, 0.35), "secondary_color": Color(0.75, 1.0, 0.5), "tertiary_color": Color(0.05, 0.35, 0.1)}],
	["purple", {"primary_color": Color(0.7, 0.3, 1.0), "secondary_color": Color(1.0, 0.6, 1.0), "tertiary_color": Color(0.25, 0.05, 0.45)}],
]

var list: Array = []
var idx := 0
var stage: Node3D
var cam: Camera3D
var yaw := 0.5
var pitch := -0.35
var dist := 6.0
var focus_at := Vector3(0, 1, 0)
var speed_i := 2
var scale_i := 1
var stress_i := 0
var tint_i := 0
var light := false
var axis := 0
var paused := false
var ui: CanvasLayer
var title: Label
var info: Label
var perf: Label
var bar: HFlowContainer
var _touches := {}
var _pending := ""  # scene path loading on a worker thread
var _pinch := 0.0
# Cost button: this effect alone = frames with the effect playing minus frames of the bare scene
var _cost_phase := ""  # "" idle | "fx" | "base"
var _cost_skip := 0
var _cost_n := 0
var _cost_until := 0
var _cost_copies := 1
var _cost_dsum := 0.0
var _cost_psum := 0.0
var _cost_dmax := 0.0
var _cost_pmax := 0.0
var _fx_dpeak := 0.0
var _fx_ppeak := 0.0
var _fx_davg := 0.0
var _fx_pavg := 0.0
var _cost_text := ""


func _ready() -> void:
	_world()
	_ui()


func _world() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.11, 0.12, 0.15)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.56, 0.6)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.3, 0.33, 0.3)
	ground.material_override = gm
	add_child(ground)
	# 1 m grid marks so sizes read at a glance
	var marks := StandardMaterial3D.new()
	marks.albedo_color = Color(0.36, 0.4, 0.36)
	for i in range(-6, 7):
		for along in [true, false]:
			var m := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(12, 0.005, 0.02) if along else Vector3(0.02, 0.005, 12)
			m.mesh = b
			m.material_override = marks
			m.position = Vector3(0, 0.003, i) if along else Vector3(i, 0.003, 0)
			add_child(m)
	cam = Camera3D.new()
	cam.fov = 55
	add_child(cam)
	_place_cam()


func _ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	var top := VBoxContainer.new()
	top.position = Vector2(16, 10)
	ui.add_child(top)
	title = Label.new()
	title.add_theme_font_size_override("font_size", 26)
	top.add_child(title)
	info = Label.new()
	info.add_theme_color_override("font_color", Color(0.75, 0.78, 0.85))
	top.add_child(info)
	perf = Label.new()
	perf.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
	perf.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	perf.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui.add_child(perf)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui.add_child(panel)
	bar = HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", 8)
	bar.add_theme_constant_override("v_separation", 6)
	panel.add_child(bar)


## Shows list[i] (the browser's filtered list; Prev / Next walk it).
func show_list(l: Array, i: int) -> void:
	list = l
	idx = clampi(i, 0, maxi(l.size() - 1, 0))
	visible = true
	ui.visible = true
	_load()


func hide_viewer() -> void:
	_cost_phase = ""
	if stage:
		stage.queue_free()
		stage = null
	Engine.time_scale = 1.0
	visible = false
	ui.visible = false


func current() -> Dictionary:
	return list[idx] if idx < list.size() else {}


func _load() -> void:
	if stage:
		stage.queue_free()
		stage = null
	var e := current()
	if e.is_empty():
		return
	# scenes load on a worker thread; _process shows the progress and builds the stage when it is in
	_cost_phase = ""
	_cost_text = ""
	_pending = str(e["scene"])
	ResourceLoader.load_threaded_request(_pending)
	title.text = "%s   loading ..." % str(e["id"]).split(".", true, 1)[1]
	info.text = ""
	_buttons()


func _poll_load() -> void:
	var prog := []
	var st := ResourceLoader.load_threaded_get_status(_pending, prog)
	var e := current()
	if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		title.text = "%s   loading %d %%" % [str(e["id"]).split(".", true, 1)[1], int(float(prog[0]) * 100.0)]
		return
	var path := _pending
	_pending = ""
	if st != ResourceLoader.THREAD_LOAD_LOADED or path != str(e.get("scene", "")):
		title.text = "%s: scene failed to load" % e.get("id", "?")
		return
	_build(e, ResourceLoader.load_threaded_get(path) as PackedScene)


func _build(e: Dictionary, ps: PackedScene) -> void:
	var stage_name: String = G3EData.stage_of(e)
	var script: Script = load(STAGES % stage_name) if ResourceLoader.exists(STAGES % stage_name) else load(STAGES % "free")
	stage = Node3D.new()
	stage.set_script(script)
	stage.set("light", light)
	stage.set("fx_scale", SCALES[scale_i])
	stage.set("axis", axis)
	if "impact" in stage:
		var imp := _impact_for(e)
		if not imp.is_empty():
			stage.set("impact", load(str(imp["scene"])) as PackedScene)
			stage.set("impact_driver", imp.get("driver", {}))
	add_child(stage)
	stage.connect("camera_changed", _frame)
	if ps == null:
		title.text = "%s: scene failed to load" % e["id"]
		return
	stage.call("start", e, ps, TINTS[tint_i][1])
	# --actions=Path,Path,Distance presses stage buttons by label prefix, in order (automation / screenshots)
	for want in G3EData.arg("actions").split(",", false):
		for act in stage.call("actions"):
			if str(act[0]).begins_with(want):
				(act[1] as Callable).call()
				break
	if STRESS[stress_i] > 0:
		stage.call("stress", STRESS[stress_i])
	_frame()
	Engine.time_scale = 0.0 if paused else SPEEDS[speed_i]
	_texts()
	_buttons()
	var h := get_node_or_null("/root/AgentHarness")
	if h:
		h.event("g3e_show", {"id": e["id"], "stage": stage_name, "bounds": str(stage.get("bounds"))})
	if G3EData.arg("cost") != "":  # --cost=1: measure right away (automation)
		_cost_start()


func _frame() -> void:
	focus_at = stage.call("focus")
	dist = stage.call("view_distance")
	_place_cam()


## A burst to land projectiles on: same pack first, then a hit / impact of the same source, then any burst.
func _impact_for(e: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_score := -1
	for x in G3EData.effects:
		if x.get("kind") != "burst" or x.get("source") != e.get("source"):
			continue
		var score := 0
		if x.get("pack") == e.get("pack"):
			score += 2
		if str(x["id"]).contains("hit") or str(x["id"]).contains("impact"):
			score += 1
		if str(x.get("verify", {}).get("compat", "ok")) == "ok":
			score += 1
		if score > best_score:
			best = x
			best_score = score
	return best


func _texts() -> void:
	var e := current()
	title.text = "%s   (%d / %d)" % [str(e["id"]).split(".", true, 1)[1], idx + 1, list.size()]
	var v: Dictionary = e.get("verify", {})
	var bits := ["%s · stage %s" % [G3EData.kind_label(str(e.get("kind", "other"))), G3EData.stage_of(e)]]
	if not v.is_empty():
		bits.append("compat %s · %.1f draws/copy · %d tris/copy" % [v.get("compat", "?"), float(v.get("draws_per_fx", 0)),
			int(v.get("prims_per_fx", 0))])
	var d: Variant = e.get("duration")
	var timing := "%.1fs" % float(d) if d != null else ("loop" if e.get("loop", false) else "one shot")
	bits.append("%s · %d layers · %d lights" % [timing, int(e.get("layers", 0)),
		int(e.get("lights", 0))])
	info.text = "\n".join(bits)


func _buttons() -> void:
	for c in bar.get_children():
		c.queue_free()
	_btn("◀ List", func() -> void: back.emit())
	_btn("‹ Prev", func() -> void: _step(-1))
	_btn("Next ›", func() -> void: _step(1))
	if stage == null:  # still loading: only the way out
		return
	_btn("Replay", func() -> void: stage.call("restart"))
	_btn("Play" if paused else "Pause", func() -> void:
		paused = not paused
		Engine.time_scale = 0.0 if paused else SPEEDS[speed_i]
		_buttons())
	_btn("Speed ×%s" % SPEEDS[speed_i], func() -> void:
		speed_i = (speed_i + 1) % SPEEDS.size()
		if not paused:
			Engine.time_scale = SPEEDS[speed_i]
		_buttons())
	_btn("Size ×%s" % SCALES[scale_i], func() -> void:
		scale_i = (scale_i + 1) % SCALES.size()
		_load())
	_btn("Colour: %s" % TINTS[tint_i][0], func() -> void:
		tint_i = (tint_i + 1) % TINTS.size()
		_load())
	_btn("Light %s" % ("on" if light else "off"), func() -> void:
		light = not light
		_load())
	_btn("Facing %s" % StageBase.AXIS_NAMES[axis], func() -> void:
		axis = (axis + 1) % StageBase.AXES.size()
		_load())
	_btn("Stress ×%d" % STRESS[stress_i], func() -> void:
		stress_i = (stress_i + 1) % STRESS.size()
		_load())
	_btn("Cost", _cost_start)
	for a in stage.call("actions"):
		var act: Callable = a[1]
		_btn(str(a[0]), func() -> void:
			act.call()
			_buttons())


func _btn(text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	bar.add_child(b)


func _step(d: int) -> void:
	if list.is_empty():
		return
	idx = (idx + d + list.size()) % list.size()
	_load()


func _process(_dt: float) -> void:
	if not visible:
		return
	if _pending != "":
		_poll_load()
	if _cost_phase != "":
		_cost_step()
	perf.text = "%d fps\n%d draw calls\n%s tris\n(whole frame)" % [Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		_tris(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))]
	if _cost_phase != "":
		perf.text += "\nmeasuring (%s) ..." % ("effect" if _cost_phase == "fx" else "bare scene")
	elif _cost_text != "":
		perf.text += "\n" + _cost_text


func _tris(n: float) -> String:
	return String.humanize_size(int(n)).trim_suffix("B")


## Cost: the effect alone. Plays it (at real speed) and keeps the frame's peak / average, then stops it (stage process
## off, so nothing respawns) and averages the bare scene; the difference per copy is what the effect costs.
## Only what the camera sees is counted: keep the effect in view.
func _cost_start() -> void:
	if stage == null or _cost_phase != "":
		return
	_cost_text = ""
	_cost_copies = maxi(STRESS[stress_i], 1)
	Engine.time_scale = 1.0
	stage.call("restart")
	if STRESS[stress_i] > 0:
		stage.call("stress", STRESS[stress_i])
	_cost_phase = "fx"
	_cost_until = Time.get_ticks_msec() + int(clampf(float(stage.call("duration")), 1.0, 4.0) * 1000.0)
	_cost_reset()


func _cost_reset() -> void:
	_cost_skip = 3  # the monitors lag a frame behind a change
	_cost_n = 0
	_cost_dsum = 0.0
	_cost_psum = 0.0
	_cost_dmax = 0.0
	_cost_pmax = 0.0


func _cost_step() -> void:
	if _cost_skip > 0:
		_cost_skip -= 1
		return
	var d := float(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var p := float(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	_cost_n += 1
	_cost_dsum += d
	_cost_psum += p
	_cost_dmax = maxf(_cost_dmax, d)
	_cost_pmax = maxf(_cost_pmax, p)
	if _cost_phase == "fx":
		if Time.get_ticks_msec() < _cost_until:
			return
		_fx_dpeak = _cost_dmax
		_fx_ppeak = _cost_pmax
		_fx_davg = _cost_dsum / _cost_n
		_fx_pavg = _cost_psum / _cost_n
		stage.set_process(false)
		stage.call("clear_fx")
		_cost_phase = "base"
		_cost_reset()
	elif _cost_n >= 12:
		var bd := _cost_dsum / _cost_n
		var bp := _cost_psum / _cost_n
		var c := float(_cost_copies)
		_cost_text = "this effect only%s:\npeak +%.1f draws, +%s tris\navg +%.1f draws, +%s tris\n(bare scene %d draws)" % [
			" per copy (x%d)" % _cost_copies if _cost_copies > 1 else "",
			maxf(_fx_dpeak - bd, 0.0) / c, _tris(maxf(_fx_ppeak - bp, 0.0) / c),
			maxf(_fx_davg - bd, 0.0) / c, _tris(maxf(_fx_pavg - bp, 0.0) / c), int(bd)]
		_cost_phase = ""
		print("g3e cost: ", _cost_text.replace("\n", " | "))
		var h := get_node_or_null("/root/AgentHarness")
		if h:
			h.event("g3e_cost", {"id": current().get("id", ""), "text": _cost_text})
		stage.set_process(true)
		stage.call("restart")
		if STRESS[stress_i] > 0:
			stage.call("stress", STRESS[stress_i])
		Engine.time_scale = 0.0 if paused else SPEEDS[speed_i]


# ---- orbit camera ------------------------------------------------------------------------------------------------

func _place_cam() -> void:
	pitch = clampf(pitch, -1.4, -0.05)
	dist = clampf(dist, 1.5, 40.0)
	var off := Vector3(sin(yaw) * cos(pitch), -sin(pitch), cos(yaw) * cos(pitch)) * dist
	cam.position = focus_at + off
	cam.look_at(focus_at)


func _unhandled_input(ev: InputEvent) -> void:
	if not visible:
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_touches[ev.index] = ev.position
		else:
			_touches.erase(ev.index)
		_pinch = 0.0
	elif ev is InputEventScreenDrag:
		_touches[ev.index] = ev.position
		if _touches.size() >= 2:
			var p: Array = _touches.values()
			var d: float = (p[0] as Vector2).distance_to(p[1])
			if _pinch > 0.0:
				dist *= _pinch / d
				_place_cam()
			_pinch = d
	elif ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) and _touches.size() < 2:
		yaw -= ev.relative.x * 0.008
		pitch -= ev.relative.y * 0.006
		_place_cam()
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist *= 0.9
			_place_cam()
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist *= 1.1
			_place_cam()
