extends "res://stages/stage.gd"
## Loot / pickups: loop on an item lying on the ground (bobbing chest).

var item: Node3D


func build() -> void:
	item = Node3D.new()
	add_child(item)
	box(Vector3(0.5, 0.35, 0.35), Vector3(0, 0.18, 0), Color(0.6, 0.42, 0.2), item)


func begin() -> void:
	spawn(item, Vector3.ZERO, Vector3.ZERO, true)


func tick(_dt: float) -> void:
	item.position.y = 0.05 + sin(t * 2.0) * 0.05
	item.rotation.y = t * 0.5


func focus() -> Vector3:
	return Vector3(0, 0.5, 0)


func view_distance() -> float:
	return 4.0
