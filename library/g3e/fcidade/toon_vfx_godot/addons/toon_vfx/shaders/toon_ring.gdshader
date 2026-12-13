// Toon VFX by Francisco Cidade. Licensed for use in your own projects, see LICENSE.txt.
// Ring for shockwaves, impact marks and magic circles. Lies flat on a QuadMesh facing up, or
// faces the camera with "billboard". The particle alpha thins the ring and opens gaps in it.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;

#include "res://g3e/fcidade/toon_vfx_godot/addons/toon_vfx/shaders/toon_vfx.gdshaderinc"

group_uniforms colors;
/** Multiplies the particle color. */
uniform vec4 ring_color : source_color = vec4(1.0);
/** Color of the inner edge of the ring. */
uniform vec4 inner_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
/** Per-effect color, set by the ToonVfx node. */
uniform vec4 tint : source_color = vec4(1.0);

group_uniforms shape;
/** Thickness of the ring at full alpha, as a part of the radius. */
uniform float thickness : hint_range(0.01, 1.0) = 0.25;
/** Part of the ring drawn with the inner color. */
uniform float inner_size : hint_range(0.0, 1.0) = 0.35;
/** Gaps that open in the ring as it fades. */
uniform float break_amount : hint_range(0.0, 1.0) = 0.5;
/** Number of marks drawn inside the ring (magic circles). 0 = none. */
uniform int ticks : hint_range(0, 24) = 0;
/** Turns per second, for looping circles. */
uniform float spin = 0.0;
/** Second, thinner ring inside, as a part of the radius. 0 = none. */
uniform float second_ring : hint_range(0.0, 1.0) = 0.0;
/** Turn on to face the camera. */
uniform bool billboard = false;

varying float v_seed;

void vertex() {
	v_seed = fract(INSTANCE_CUSTOM.x * 3.17 + float(INSTANCE_ID) * 0.618);
	if (billboard) {
		mat4 world = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = VIEW_MATRIX * world;
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

void fragment() {
	float life = clamp(COLOR.a, 0.0, 1.0);
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) + TIME * spin * TAU;
	float w = thickness * life;
	float d = abs(r - (1.0 - w * 0.5));
	bool on_ring = d < w * 0.5;
	bool on_second = false;
	if (second_ring > 0.0) {
		float r2 = second_ring;
		on_second = abs(r - r2) < max(w * 0.25, 0.012);
	}
	bool on_tick = false;
	if (ticks > 0) {
		float seg = TAU / float(ticks);
		float local = mod(a, seg) - seg * 0.5;
		float inner = max(second_ring, 0.55);
		on_tick = abs(local) < seg * 0.12 && r < 1.0 - w && r > inner;
	}
	if (!(on_ring || on_second || on_tick)) {
		discard;
	}
	float gaps = vfx_noise(vec2(a * 2.2 + v_seed * 40.0, v_seed * 13.0));
	if (on_ring && gaps < break_amount * (1.0 - life)) {
		discard;
	}
	vec3 col = COLOR.rgb * ring_color.rgb * tint.rgb;
	if (on_ring && r < 1.0 - w + w * inner_size) {
		col = inner_color.rgb * tint.rgb;
	}
	ALBEDO = col;
}
