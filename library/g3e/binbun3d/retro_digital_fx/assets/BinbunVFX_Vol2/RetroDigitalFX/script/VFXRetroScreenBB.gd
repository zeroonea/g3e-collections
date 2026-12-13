@tool
extends "res://g3e/binbun3d/_common/assets/BinbunVFX_Vol2/shared/script/VFXEmitterBB.gd"
const VFXAreaLightBB = preload("res://g3e/binbun3d/_common/assets/BinbunVFX_Vol2/shared/script/VFXAreaLightBB.gd")  # g3e: no global class names
var light : VFXAreaLightBB:
	get():
		if light:
			return light

		var result = get_node_or_null("AreaLight3D")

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


var screen : MeshInstance3D:
	get():
		if screen:
			return screen

		var result = get_node_or_null("Screen")

		if !Engine.is_editor_hint():
			screen = result

		return result

var sub_viewport : SubViewport:
	get():
		if sub_viewport:
			return sub_viewport

		var result = get_node_or_null("SubViewport")

		if !Engine.is_editor_hint():
			sub_viewport = result

		return result

var color_rect : ColorRect:
	get():
		if color_rect:
			return color_rect

		var result = get_node_or_null("SubViewport/ColorRect")

		if !Engine.is_editor_hint():
			color_rect = result

		return result


## Light settings are set before the light node exists when the scene loads, so they are applied again here
func _ready() -> void:
	if light:
		light.light_color = light_color
		light.vfx_light_energy = light_energy
		light.vfx_indirect_energy = light_indirect_energy
		light.vfx_volumetric_fog_energy = light_volumetric_fog_energy


## Sets the viewport and color rect resolution to [code]effect_scale * pixel_scale[/code]
func _update_resolution() -> void:
	var resolution := effect_scale * pixel_scale
	if sub_viewport: sub_viewport.size = Vector2i(resolution)
	if color_rect: color_rect.size = resolution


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

## Size of a single unit in pixels. Also sets the resolution of the screen's viewport
@export_range(4, 128, 1) var pixel_scale : int = 16:
	set(v):
		pixel_scale = v
		_set_shader_param("pixel_scale", pixel_scale)
		_update_resolution()

## Size of the screen in meters. Sets the scale of the screen, the size of the area light and the resolution of the screen's viewport
@export var effect_scale : Vector2 = Vector2(4.0, 2.0):
	set(v):
		effect_scale = v
		_set_shader_param("effect_scale", effect_scale)
		if screen: screen.scale = Vector3(effect_scale.x, effect_scale.y, 1.0)
		if light: light.area_size = effect_scale
		if color_rect: (color_rect.material as ShaderMaterial).set_shader_parameter("text_tile", effect_scale * 2.0)
		_update_resolution()

## Texture shown on the screen. When empty, the screen shows its own SubViewport
@export var viewport_texture : Texture2D:
	set(v):
		if !default_viewport_texture && screen:
			default_viewport_texture = (screen.material_override as ShaderMaterial).get_shader_parameter("viewport_texture")
		viewport_texture = v
		_set_shader_param("viewport_texture", viewport_texture if viewport_texture else default_viewport_texture)

## The screen's own SubViewport texture, restored when [code]viewport_texture[/code] is cleared
@export_storage var default_viewport_texture : Texture2D

## Noise texture used on the screen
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
@export var noise_scroll : Vector2 = Vector2(0.0, 0.1):
	set(v):
		noise_scroll = v
		_set_shader_param("noise_scroll", noise_scroll)

## Exponent used on the noise texture
@export_exp_easing("inout") var noise_shape : float = 1.0:
	set(v):
		noise_shape = v
		_set_shader_param("noise_shape", noise_shape)





@export_group("Scanlines")

## Strength of the scanline darkening
@export var scanline_strength : float = 0.1:
	set(v):
		scanline_strength = v
		_set_shader_param("scanline_strength", scanline_strength)

## Size of the scanlines
@export var scanline_size : float = 8.0:
	set(v):
		scanline_size = v
		_set_shader_param("scanline_size", scanline_size)

## Scroll speed of the scanlines
@export var scanline_scroll : float = 0.1:
	set(v):
		scanline_scroll = v
		_set_shader_param("scanline_sscroll", scanline_scroll)





@export_group("Wobble")

## Strength of the horizontal wobble distortion
@export var wobble_strength : float = 0.05:
	set(v):
		wobble_strength = v
		_set_shader_param("wobble_strength", wobble_strength)

## Size of the wobble waves
@export var wobble_size : float = 1.0:
	set(v):
		wobble_size = v
		_set_shader_param("wobble_size", wobble_size)

## Scroll speed of the wobble
@export var wobble_scroll : float = 0.2:
	set(v):
		wobble_scroll = v
		_set_shader_param("wobble_scroll", wobble_scroll)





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
