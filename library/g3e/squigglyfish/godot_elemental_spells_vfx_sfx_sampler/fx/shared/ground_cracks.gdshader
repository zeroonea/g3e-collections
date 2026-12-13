// Jagged radial cracks plus a broken inner ring, for a horizontal PlaneMesh on the
// floor (1-particle layer). They snap outward, glow hot, cool to dark, then fade.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://g3e/squigglyfish/godot_elemental_spells_vfx_sfx_sampler/fx/shared/common.gdshaderinc"

uniform vec4 hot : source_color = vec4(1.0, 0.75, 0.3, 1.0);
uniform vec4 cold : source_color = vec4(0.04, 0.035, 0.03, 1.0);
uniform float count = 11.0;
uniform float width = 0.04;

varying float age;
varying flat float seed;

void vertex() {
	age = FX_AGE;
	seed = floor(INSTANCE_CUSTOM.x * 10.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float reach = 1.0 - pow(1.0 - clamp(age * 7.0, 0.0, 1.0), 2.0); // cracks shoot out in the first frames
	float n = (atan(p.y, p.x) / TAU + 0.5) * count;
	float id = floor(n);
	float h1 = fx_hash(vec2(id, 3.0 + seed));
	float h2 = fx_hash(vec2(id, 11.0 + seed));
	float wobble = (fx_noise(vec2(r * 9.0, id * 5.0 + seed)) - 0.5) * 0.7 * smoothstep(0.0, 0.3, r);
	float lateral = abs(fract(n) - 0.5 + wobble) * TAU / count * r;
	float len = mix(0.45, 0.95, h1) * reach;
	float w = width * (1.0 - r / max(len, 0.001)) * mix(0.6, 1.2, h2);
	float crack = (1.0 - smoothstep(w * 0.6, w, lateral)) * step(r, len) * step(0.15, h2);
	float rr = 0.3 + (fx_noise(p * 4.0 + seed) - 0.5) * 0.14;
	float ring = (1.0 - smoothstep(width * 0.25, width * 0.45, abs(r - rr))) * step(0.42, fx_noise(p * 3.0 + seed + 20.0)) * step(0.3, reach);
	float core = 1.0 - smoothstep(0.02, 0.05, r);
	ALBEDO = mix(hot.rgb, cold.rgb, smoothstep(0.05, 0.45, age));
	ALPHA = clamp(max(max(crack, ring), core), 0.0, 1.0) * (1.0 - smoothstep(0.6, 1.0, age));
}
