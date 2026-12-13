// Ice splinter: a flat kite-shaped shard in four hard facets that swap tones as it tumbles, so it
// glints. Tall thin QuadMesh, CPUParticles3D particle_flag_align_y on (the shader faces it to the
// camera, point first along its flight). Shrinks to nothing over its life.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://g3e/squigglyfish/godot_elemental_spells_vfx_sfx_sampler/fx/shared/common.gdshaderinc"

uniform vec4 core : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 body : source_color = vec4(0.62, 0.9, 1.0, 1.0);
uniform vec4 rim : source_color = vec4(0.16, 0.42, 0.95, 1.0);
uniform float appear_at : hint_range(0.0, 0.95) = 0.0; // hidden until this fraction of its life
uniform float tumble = 9.0; // facet tone changes per second

varying float age;
varying flat float seed;

void vertex() {
	FX_ALIGN_VELOCITY
	age = FX_AGE;
	seed = INSTANCE_CUSTOM.x * 7.0 + float(INSTANCE_ID) * 0.37;
	float t = clamp((age - appear_at) / (1.0 - appear_at), 0.0, 1.0);
	VERTEX.xy *= (1.0 - t * t) * step(appear_at, age);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0); // +y = the way it flies
	float w = p.y > 0.3 ? (1.0 - p.y) / 0.7 : (p.y + 1.0) / 1.3; // kite: widest nearer the front
	float d = abs(p.x) / max(w, 0.0001);
	float facet = step(0.0, p.x) + 2.0 * step(0.3, p.y);
	float tone = mod(facet + floor(TIME * tumble + seed), 3.0);
	ALBEDO = tone < 0.5 ? core.rgb : (tone < 1.5 ? body.rgb : rim.rgb);
	ALPHA = (1.0 - smoothstep(1.0 - min(fwidth(d) * 1.5, 0.5), 1.0, d)) * step(abs(p.y), 0.98) * FX_SOFT;
}
