@tool
extends "res://g3e/binbun3d/_common/assets/BinbunVFX_Vol2/shared/script/VFXControllerBB.gd"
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


@export_group("Particles")

@export var particle_amount : int = 16:
	set(v):
		particle_amount = v
		for p in particles:
			p.amount = particle_amount

@export var lifetime : float = 1.0:
	set(v):
		lifetime = v
		for p in particles:
			p.lifetime = lifetime

@export var particle_direction : Vector3 = Vector3(0.0, 1.0, 0.0):
	set(v):
		particle_direction = v
		for p in particles:
			p.process_material.direction = particle_direction
