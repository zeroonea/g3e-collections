extends Node
## Base class for harness tests. In res://tests/test_*.gd write:
##   extends "res://addons/agent_harness/test_case.gd"
##   func test_something() -> void:
##       var main := await spawn_scene("res://scenes/main.tscn")
##       await hold_action("move_right", 30)
##       assert_gt(main.get_node("Player").position.x, 1.0, "player moved")
## Every method named test_* runs (may be async). Override before_each()/after_each().
## Run with: python D:/game-harness/gdh/gdh.py test <game>

var _failures: Array[String] = []
var _spawned: Array[Node] = []


func before_each() -> void:
	pass


func after_each() -> void:
	pass


# --- assertions ---------------------------------------------------------------

func fail(msg: String) -> void:
	_fail(msg)


func assert_true(cond: bool, msg := "") -> void:
	if not cond:
		_fail("expected true" + _ctx(msg))


func assert_false(cond: bool, msg := "") -> void:
	if cond:
		_fail("expected false" + _ctx(msg))


func assert_eq(actual: Variant, expected: Variant, msg := "") -> void:
	if not _equal(actual, expected):
		_fail("expected %s == %s" % [_s(actual), _s(expected)] + _ctx(msg))


func assert_ne(actual: Variant, expected: Variant, msg := "") -> void:
	if _equal(actual, expected):
		_fail("expected %s != %s" % [_s(actual), _s(expected)] + _ctx(msg))


func assert_almost_eq(actual: Variant, expected: Variant, epsilon := 0.001, msg := "") -> void:
	var ok := false
	match typeof(actual):
		TYPE_FLOAT, TYPE_INT:
			ok = absf(float(actual) - float(expected)) <= epsilon
		TYPE_VECTOR2, TYPE_VECTOR3:
			ok = actual.distance_to(expected) <= epsilon
	if not ok:
		_fail("expected %s ~= %s (eps %s)" % [_s(actual), _s(expected), epsilon] + _ctx(msg))


func assert_gt(actual: Variant, bound: Variant, msg := "") -> void:
	if not actual > bound:
		_fail("expected %s > %s" % [_s(actual), _s(bound)] + _ctx(msg))


func assert_lt(actual: Variant, bound: Variant, msg := "") -> void:
	if not actual < bound:
		_fail("expected %s < %s" % [_s(actual), _s(bound)] + _ctx(msg))


func assert_null(value: Variant, msg := "") -> void:
	if value != null:
		_fail("expected null, got %s" % _s(value) + _ctx(msg))


func assert_not_null(value: Variant, msg := "") -> void:
	if value == null:
		_fail("expected non-null" + _ctx(msg))


func assert_has(container: Variant, value: Variant, msg := "") -> void:
	if not value in container:
		_fail("expected %s to contain %s" % [_s(container), _s(value)] + _ctx(msg))


# --- scene / time / input helpers -----------------------------------------------

## Instantiates a scene under the root (freed automatically after the test) and waits one frame
## so _ready() has run.
func spawn_scene(path: String) -> Node:
	var packed: PackedScene = load(path)
	if packed == null:
		_fail("cannot load scene " + path)
		return null
	var node := packed.instantiate()
	get_tree().root.add_child(node)
	get_tree().current_scene = node
	_spawned.append(node)
	await get_tree().process_frame
	return node


func wait_frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func wait_physics_frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func wait_seconds(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout


## Waits until predicate.call() is true, up to timeout seconds. Returns whether it became true.
func wait_until(predicate: Callable, timeout := 5.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout * 1000.0)
	while not predicate.call():
		if Time.get_ticks_msec() > deadline:
			return false
		await get_tree().physics_frame
	return true


func press_action(action: StringName, strength := 1.0) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	ev.strength = strength
	Input.parse_input_event(ev)


func release_action(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = false
	Input.parse_input_event(ev)


## Holds an input action for N physics frames, then releases it.
func hold_action(action: StringName, physics_frames: int) -> void:
	press_action(action)
	await wait_physics_frames(physics_frames)
	release_action(action)


func tap_key(keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	var up: InputEventKey = ev.duplicate()
	up.pressed = false
	Input.parse_input_event(up)


# --- runner hooks (used by test_runner.gd) -----------------------------------------

func _harness_reset() -> void:
	_failures.clear()


func _harness_cleanup() -> void:
	for action in InputMap.get_actions():
		if Input.is_action_pressed(action):
			Input.action_release(action)
	for node in _spawned:
		if is_instance_valid(node):
			node.queue_free()
	_spawned.clear()
	await get_tree().process_frame


func _fail(text: String) -> void:
	var where := ""
	for bt in Engine.capture_script_backtraces():
		for i in bt.get_frame_count():
			var file := bt.get_frame_file(i)
			if not file.ends_with("test_case.gd"):
				where = " (%s:%d)" % [file, bt.get_frame_line(i)]
				break
		if where:
			break
	_failures.append(text + where)


static func _ctx(msg: String) -> String:
	return "" if msg.is_empty() else " — " + msg


static func _s(v: Variant) -> String:
	var s := str(v)
	return s if s.length() < 120 else s.substr(0, 120) + "..."


static func _equal(a: Variant, b: Variant) -> bool:
	if typeof(a) in [TYPE_INT, TYPE_FLOAT] and typeof(b) in [TYPE_INT, TYPE_FLOAT]:
		return float(a) == float(b)
	return typeof(a) == typeof(b) and a == b
