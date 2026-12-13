# Toon VFX by Francisco Cidade. Licensed for use in your own projects, see LICENSE.txt.
@tool
extends Node3D
const ToonVfx = preload("res://g3e/fcidade/toon_vfx_godot/addons/toon_vfx/toon_vfx.gd")  # g3e: no global class names
## Plays a toon effect made of GPUParticles3D children (and optional flash lights).
##
## Drop an effect scene into your level and it plays. Set a start delay on an emitter with the
## metadata "delay" (seconds). An OmniLight3D child with the metadata "flash" (seconds) fades out
## over that time; one with "flicker" (0..1) flickers while the effect loops.

## Emitted when a one-shot effect has finished playing.
signal finished

## Plays as soon as the effect enters the scene.
@export var autoplay := true
## Frees the node when a one-shot effect is done (the demo and spawners use this).
@export var free_when_done := false
## Multiplies the colors of every part of the effect. White keeps the original colors.
@export var tint := Color.WHITE:
	set(value):
		tint = value
		if is_inside_tree():
			_apply_tint()
## Playback speed of the whole effect.
@export_range(0.05, 4.0, 0.05) var speed := 1.0:
	set(value):
		speed = value
		if is_inside_tree():
			_apply_speed()
## Replays the effect in the editor.
@export_tool_button("Play", "Play") var play_action := play

var _emitters: Array[GPUParticles3D] = []
var _lights: Array[OmniLight3D] = []
var _base_speed := {}
var _base_energy := {}
var _base_light_color := {}
var _started := {}
var _time := 0.0
var _playing := false
var _done_sent := false


## End time of one emitter, in seconds at speed 1: delay, then the emission window, then the
## life of the last particle.
static func emitter_end_time(lifetime: float, explosiveness: float, delay: float,
		one_shot: bool) -> float:
	if not one_shot:
		return INF
	var window := lifetime * (1.0 - clampf(explosiveness, 0.0, 1.0))
	return maxf(delay, 0.0) + window + lifetime


## Length of the whole effect: the latest emitter end, divided by the speed. INF if anything loops.
static func total_duration(ends: Array[float], playback_speed: float) -> float:
	if playback_speed <= 0.0:
		return INF
	var longest := 0.0
	for end in ends:
		longest = maxf(longest, end)
	return longest / playback_speed


## Energy of a flash light t seconds after it fired.
static func flash_energy(base: float, t: float, flash_time: float) -> float:
	if flash_time <= 0.0 or t >= flash_time:
		return 0.0
	var k := 1.0 - maxf(t, 0.0) / flash_time
	return base * k * k


## Draws each effect once so the renderer compiles its shaders before the game needs them.
## On the Compatibility renderer (web) the first appearance of an effect compiles its shaders and
## can stall the game for a moment. Call this behind a loading screen, with `at` in view of the
## active camera: `await ToonVfx.warm_up(scenes, self, spawn_point)`.
static func warm_up(scenes: Array[PackedScene], parent: Node3D, at: Vector3,
		frames := 2) -> void:
	var spawned: Array[Node] = []
	for scene in scenes:
		var node := scene.instantiate()
		if node is ToonVfx:
			(node as ToonVfx).autoplay = false
		if node is Node3D:
			(node as Node3D).position = at
		parent.add_child(node)
		for emitter in node.find_children("*", "GPUParticles3D", true, false):
			(emitter as GPUParticles3D).emitting = true
		spawned.append(node)
	# A process frame comes after each drawn frame, so frames + 1 of them cover that many draws.
	var tree := parent.get_tree()
	for i in frames + 1:
		await tree.process_frame
	for node in spawned:
		node.queue_free()


func _ready() -> void:
	_collect()
	_apply_speed()
	_apply_tint()
	if autoplay:
		play()


## Starts (or restarts) the effect from the beginning.
func play() -> void:
	_ensure_collected()
	_time = 0.0
	_playing = true
	_done_sent = false
	_started.clear()
	for emitter in _emitters:
		emitter.emitting = false
	_step(0.0)


## Stops emitting; particles already alive finish their life.
func stop() -> void:
	_playing = false
	for emitter in _emitters:
		emitter.emitting = false


## True if any part keeps going until stop() is called.
func is_looping() -> bool:
	_ensure_collected()
	for emitter in _emitters:
		if not emitter.one_shot:
			return true
	return false


## Length of the effect in seconds at the current speed, INF if it loops.
func get_duration() -> float:
	_ensure_collected()
	var ends: Array[float] = []
	for emitter in _emitters:
		ends.append(emitter_end_time(emitter.lifetime, emitter.explosiveness, _delay_of(emitter),
				emitter.one_shot))
	for light in _lights:
		if light.has_meta(&"flash"):
			ends.append(float(light.get_meta(&"flash")))
	return total_duration(ends, speed)


func _process(delta: float) -> void:
	if _playing:
		_step(delta)


func _step(delta: float) -> void:
	_time += delta * speed
	for emitter in _emitters:
		if not _started.has(emitter) and _time >= _delay_of(emitter):
			_started[emitter] = true
			emitter.restart()
	for light in _lights:
		var base: float = _base_energy.get(light, light.light_energy)
		if light.has_meta(&"flash"):
			light.light_energy = flash_energy(base, _time, float(light.get_meta(&"flash")))
		elif light.has_meta(&"flicker"):
			var amount := float(light.get_meta(&"flicker"))
			var wave := sin(_time * 23.0) * 0.5 + sin(_time * 37.0 + 1.3) * 0.3 + sin(_time * 7.0) * 0.2
			light.light_energy = base * (1.0 + wave * amount)
	# _time runs in effect time, get_duration() in real seconds.
	if not _done_sent and not is_looping() and _time >= get_duration() * speed:
		_done_sent = true
		_playing = false
		finished.emit()
		if free_when_done and not Engine.is_editor_hint():
			queue_free()


func _ensure_collected() -> void:
	if _emitters.is_empty() and _lights.is_empty():
		_collect()


func _delay_of(node: Node) -> float:
	return float(node.get_meta(&"delay", 0.0))


func _collect() -> void:
	_emitters.clear()
	_lights.clear()
	for node in find_children("*", "GPUParticles3D", true, false):
		var emitter := node as GPUParticles3D
		_emitters.append(emitter)
		_base_speed[emitter] = emitter.speed_scale
	for node in find_children("*", "OmniLight3D", true, false):
		var light := node as OmniLight3D
		_lights.append(light)
		_base_energy[light] = light.light_energy
		_base_light_color[light] = light.light_color
		if light.has_meta(&"flash"):
			light.light_energy = 0.0


func _apply_speed() -> void:
	for emitter in _emitters:
		emitter.speed_scale = float(_base_speed.get(emitter, 1.0)) * speed


func _apply_tint() -> void:
	for node in find_children("*", "GeometryInstance3D", true, false):
		var geometry := node as GeometryInstance3D
		var material := geometry.material_override as ShaderMaterial
		if material == null:
			continue
		if tint != Color.WHITE and not material.resource_local_to_scene:
			material = material.duplicate()
			material.resource_local_to_scene = true
			geometry.material_override = material
		material.set_shader_parameter(&"tint", tint)
	for light in _lights:
		light.light_color = Color(_base_light_color.get(light, light.light_color)) * tint
