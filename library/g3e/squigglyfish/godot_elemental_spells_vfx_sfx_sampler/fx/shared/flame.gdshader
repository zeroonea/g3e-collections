// Stylized flame tongue: camera-facing teardrop in three flat fire bands (hot core, body, rim)
// that licks upward, flickers and burns away from the edge in. Many-particle layer (trails, auras,
// pillars, novas); give the particles a random angle, it seeds each flame (the quad stays upright).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://g3e/squigglyfish/godot_elemental_spells_vfx_sfx_sampler/fx/shared/common.gdshaderinc"

uniform vec4 core : source_color = vec4(1.0, 0.96, 0.72, 1.0);
uniform vec4 body : source_color = vec4(1.0, 0.6, 0.12, 1.0);
uniform vec4 rim : source_color = vec4(0.88, 0.2, 0.06, 1.0);
uniform float stretch = 0.45; // 0 = round puff, higher = taller tongue
uniform float flicker = 3.0; // speed the noise scrolls upward
uniform float shrink = 1.0; // size at the end of life (trails taper with 0.3)
uniform float opacity = 1.0;
uniform float delay : hint_range(0.0, 0.9) = 0.0; // stays hidden for this fraction of the lifetime (a flare part-way through an effect)

varying float age;
varying flat float seed;

void vertex() {
	age = clamp((FX_AGE - delay) / (1.0 - delay), 0.0, 1.0);
	seed = INSTANCE_CUSTOM.x * 13.0;
	VERTEX.xy *= mix(0.55, 1.0, 1.0 - pow(1.0 - age, 3.0)) * mix(1.0, shrink, age) * step(delay, FX_AGE);
	FX_BILLBOARD_ROT(0.0)
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float up = clamp(p.y + 0.3, 0.0, 1.3);
	vec2 q = vec2(p.x / max(1.0 - stretch * up * 0.7, 0.2), p.y + 0.15) * 1.3;
	float n = fx_fbm(vec2(q.x * 1.7, q.y * 1.25 - TIME * flicker) + seed);
	float edge = smoothstep(0.75, 1.0, max(abs(p.x), abs(p.y))); // close the shape before the quad's border clips it flat
	float heat = 1.0 - length(q) * (1.0 + (n - 0.5) * 0.9) - edge; // noise only bites at the edge; the middle stays hot
	float cut = mix(0.08, 0.72, age); // burns away from the edge in
	float hot = heat - cut;
	vec3 col = mix(rim.rgb, body.rgb, step(0.13 + age * 0.08, hot));
	col = mix(col, core.rgb, step(0.3 + age * 0.15, hot)); // the core cools first
	ALBEDO = col;
	ALPHA = smoothstep(0.0, 0.04, hot) * opacity * FX_SOFT;
}
