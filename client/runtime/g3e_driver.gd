extends RefCounted
## g3e effect driver: ONE API over every normalized effect, whatever its vendor script.
## Two modes, chosen per SOURCE by its catalogue's `driver` block (normalize copies it from
## godot-3d-effects/patches/<source>.json; pass it to prepare()):
##   generic (default) = duck-typed, the vendor's play() is never called (binbun's v1 play() loops forever at runtime):
##     loop emitters   = a root with `emitting` + open() / close() clips (binbun VFXEmitterBB)
##     everything else = restart every GPUParticles3D / CPUParticles3D and play the AnimationPlayer
##                       "oneshot" or "main" once
##   vendor = the source's own methods are safe: `prepare` {property: value} set before add_child (no autoplay /
##     auto free), `play` / `stop` method names, optional `finished_signal`, optional `tint` property.
## g3e defaults: shadows are baked off by normalize; lights are OFF unless set_lights(fx, true).


## Call after instantiate(), before add_child(). cfg = the catalogue's `driver` block ({} = generic).
static func prepare(fx: Node, cfg: Dictionary = {}) -> void:
	fx.set_meta("g3e_driver", cfg)
	if _vendor(fx):
		var props: Dictionary = cfg.get("prepare", {})
		for k in props:
			if k in fx:
				fx.set(k, props[k])
	elif "autoplay" in fx:
		fx.set("autoplay", false)


static func _vendor(fx: Node) -> bool:
	var cfg: Dictionary = fx.get_meta("g3e_driver", {})
	return str(cfg.get("mode", "generic")) == "vendor"


static func is_loop(fx: Node) -> bool:
	if _vendor(fx):
		for p in particles(fx):
			if not p.one_shot:
				return true
		return false
	if not ("emitting" in fx and fx.has_method("open") and fx.has_method("close")):
		return false
	var ap := anim(fx)  # some emitters have no open / close clips: then they play like everything else
	return ap != null and ap.has_animation("open")


## Vendor params that exist on the effect (primary_color, secondary_color, speed_scale, ...). A `tint` colour goes to
## the property the source names (vendor cfg `tint`) when the effect has no primary_color.
static func set_params(fx: Node, params: Dictionary) -> void:
	var cfg: Dictionary = fx.get_meta("g3e_driver", {})
	for k in params:
		if k in fx:
			fx.set(k, params[k])
	var tint_prop := str(cfg.get("tint", ""))
	if tint_prop != "" and tint_prop in fx and params.has("primary_color"):
		fx.set(tint_prop, params["primary_color"])


## loop = keep a one-shot effect going (replays when it ends), e.g. a projectile while it flies.
static func play(fx: Node, loop := false) -> void:
	fx.set_meta("g3e_loop", loop)
	if not _vendor(fx) and is_loop(fx):
		fx.set("emitting", true)
		return
	_once(fx)
	if loop and not is_loop(fx) and not fx.has_meta("g3e_loop_hooked"):
		fx.set_meta("g3e_loop_hooked", true)
		var again := func(_a: Variant = null) -> void:
			if is_instance_valid(fx) and fx.get_meta("g3e_loop", false):
				_once(fx)
		var cfg: Dictionary = fx.get_meta("g3e_driver", {})
		var sig := str(cfg.get("finished_signal", ""))
		var ap := anim(fx)
		if _vendor(fx) and sig != "" and fx.has_signal(sig):
			fx.connect(sig, again)
		elif not _vendor(fx) and ap:
			ap.animation_finished.connect(again)
		else:  # nothing says when it ends: replay after its estimated length
			var t := Timer.new()
			t.wait_time = estimate_duration(fx) + 0.3
			t.autostart = true
			t.timeout.connect(again)
			fx.add_child(t)


static func _once(fx: Node) -> void:
	if _vendor(fx):
		var cfg: Dictionary = fx.get_meta("g3e_driver", {})
		var m := str(cfg.get("play", "play"))
		if fx.has_method(m):
			fx.call(m)
		return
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
	if _vendor(fx):
		var cfg: Dictionary = fx.get_meta("g3e_driver", {})
		var m := str(cfg.get("stop", ""))
		if m != "" and fx.has_method(m):
			fx.call(m)
		else:
			for p in particles(fx):
				p.emitting = false
		return
	if is_loop(fx) and anim(fx).has_animation("close"):  # emitting = false plays the vendor's "close" clip
		fx.set("emitting", false)
		return
	for p in particles(fx):
		p.emitting = false
	var ap := anim(fx)
	if ap:
		ap.stop()


## Seconds one play lasts (the oneshot / main clip, else the particles' own timing), 0 = loop.
static func duration(fx: Node) -> float:
	if is_loop(fx):
		return 0.0
	var ap := anim(fx)
	if ap and not _vendor(fx):
		for clip in ["oneshot", "main"]:
			if ap.has_animation(clip):
				return ap.get_animation(clip).length
	return estimate_duration(fx)


## Longest particle layer: its start delay (metadata "delay") + lifetime, scaled by its speed.
static func estimate_duration(fx: Node) -> float:
	var longest := 0.5
	for p in particles(fx):
		var spd: float = maxf(float(p.speed_scale), 0.01)
		longest = maxf(longest, (float(p.get_meta("delay", 0.0)) + float(p.lifetime)) / spd)
	return longest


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
