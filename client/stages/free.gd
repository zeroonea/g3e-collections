extends "res://stages/stage.gd"
## Anything no rule placed: centred, looping; orbit the camera around it.


func begin() -> void:
	spawn(self, Vector3(0, 1.0, 0), Vector3.ZERO, true)
