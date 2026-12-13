extends "res://stages/stage.gd"
## Hits, impacts, explosions: played on a target dummy, again and again. The catalogue's `place` (kinds.json
## placement rules) says ground (strikes, spikes, ground blasts: in front of it on the floor) or hit (at the hit point);
## the Height button overrides it.

const HEIGHTS := ["auto", "ground", "hit point"]
var height := 0
var next := 0.0


func build() -> void:
	capsule(Vector3.ZERO)


func begin() -> void:
	next = 0.0


func _on_ground() -> bool:
	return height == 1 or (height == 0 and str(entry.get("place", "hit")) == "ground")


func tick(_dt: float) -> void:
	if t >= next:
		if _on_ground():
			spawn(self, Vector3(0, 0.02, 0.6))
		else:
			spawn(self, Vector3(0, 1.1, 0.35), Vector3(0, 0, 1))
		next = t + duration() + 0.6


func actions() -> Array:
	return [["Height: %s%s" % [HEIGHTS[height], (" (%s)" % entry.get("place", "hit")) if height == 0 else ""],
		func() -> void:
			height = (height + 1) % HEIGHTS.size()
			restart()]]
