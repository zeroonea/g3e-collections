@tool
extends "res://g3e/binbun3d/_common/assets/BinbunVFX_Vol2/shared/script/VFXEmitterBB.gd"
const VFXOmniLightBB = preload("res://g3e/binbun3d/_common/assets/BinbunVFX_Vol2/shared/script/VFXOmniLightBB.gd")  # g3e: no global class names
## World width of one rune cell on the rune ring, in meters. Used to keep the rune count matching the ring circumference
const RUNE_CELL_WIDTH : float = TAU * 1.4 / 24.0


var light : VFXOmniLightBB:
	get():
		if light:
			return light

		var result = get_node_or_null("VFXOmniLightBB")

		if !Engine.is_editor_hint():
			light = result

		return result

var audio_stream_player : AudioStreamPlayer3D:
	get():
		if audio_stream_player:
			return audio_stream_player

		var result = get_node_or_null("AudioStreamPlayer3D")

		if !Engine.is_editor_hint():
			audio_stream_player = result

		return result

var polygon : MeshInstance3D:
	get():
		if polygon:
			return polygon

		var result = get_node_or_null("Polygon")

		if !Engine.is_editor_hint():
			polygon = result

		return result

var pillar : MeshInstance3D:
	get():
		if pillar:
			return pillar

		var result = get_node_or_null("Pillar")

		if !Engine.is_editor_hint():
			pillar = result

		return result

var rune_ring : MeshInstance3D:
	get():
		if rune_ring:
			return rune_ring

		var result = get_node_or_null("RuneRing")

		if !Engine.is_editor_hint():
			rune_ring = result

		return result




## Light settings are set before the light node exists when the scene loads, so they are applied again here
func _ready() -> void:
	if light:
		light.light_color = light_color
		light.vfx_light_energy = light_energy
		light.vfx_indirect_energy = light_indirect_energy
		light.vfx_volumetric_fog_energy = light_volumetric_fog_energy


@export_group("Color")

## Main color of this effect
@export var primary_color : Color:
	set(v):
		primary_color = v
		_set_shader_param("primary_color", primary_color)

## Secondary color of this effect. Essentially the color that [code]primary_color[/code] fades into.
@export var secondary_color : Color:
	set(v):
		secondary_color = v
		_set_shader_param("secondary_color", secondary_color)

## Tertiary color. Usually the darkest color
@export var tertiary_color : Color:
	set(v):
		tertiary_color = v
		_set_shader_param("tertiary_color", tertiary_color)

@export var emission : float = 2.0:
	set(v):
		emission = v
		_set_shader_param("emission", emission)



@export_group("Light")

## Color of the emitted light of this effect
@export var light_color : Color:
	set(v):
		light_color = v
		if light: light.light_color = light_color

## Multiplier for the strength of the light
@export var light_energy : float = 5.0:
	set(v):
		light_energy = v
		if light: light.vfx_light_energy = light_energy

## Secondary multiplier for light_energy regarding indirect light
@export var light_indirect_energy : float = 1.0:
	set(v):
		light_indirect_energy = v
		if light: light.vfx_indirect_energy = light_indirect_energy

## Secondary multiplier for light_energy in volumetric fog
@export var light_volumetric_fog_energy : float = 1.0:
	set(v):
		light_volumetric_fog_energy = v
		if light: light.vfx_volumetric_fog_energy = light_volumetric_fog_energy





@export_group("Shape")

## Outer radius of the effect in meters. Sets the size of the polygon
@export var outer_radius : float = 2.0:
	set(v):
		outer_radius = v
		_update_radii()

## Inner radius of the effect in meters. Sets the inner ring of the polygon and the radius of the pillar
@export var inner_radius : float = 0.6:
	set(v):
		inner_radius = v
		_update_radii()

## Scales the meshes to the radii and sets effect_scale so that pixels stay the same size in world space.
## The rune ring sits halfway between the inner and outer radius
func _update_radii() -> void:
	if polygon:
		polygon.scale = Vector3(outer_radius * 2.0, 1.0, outer_radius * 2.0)

		var mat := polygon.material_override as ShaderMaterial
		mat.set_shader_parameter("effect_scale", Vector2(outer_radius * 2.0, outer_radius * 2.0))
		mat.set_shader_parameter("ring2_radius", inner_radius / outer_radius)

	if pillar:
		pillar.scale = Vector3(inner_radius, 1.0, inner_radius)

		var mat := pillar.material_override as ShaderMaterial
		var es : Vector2 = mat.get_shader_parameter("effect_scale")
		mat.set_shader_parameter("effect_scale", Vector2(TAU * inner_radius, es.y))

	if rune_ring:
		var ring_radius : float = (outer_radius + inner_radius) / 2.0
		rune_ring.scale = Vector3(ring_radius, 1.0, ring_radius)

		var mat := rune_ring.material_override as ShaderMaterial
		var es : Vector2 = mat.get_shader_parameter("effect_scale")
		mat.set_shader_parameter("effect_scale", Vector2(TAU * ring_radius, es.y))

		var grid : Vector2i = mat.get_shader_parameter("rune_grid")
		mat.set_shader_parameter("rune_grid", Vector2i(maxi(1, roundi(TAU * ring_radius / RUNE_CELL_WIDTH)), grid.y))

