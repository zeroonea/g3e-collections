extends "res://stages/stage.gd"
## Areas, runes, portals, fires: loop on the ground at one spot; Open / Close plays the effect's own start / end.

var fx: Node3D
var on := true


func build() -> void:
	capsule(Vector3(2.4, 0, -0.6))


func begin() -> void:
	on = true
	fx = spawn(self, Vector3(0, 0.02, 0), Vector3.ZERO, true)


func focus() -> Vector3:
	return Vector3(0, 0.6, 0)


func actions() -> Array:
	return [["Close" if on else "Open", func() -> void:
		on = not on
		if is_instance_valid(fx):
			if on:
				Driver.play(fx, true)
			else:
				Driver.stop(fx)]]
