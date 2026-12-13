extends Node3D
## Shared player for every effect: restarts each particle layer and plays the
## sound (an AudioStreamRandomizer picks one of the variants and a pitch).
## Instance the scene and it plays once, then frees itself.
##
## Looping effects (auras, beams, projectiles, status effects) have particle layers with
## one_shot off. They keep going until you call stop(); then the last particles fade
## and the node frees itself. Sound nodes: "Loop" runs until stop() and fades out,
## "Stop" plays on stop(), any other sound plays on play().
## A layer with metadata/delay (seconds) starts that long after play() (a cast's release).
## Delays and fades run on this node's own tweens, so the effect pauses with the game
## (set its process_mode to Always to keep it playing behind a pause menu).
##
## Detail tiers are separate scenes that all use this script: <name>.tscn (Standard),
## <name>_high.tscn (High) and <name>_extra_high.tscn (Extra High). Spawn the one you want.
## The High and Extra High scenes also hold real lights, driven by metadata/light on the light:
## {"energy", "fade"} flashes on play() and fades out over `fade` seconds; {"energy", "flicker"}
## stays on until stop(), dipping by up to `flicker` (0..1) of its energy.

@export var play_on_ready := true
@export var auto_free := true

var _stopped := true  # stop() does nothing before the first play()
var _tweens: Array[Tween] = []  # delays and fades of the last play() and stop(), ended when a pooled effect plays again


func _ready() -> void:
	for child in get_children():
		if child is AudioStreamPlayer3D and child.name != &"Loop":
			child.max_polyphony = maxi(child.max_polyphony, 3)  # a pooled effect played again lets the last sound ring out
	if play_on_ready:
		play()


func play() -> void:
	_stopped = false  # a pooled effect (auto_free off) can play again after stop()
	_end_tweens()
	var longest := 0.0
	var loops := false
	for child in get_children():
		if child is GPUParticles3D or child is CPUParticles3D:
			var wait: float = child.get_meta(&"delay", 0.0)  # a layer that starts part-way through (a cast's release)
			if wait > 0.0:
				_after(wait, child.restart)
			else:
				child.restart()
			longest = maxf(longest, wait + child.lifetime)
			loops = loops or not child.one_shot
		elif child is Light3D:
			var wait: float = child.get_meta(&"delay", 0.0)
			if wait > 0.0:
				child.hide()  # dark until its delay (a pooled effect played again mid-flash too)
				_after(wait, _light.bind(child))
			else:
				_light(child)
		elif child is AudioStreamPlayer3D and child.name != &"Stop":
			if child.has_meta(&"db"):  # stop() faded this loop out
				child.volume_db = child.get_meta(&"db")
				child.remove_meta(&"db")
			child.play()
	if auto_free and not loops:
		_after(longest + 1.5, queue_free)


## Ends the effect: no new particles, the loop sound fades out, the "Stop" sound plays,
## and the node frees itself once the last particles are gone.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	_end_tweens()  # layers and flashes still waiting for their delay never start
	var longest := 0.0
	for child in get_children():
		if child is GPUParticles3D or child is CPUParticles3D:
			child.emitting = false
			longest = maxf(longest, child.lifetime)
		elif child is Light3D:
			var out := create_tween()
			out.tween_property(child, "light_energy", 0.0, 0.3)
			out.tween_callback(child.hide)
			_tweens.append(out)
		elif child is AudioStreamPlayer3D and child.name == &"Stop":
			child.play()
		elif child is AudioStreamPlayer3D and child.name == &"Loop":
			child.set_meta(&"db", child.volume_db)  # play() turns it back up
			var fade := create_tween()
			fade.tween_property(child, "volume_db", child.volume_db - 40.0, 0.25)
			fade.tween_callback(child.stop)
			_tweens.append(fade)
	if auto_free:
		_after(longest + 1.5, queue_free)


func _light(light: Light3D) -> void:
	var s: Dictionary = light.get_meta(&"light", {})
	var energy: float = s.get("energy", 1.0)
	light.show()
	var tween := create_tween()
	_tweens.append(tween)
	if s.has("fade"):  # a flash
		tween.tween_property(light, "light_energy", 0.0, s["fade"]).from(energy)
		tween.tween_callback(light.hide)  # an unlit light still costs a little to draw
	else:  # on until stop(), flickering: two sine waves that repeat every 2 s
		var dip: float = s.get("flicker", 0.0)
		tween.set_loops()
		tween.tween_method(func(a: float) -> void:
			light.light_energy = energy * (1.0 - dip * (0.5 + 0.5 * sin(a * 5.0) * sin(a * 13.0))), 0.0, TAU, 2.0)


func _after(seconds: float, callback: Callable) -> void:
	var tween := create_tween()
	tween.tween_callback(callback).set_delay(seconds)
	_tweens.append(tween)


func _end_tweens() -> void:
	for tween in _tweens:
		tween.kill()
	_tweens.clear()
