extends "res://stages/stage.gd"
## Slashes, swings, claws: played at an attacker facing a dummy, again and again.

var next := 0.0


func build() -> void:
	capsule(Vector3(-0.9, 0, 0), Color(0.45, 0.55, 0.8))
	capsule(Vector3(1.0, 0, 0))


func begin() -> void:
	next = 0.0


func tick(_dt: float) -> void:
	if t >= next:
		spawn(self, Vector3(0.05, 1.1, 0), Vector3.RIGHT)
		next = t + maxf(duration(), 0.4) + 0.5


func view_distance() -> float:
	return 5.0
