// Toon VFX by Francisco Cidade. Licensed for use in your own projects, see LICENSE.txt.
// Flat shapes drawn in the shader: star, plus, ring, dot and diamond. For flashes, sparkles,
// heal crosses and bubbles. The particle color fills the shape; its alpha thins the shape out.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;

#include "res://g3e/fcidade/toon_vfx_godot/addons/toon_vfx/shaders/toon_vfx.gdshaderinc"

group_uniforms colors;
/** Multiplies the particle color. */
uniform vec4 fill_color : source_color = vec4(1.0);
/** Color of the center. */
uniform vec4 core_color : source_color = vec4(1.0);
/** Ink line around the shape. */
uniform vec4 outline_color : source_color = vec4(0.13, 0.1, 0.16, 1.0);
/** Per-effect color, set by the ToonVfx node. */
uniform vec4 tint : source_color = vec4(1.0);

group_uniforms shape;
/** 0 star, 1 plus, 2 ring, 3 dot, 4 diamond. */
uniform int shape : hint_range(0, 4) = 0;
/** Number of points of the star. */
uniform int points : hint_range(3, 12) = 4;
/** How thin the star points are. */
uniform float sharpness : hint_range(0.5, 12.0) = 4.0;
/** Inner radius of the star and thickness of the plus and the ring. */
uniform float thickness : hint_range(0.02, 1.0) = 0.3;
/** Size of the core, as a part of the shape. */
uniform float core_size : hint_range(0.0, 1.0) = 0.45;
/** Width of the ink line. 0 turns it off. */
uniform float outline_width : hint_range(0.0, 0.3) = 0.0;
/** Turn off to use the quad as it is. */
uniform bool billboard = true;

varying float v_seed;

void vertex() {
	v_seed = fract(INSTANCE_CUSTOM.x * 3.17 + float(INSTANCE_ID) * 0.618);
	if (billboard) {
		mat4 world = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
		world = world * mat4(vec4(cos(INSTANCE_CUSTOM.x), -sin(INSTANCE_CUSTOM.x), 0.0, 0.0), vec4(sin(INSTANCE_CUSTOM.x), cos(INSTANCE_CUSTOM.x), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
		MODELVIEW_MATRIX = VIEW_MATRIX * world;
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

// Signed size of the shape at p: below 0 is inside. Distance is roughly in quad units.
float shape_field(vec2 p, float life) {
	float r = length(p);
	if (shape == 0) {
		float a = atan(p.y, p.x);
		float arm = pow(abs(cos(a * float(points) * 0.5)), sharpness);
		float inner = thickness * life;
		float radius = mix(inner, 1.0, arm) * sqrt(life);
		return r - radius;
	} else if (shape == 1) {
		float w = thickness * 0.5 * life;
		vec2 d = abs(p);
		float bar_h = max(d.x - 1.0, d.y - w);
		float bar_v = max(d.x - w, d.y - 1.0);
		return min(bar_h, bar_v);
	} else if (shape == 2) {
		float w = thickness * life;
		return abs(r - (1.0 - w * 0.5)) - w * 0.5;
	} else if (shape == 3) {
		return r - sqrt(life);
	}
	vec2 d = abs(p);
	return (d.x / max(thickness, 0.02) + d.y) - sqrt(life);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float life = clamp(COLOR.a, 0.0, 1.0);
	if (life <= 0.001) {
		discard;
	}
	float f = shape_field(p, life);
	if (f > 0.0) {
		discard;
	}
	vec3 col = COLOR.rgb * fill_color.rgb * tint.rgb;
	float core = shape_field(p / max(core_size, 0.001), life);
	if (core_size > 0.0 && core < 0.0) {
		col = core_color.rgb;
	}
	if (outline_width > 0.0 && f > -outline_width * life) {
		col = outline_color.rgb;
	}
	ALBEDO = col;
}
