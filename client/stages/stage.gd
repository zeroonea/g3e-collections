extends Node3D
## A STAGE shows one kind of effect the way a game uses it (props, motion, timing). kinds.json maps each kind to a
## stage; a stage only knows the effect through the g3e driver (play / stop / loop / bounds), never its vendor API.
## Subclasses override build() (props), begin() (first spawn) and tick() (motion, replays); actions() adds buttons.

signal camera_changed  # focus() / view_distance() changed (distance, path height)

const Driver := preload("res://runtime/g3e_driver.gd")
## Facing choices for the effect's "forward" (its axis that points along the motion / attack); 0 = auto.
const AXES := [Vector3.ZERO, Vector3.FORWARD, Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]
const AXIS_NAMES := ["auto", "-Z", "+Z", "+X", "-X", "+Y", "-Y"]

var entry: Dictionary = {}
var scene: PackedScene
var params: Dictionary = {}  # vendor params (primary_color ...), only those the effect has are set
var light := false
var fx_scale := 1.0
var axis := 0
var t := 0.0
var fxs: Array = []  # live effect instances [node, born_at, loop]
var bounds := AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE)  # effect's own bounds, measured on first spawn
var _measured := false
var _stress: Array = []


func start(e: Dictionary, ps: PackedScene, p: Dictionary) -> void:
	entry = e
	scene = ps
	params = p
	_measure()
	build()
	restart()


## Bounds from a hidden throw-away instance, before anything is placed.
func _measure() -> void:
	var fx := scene.instantiate() as Node3D
	Driver.prepare(fx, entry.get("driver", {}))
	fx.visible = false
	add_child(fx)
	bounds = Driver.local_aabb(fx)
	_measured = true
	fx.free()



func restart() -> void:
	clear_fx()
	t = 0.0
	begin()


## Props: override.
func build() -> void:
	pass


## First spawn(s): override.
func begin() -> void:
	pass


## Motion / replays each frame: override.
func tick(_dt: float) -> void:
	pass


## Extra buttons [[label, Callable]]: override.
func actions() -> Array:
	return []


## Where the camera looks and how far it stays.
func focus() -> Vector3:
	return Vector3(0, 1, 0)


func view_distance() -> float:
	return maxf(6.0, bounds.get_longest_axis_size() * fx_scale * 3.0)


func _process(dt: float) -> void:
	t += dt
	tick(dt)
	_reap()


## Seconds one play of the effect lasts (catalogue, else 1 s).
func duration() -> float:
	var d: Variant = entry.get("duration")
	return float(d) if d != null and float(d) > 0.0 else 1.0


func spawn(parent: Node3D, pos: Vector3, dir := Vector3.ZERO, loop := false, other: PackedScene = null,
		other_driver: Dictionary = {}) -> Node3D:
	var fx := (other if other else scene).instantiate() as Node3D
	Driver.prepare(fx, other_driver if other else entry.get("driver", {}))
	parent.add_child(fx)
	Driver.set_params(fx, params if other == null else {})
	fx.position = pos
	if not _measured and other == null:
		bounds = Driver.local_aabb(fx)
		_measured = true
	place(fx, dir)
	Driver.set_lights(fx, light)
	Driver.play(fx, loop)
	fxs.append([fx, t, loop])
	return fx


## Orient + scale: the effect's facing axis along `dir` (none = upright).
func place(fx: Node3D, dir: Vector3, stretch := 1.0) -> void:
	var b := Basis()
	var a := facing_axis()
	if dir.length() > 0.001:
		var d := dir.normalized()
		if a.dot(d) < -0.999:  # opposite: the arc is undefined, turn half way round a side axis
			b = Basis(Vector3.UP if absf(a.y) < 0.9 else Vector3.RIGHT, PI)
		else:
			b = Basis(Quaternion(a, d))
	var s := Vector3.ONE * fx_scale
	if stretch != 1.0:
		s += Vector3(absf(a.x), absf(a.y), absf(a.z)) * fx_scale * (stretch - 1.0)
	fx.basis = b * Basis.from_scale(s)


## The chosen axis, or auto = the longest horizontal side of the bounds (-Z when it is Z, +X when it is X).
func facing_axis() -> Vector3:
	if axis > 0:
		return AXES[axis]
	return Vector3.RIGHT if bounds.size.x > bounds.size.z * 1.2 else Vector3.FORWARD


## Length of the effect along its facing axis (for stretching beams).
func length_along_axis() -> float:
	var a := facing_axis()
	return maxf(0.05, absf(bounds.size.dot(a)))


func clear_fx() -> void:
	for f in fxs:
		if is_instance_valid(f[0]):
			f[0].queue_free()
	fxs.clear()
	for n in _stress:
		if is_instance_valid(n):
			n.queue_free()
	_stress.clear()


## One-shot effects are freed a while after they end.
func _reap() -> void:
	var keep := maxf(duration() * 2.0, 3.0)
	for i in range(fxs.size() - 1, -1, -1):
		var f: Array = fxs[i]
		if not is_instance_valid(f[0]):
			fxs.remove_at(i)
		elif not f[2] and t - float(f[1]) > keep:
			f[0].queue_free()
			fxs.remove_at(i)


func stop_fx(fx: Node3D) -> void:
	if is_instance_valid(fx):
		Driver.stop(fx)


## Stress: n extra looping copies in a grid behind the stage (cost check: draw calls / fps).
func stress(n: int) -> void:
	for x in _stress:
		if is_instance_valid(x):
			x.queue_free()
	_stress.clear()
	var step := maxf(1.6, bounds.get_longest_axis_size() * fx_scale * 1.2)
	var cols := int(ceil(sqrt(float(n))))
	for i in n:
		var holder := Node3D.new()
		add_child(holder)
		holder.position = Vector3((i % cols - (cols - 1) / 2.0) * step, 1.0, -3.0 - float(i / cols) * step)
		var fx := scene.instantiate() as Node3D
		Driver.prepare(fx, entry.get("driver", {}))
		holder.add_child(fx)
		Driver.set_params(fx, params)
		place(fx, Vector3.ZERO)
		Driver.set_lights(fx, light)
		Driver.play(fx, true)
		_stress.append(holder)


# ---- props -------------------------------------------------------------------------------------------------------

func capsule(pos: Vector3, color := Color(0.78, 0.62, 0.5), parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = 0.3
	c.height = 1.7
	m.mesh = c
	m.material_override = _mat(color)
	m.position = pos + Vector3(0, 0.85, 0)
	(parent if parent else self).add_child(m)
	return m


func box(size: Vector3, pos: Vector3, color: Color, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = _mat(color)
	m.position = pos
	(parent if parent else self).add_child(m)
	return m


func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	return mat
