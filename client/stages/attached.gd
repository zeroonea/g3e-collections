extends "res://stages/stage.gd"
## Auras, status effects, shields, casts: loop on a character that walks a circle (Walk / Stand).

var walker: Node3D
var walking := true
var angle := 0.0


func build() -> void:
	walker = Node3D.new()
	add_child(walker)
	capsule(Vector3.ZERO, Color(0.45, 0.55, 0.8), walker)


func begin() -> void:
	spawn(walker, Vector3(0, 1.0, 0), Vector3.ZERO, true)


func tick(dt: float) -> void:
	if walking:
		angle += dt * 0.6
	walker.position = Vector3(cos(angle) * 2.2, 0, sin(angle) * 2.2)
	walker.rotation.y = -angle


func focus() -> Vector3:
	return Vector3(0, 0.8, 0)


func view_distance() -> float:
	return 8.0


func actions() -> Array:
	return [["Stand" if walking else "Walk", func() -> void: walking = not walking]]
