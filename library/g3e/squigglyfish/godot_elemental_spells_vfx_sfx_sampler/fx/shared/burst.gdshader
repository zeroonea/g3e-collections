// Jagged comic impact burst (1-particle, camera-facing layer): uneven spikes in
// three flat colour bands. Pops in the first frames, then the spikes thin and
// vanish. The particle angle rotates it and seeds the spike lengths.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://g3e/squigglyfish/godot_elemental_spells_vfx_sfx_sampler/fx/shared/common.gdshaderinc"

uniform vec4 core : source_color = vec4(1.0, 1.0, 0.95, 1.0);
uniform vec4 body : source_color = vec4(1.0, 0.85, 0.3, 1.0);
uniform vec4 rim : source_color = vec4(1.0, 0.45, 0.1, 1.0);
uniform float spikes = 11.0;
uniform float jag = 0.45; // how much shorter the shortest spike is (0 = even)

varying float age;
varying flat float seed;

void vertex() {
	age = FX_AGE;
	seed = floor(INSTANCE_CUSTOM.x * 10.0);
	FX_BILLBOARD
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float n = (atan(p.y, p.x) / TAU + 0.5) * spikes;
	float t = abs(fract(n + 0.5) - 0.5) * 2.0; // 0 on a tip, 1 in the valley
	float tip = mix(1.0 - jag, 1.0, fx_hash(vec2(mod(floor(n + 0.5), spikes), seed)));
	float pop = 1.0 - pow(1.0 - clamp(age * 8.0, 0.0, 1.0), 3.0);
	float valley = mix(0.5, 0.04, smoothstep(0.15, 1.0, age));
	float radius = mix(0.6, 1.0, pop) * 0.98 / (1.0 / tip + (1.0 / valley - 1.0 / tip) * t);
	float d = r / max(radius, 0.0001);
	float aa = min(fwidth(d) * 1.5, 0.5);
	vec3 col = mix(core.rgb, body.rgb, smoothstep(0.5 - aa, 0.5, d));
	col = mix(col, rim.rgb, smoothstep(0.8 - aa, 0.8, d));
	ALBEDO = mix(core.rgb, col, smoothstep(0.05, 0.15, age)); // first frames: solid hot flash
	ALPHA = (1.0 - smoothstep(1.0 - aa, 1.0, d)) * (1.0 - smoothstep(0.8, 1.0, age)) * FX_SOFT;
}
