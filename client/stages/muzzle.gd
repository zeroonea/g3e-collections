extends "res://stages/stage.gd"
## Muzzle flashes: at the muzzle of a gun pointing +X, fired at a steady rate (Rate button).

const RATES := [0.12, 0.3, 0.8]
var rate := 1
var next := 0.0


func build() -> void:
	box(Vector3(0.9, 0.14, 0.14), Vector3(-0.45, 1.3, 0), Color(0.25, 0.27, 0.3))
	box(Vector3(0.2, 0.35, 0.12), Vector3(-0.75, 1.12, 0), Color(0.25, 0.27, 0.3))


func begin() -> void:
	next = 0.0


func tick(_dt: float) -> void:
	if t >= next:
		spawn(self, Vector3(0.02, 1.3, 0), Vector3.RIGHT)
		next = t + maxf(RATES[rate], 0.05)


func focus() -> Vector3:
	return Vector3(0, 1.3, 0)


func view_distance() -> float:
	return 3.0


func actions() -> Array:
	return [["Rate %.2fs" % RATES[rate], func() -> void: rate = (rate + 1) % RATES.size()]]
