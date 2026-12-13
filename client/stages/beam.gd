extends "res://stages/stage.gd"
## Beams and streams: from the caster's hand towards a target that moves; stretched to reach it (Stretch button).

const HAND := Vector3(-2.6, 1.2, 0)
var target: MeshInstance3D
var beam: Node3D
var stretch_on := true
var moving := true


func build() -> void:
	capsule(Vector3(-3.0, 0, 0), Color(0.45, 0.55, 0.8))
	target = capsule(Vector3(3.0, 0, 0))


func begin() -> void:
	beam = spawn(self, HAND, Vector3.RIGHT, true)


func tick(_dt: float) -> void:
	if moving:
		target.position.z = sin(t * 0.8) * 2.0
	if not is_instance_valid(beam):
		return
	var to := target.position + Vector3(0, 0.35, 0)
	var dir := to - HAND
	var k := dir.length() / length_along_axis() / fx_scale if stretch_on else 1.0
	place(beam, dir, k)
	# put the beam's near end (its bounds' start along the facing axis) at the hand, wherever its origin is
	var a := facing_axis()
	var start := minf(bounds.position.dot(a), bounds.end.dot(a))
	beam.position = HAND - dir.normalized() * start * fx_scale * k


func focus() -> Vector3:
	return Vector3(0, 1.0, 0)


func view_distance() -> float:
	return 9.0


func actions() -> Array:
	return [
		["Stretch %s" % ("on" if stretch_on else "off"), func() -> void: stretch_on = not stretch_on],
		["Target %s" % ("moving" if moving else "still"), func() -> void: moving = not moving],
	]
