extends "res://stages/stage.gd"
## Projectiles and trails: fly from a caster to a target (looping while they fly), optionally with an impact.

const FROM := Vector3(-4, 1.2, 0)
const TO := Vector3(4, 1.2, 0)
const SPEEDS := [3.0, 7.0, 14.0]
var speed := 1
var impact: PackedScene  # set by the viewer: a burst effect of the same pack / source, or null
var use_impact := true
var shot: Node3D
var wait := 0.0


func build() -> void:
	capsule(Vector3(-4.5, 0, 0), Color(0.45, 0.55, 0.8))
	capsule(Vector3(4.4, 0, 0))


func begin() -> void:
	_fire()


func _fire() -> void:
	shot = spawn(self, FROM, TO - FROM, true)


func tick(dt: float) -> void:
	if wait > 0.0:
		wait -= dt
		if wait <= 0.0:
			_fire()
		return
	if not is_instance_valid(shot):
		return
	shot.position = shot.position.move_toward(TO, SPEEDS[speed] * dt)
	if shot.position.distance_to(TO) < 0.01:
		stop_fx(shot)
		shot.queue_free()
		if use_impact and impact:
			spawn(self, TO + Vector3(0.3, 0, 0), FROM - TO, false, impact)
		wait = 0.6


func focus() -> Vector3:
	return Vector3(0, 1.0, 0)


func view_distance() -> float:
	return 10.0


func actions() -> Array:
	return [
		["Speed %.0f m/s" % SPEEDS[speed], func() -> void: speed = (speed + 1) % SPEEDS.size()],
		["Impact %s" % ("on" if use_impact and impact else "off"), func() -> void: use_impact = not use_impact],
	]
