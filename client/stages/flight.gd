extends "res://stages/stage.gd"
## Projectiles and trails: fly from a caster to a target (looping while they fly), straight or along an arc
## (a lobbed shot), at a chosen distance, optionally ending in an impact.

const SPEEDS := [3.0, 7.0, 14.0, 25.0]
const DISTANCES := [4.0, 8.0, 14.0, 20.0]
const PATHS := ["straight", "arc", "high arc"]
const ARC := [0.0, 0.25, 0.5]  # apex height as a fraction of the distance
var speed := 1
var distance := 1
var path := 0
var impact: PackedScene  # set by the viewer: a burst of the same pack / source, or null
var impact_driver: Dictionary = {}
var use_impact := true
var shot: Node3D
var wait := 0.0
var u := 0.0  # 0..1 along the path
var caster: MeshInstance3D
var target: MeshInstance3D


func build() -> void:
	caster = capsule(Vector3.ZERO, Color(0.45, 0.55, 0.8))
	target = capsule(Vector3.ZERO)
	_layout()


func _layout() -> void:
	var d: float = DISTANCES[distance]
	caster.position = Vector3(-d / 2.0 - 0.5, 0.85, 0)
	target.position = Vector3(d / 2.0 + 0.4, 0.85, 0)


func _from() -> Vector3:
	return Vector3(-DISTANCES[distance] / 2.0, 1.2, 0)


func _to() -> Vector3:
	return Vector3(DISTANCES[distance] / 2.0, 1.2, 0)


## Point on the path at u (0..1): a straight line plus a parabola of the chosen height.
func _at(v: float) -> Vector3:
	var p := _from().lerp(_to(), v)
	p.y += 4.0 * ARC[path] * DISTANCES[distance] * v * (1.0 - v)
	return p


func begin() -> void:
	_fire()


func _fire() -> void:
	u = 0.0
	shot = spawn(self, _from(), _at(0.02) - _from(), true)


func tick(dt: float) -> void:
	if wait > 0.0:
		wait -= dt
		if wait <= 0.0:
			_fire()
		return
	if not is_instance_valid(shot):
		return
	# arc length grows with the apex: keep the speed along the path roughly constant
	var length: float = DISTANCES[distance] * (1.0 + 1.6 * ARC[path] * ARC[path] * 4.0)
	u = minf(1.0, u + SPEEDS[speed] * dt / length)
	var p := _at(u)
	var ahead: Vector3 = _at(minf(u + 0.01, 1.0)) - p if u < 1.0 else p - _at(u - 0.01)
	shot.position = p
	place(shot, ahead)
	if u >= 1.0:
		stop_fx(shot)
		shot.queue_free()
		if use_impact and impact:
			spawn(self, _to() + Vector3(0.3, 0, 0), _from() - _to(), false, impact, impact_driver)
		wait = 0.6


func focus() -> Vector3:
	return Vector3(0, 1.0 + ARC[path] * DISTANCES[distance] * 0.5, 0)


func view_distance() -> float:
	return maxf(8.0, DISTANCES[distance] * 1.25)


func actions() -> Array:
	return [
		["Path: %s" % PATHS[path], func() -> void:
			path = (path + 1) % PATHS.size()
			_relaunch()],
		["Distance %.0f m" % DISTANCES[distance], func() -> void:
			distance = (distance + 1) % DISTANCES.size()
			_layout()
			_relaunch()],
		["Speed %.0f m/s" % SPEEDS[speed], func() -> void: speed = (speed + 1) % SPEEDS.size()],
		["Impact %s" % ("on" if use_impact and impact else "off"), func() -> void: use_impact = not use_impact],
	]


func _relaunch() -> void:
	if is_instance_valid(shot):
		shot.queue_free()
	wait = 0.0
	_fire()
	camera_changed.emit()