## Noise texture used in all the components of the effect
@export var noise_texture : Texture2D:
	set(v):
		noise_texture = v
		_set_shader_param("noise_texture", noise_texture)

## Multiplier used to scale the noise texture
@export var noise_scale : Vector2 = Vector2(1.0, 1.0):
	set(v):
		noise_scale = v
		_set_shader_param("noise_scale", noise_scale)

## Scroll direction and speed of the noise
@export var noise_scroll : Vector2 = Vector2(0.0, 0.5):
	set(v):
		noise_scroll = v
		_set_shader_param("noise_scroll", noise_scroll)

## Exponent used on the noise texture
@export_exp_easing("inout") var noise_shape : float = 1.0:
	set(v):
		noise_shape = v
		_set_shader_param("noise_shape", noise_shape)





@export_group("Star")

## Number of lines in the polygon star
@export var star_points : int = 8:
	set(v):
		star_points = v
		_set_shader_param("star_points", star_points)

## How many points each star line skips. 1 makes a plain polygon
@export var star_skip : float = 2.0:
	set(v):
		star_skip = v
		_set_shader_param("star_skip", star_skip)

## Radius of the star relative to the polygon
@export var star_radius : float = 0.8:
	set(v):
		star_radius = v
		_set_shader_param("star_radius", star_radius)

## Rotation speed of the star
@export var star_scroll : float = 0.4:
	set(v):
		star_scroll = v
		_set_shader_param("star_scroll", star_scroll)





@export_group("Wave")

## Frequency of the rune ring wave on each axis
@export var wave_frequency : Vector3 = Vector3(4.0, 3.0, 3.0):
	set(v):
		wave_frequency = v
		_set_shader_param("wave_frequency", wave_frequency)

## Strength of the rune ring wave on each axis
@export var wave_strength : Vector3 = Vector3(0.1, 0.1, 0.1):
	set(v):
		wave_strength = v
		_set_shader_param("wave_strength", wave_strength)

## Speed of the rune ring wave
@export var wave_speed : float = 3.0:
	set(v):
		wave_speed = v
		_set_shader_param("wave_speed", wave_speed)

## How finely the wave movement is stepped. Higher values move more smoothly
@export var wave_step : float = 1.0:
	set(v):
		wave_step = v
		_set_shader_param("wave_step", wave_step)





@export_group("Audio")

## Audio stream used for the effect. Other audio related settings are the same as with AudioStreamPlayer3D
@export var audio_stream : AudioStream:
	set(v):
		audio_stream = v
		if audio_stream_player: audio_stream_player.stream = audio_stream

@export var attenuation_model : AudioStreamPlayer3D.AttenuationModel:
	set(v):
		attenuation_model = v
		if audio_stream_player: audio_stream_player.attenuation_model = attenuation_model

var volume_animation : float = 1.0:
	set(v):
		volume_animation = v
		if audio_stream_player: audio_stream_player.volume_db = lerpf(-24.0, volume_db, volume_animation)

## When enabled, will fade audio based on VFXEmitterBB parameter [code]emitting[/code]
## Does not affect [code]audio_playing[/code]
@export var animate_volume : bool = true

@export_range(-80.0, 80.0, 0.01, "suffix:dB") var volume_db : float = 0.0:
	set(v):
		volume_db = v
		if audio_stream_player: audio_stream_player.volume_db = lerpf(-24.0, volume_db, volume_animation)

@export_range(0.1, 100.0, 0.01) var unit_size : float = 10.0:
	set(v):
		unit_size = v
		if audio_stream_player: audio_stream_player.unit_size = unit_size

@export_range(-24.0, 6.0, 0.01, "suffix:dB") var max_db : float = 3.0:
	set(v):
		max_db = v
		if audio_stream_player: audio_stream_player.max_db = max_db

@export_range(0.01, 4.0, 0.01) var pitch_scale : float = 1.0:
	set(v):
		pitch_scale = v
		if audio_stream_player: audio_stream_player.pitch_scale = pitch_scale

@export var audio_playing : bool = false:
	set(v):
		audio_playing = v
		if audio_stream_player: audio_stream_player.playing = audio_playing

@export var autoplay : bool = false:
	set(v):
		autoplay = v
		if audio_stream_player: audio_stream_player.autoplay = autoplay

@export var stream_paused : bool = false:
	set(v):
		stream_paused = v
		if audio_stream_player: audio_stream_player.stream_paused = stream_paused

@export_range(0.0, 2000.0, 0.01, "suffix:m") var audio_max_distance : float = 3.0:
	set(v):
		audio_max_distance = v
		if audio_stream_player: audio_stream_player.max_distance = audio_max_distance

@export var max_polyphony : int = 1:
	set(v):
		max_polyphony = v
		if audio_stream_player: audio_stream_player.max_polyphony = max_polyphony

@export_range(0.0, 3.0, 0.01) var panning_strength : float = 1.0:
	set(v):
		panning_strength = v
		if audio_stream_player: audio_stream_player.panning_strength = panning_strength

@export var bus : StringName = &"Master":
	set(v):
		bus = v
		if audio_stream_player: audio_stream_player.bus = bus
