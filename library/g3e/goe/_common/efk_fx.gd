extends Node3D
## g3e source `goe` (GOE T682): ONE Effekseer effect, driven by the g3e driver in vendor mode (play / stop / finished /
## tint). The emitter is made at runtime through ClassDB, so the scene loads (and draws nothing) where the Effekseer
## GDExtension is missing. The effect's +X (its flight / shot axis) turns to this node's -Z when `turn` is on, the
## g3e stages' default facing; an invisible VisibleOnScreenNotifier3D of `extent` gives the stages the effect's bounds
## (an EffekseerEmitter3D reports none).

signal finished

@export var effect: Resource                 ## the .efkefc (an EffekseerEffect once imported)
@export var extent := Vector3(2, 2, 2)       ## metres: the bounds the stages frame and face by
@export var turn := true                     ## effect +X -> node -Z
@export var size := 1.0
@export var speed := 1.0:
	set(v):
		speed = v
		if _em != null:
			_em.set("speed", v)
@export var tint := Color(1, 1, 1, 1):
	set(v):
		tint = v
		if _em != null:
			_em.set("color", v)

var _em: Node3D = null


func _ready() -> void:
	var vis := VisibleOnScreenNotifier3D.new()
	vis.aabb = AABB(-extent * 0.5, extent)
	add_child(vis)
	if effect == null or not ClassDB.class_exists("EffekseerEmitter3D"):
		return
	_em = ClassDB.instantiate("EffekseerEmitter3D") as Node3D
	_em.set("autoplay", false)
	_em.set("effect", effect)
	_em.set("speed", speed)
	_em.set("color", tint)
	_em.basis = (Basis(Vector3.UP, PI * 0.5) if turn else Basis()) * Basis.from_scale(Vector3.ONE * size)
	add_child(_em)
	_em.connect("finished", _on_finished)


## One play from the start (a projectile emits until stop()).
func play() -> void:
	if _em != null:
		_em.call("stop")
		_em.call("play")


## Stop emitting; what is alive finishes (a projectile's trail), then `finished`.
func stop() -> void:
	if _em != null:
		_em.call("stop_root")


func _on_finished() -> void:
	finished.emit()
