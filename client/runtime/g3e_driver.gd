extends RefCounted
## g3e effect driver: ONE API over every normalized effect, whatever its vendor script.
## Duck-typed on what the scene has (no code per pack):
##   loop emitters   = a root with `emitting` + open() / close()  (binbun VFXEmitterBB)
##   everything else = restart every GPUParticles3D / CPUParticles3D and play the AnimationPlayer
##                     "oneshot" or "main" once (binbun VFXController / VFXControllerBB, scriptless scenes).
## Vendor play() is never called: several vendor play() loops forever at runtime (one_shot is editor-only there).
## g3e defaults: shadows are baked off by normalize; lights are OFF unless set_lights(fx, true).


## Call after instantiate(), before add_child(): stops vendor autoplay loops.
static func prepare(fx: Node) -> void:
	if "autoplay" in fx:
		fx.set("autoplay", false)


static func is_loop(fx: Node) -> bool:
	if not ("emitting" in fx and fx.has_method("open") and fx.has_method("close")):
		return false
	var ap := anim(fx)  # some emitters have no open / close clips: then they play like everything else
	return ap != null and ap.has_animation("open")


## Vendor params that exist on the effect (primary_color, secondary_color, speed_scale, ...).
static func set_params(fx: Node, params: Dictionary) -> void:
	for k in params:
		if k in fx:
			fx.set(k, params[k])


## loop = keep a one-shot effect going (replays its clip when it ends), e.g. a projectile while it flies.
static func play(fx: Node, loop := false) -> void:
	if is_loop(fx):
		fx.set("emitting", true)
		return
	fx.set_meta("g3e_loop", loop)
	_once(fx)
	var ap := anim(fx)
	if ap and loop and not fx.has_meta("g3e_loop_hooked"):
		fx.set_meta("g3e_loop_hooked", true)
		ap.animation_finished.connect(func(_clip: StringName) -> void:
			if is_instance_valid(fx) and fx.get_meta("g3e_loop", false):
				_once(fx))


static func _once(fx: Node) -> void:
	for p in particles(fx):
		p.emitting = true
		p.restart()
	var ap := anim(fx)
	if ap:
		var clip := "oneshot" if ap.has_animation("oneshot") else ("main" if ap.has_animation("main") else "")
		if clip != "":
			ap.play(clip)
			ap.seek(0.0, true)


static func stop(fx: Node) -> void:
	fx.set_meta("g3e_loop", false)
	if is_loop(fx) and anim(fx).has_animation("close"):  # emitting = false plays the vendor's "close" clip
		fx.set("emitting", false)
		return
	for p in particles(fx):
		p.emitting = false
	var ap := anim(fx)
	if ap:
		ap.stop()


## Seconds one play lasts (the oneshot / main clip), 0 = unknown / loop.
static func duration(fx: Node) -> float:
	if is_loop(fx):
		return 0.0
	var ap := anim(fx)
	if ap:
		for clip in ["oneshot", "main"]:
			if ap.has_animation(clip):
				return ap.get_animation(clip).length
	return 0.0


static func set_lights(fx: Node, on: bool) -> void:
	for n in descendants(fx):
		if n is Light3D:
			n.visible = on


static func set_shadows(fx: Node, on: bool) -> void:
	for n in descendants(fx):
		if n is GeometryInstance3D:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Bounds of everything the effect draws, in the effect's own space (particles: their visibility_aabb).
static func local_aabb(fx: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var inv := fx.global_transform.affine_inverse()
	for n in descendants(fx):
		if n is VisualInstance3D and not (n is Light3D):
			var b: AABB = (inv * n.global_transform) * (n as VisualInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
	return box


static func anim(fx: Node) -> AnimationPlayer:
	var ap := fx.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if ap:
		return ap
	for n in fx.get_children():
		if n is AnimationPlayer:
			return n
	return null


static func particles(fx: Node) -> Array:
	var out: Array = []
	for n in descendants(fx):
		if n is GPUParticles3D or n is CPUParticles3D:
			out.append(n)
	return out


static func descendants(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		out.append(c)
		out.append_array(descendants(c))
	return out
