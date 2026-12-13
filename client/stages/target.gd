extends "res://stages/stage.gd"
## Hits, impacts, explosions: played on a target dummy, again and again.

var next := 0.0


func build() -> void:
	capsule(Vector3.ZERO)


func begin() -> void:
	next = 0.0


func tick(_dt: float) -> void:
	if t >= next:
		spawn(self, Vector3(0, 1.1, 0.35), Vector3(0, 0, 1))
		next = t + duration() + 0.6
