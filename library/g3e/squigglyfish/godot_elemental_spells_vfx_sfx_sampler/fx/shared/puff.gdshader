// Stylized dust / smoke puff: camera-facing blob with a lumpy edge, three flat
// tones (lit from above) that erodes away with age. Many-particle layer; give the
// particles a random angle, it is used as a per-puff seed (the quad stays upright).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://g3e/squigglyfish/godot_elemental_spells_vfx_sfx_sampler/fx/shared/common.gdshaderinc"

uniform vec4 light : source_color = vec4(0.78, 0.7, 0.58, 1.0);
uniform vec4 dark : source_color = vec4(0.36, 0.3, 0.25, 1.0);
uniform float opacity = 0.9;

varying float age;
varying flat float seed;

void vertex() {
	age = FX_AGE;
	seed = INSTANCE_CUSTOM.x * 13.0;
	VERTEX.xy *= mix(0.45, 1.0, 1.0 - pow(1.0 - age, 3.0));
	FX_BILLBOARD_ROT(0.0)
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float n = fx_fbm(p * 1.8 + seed);
	float body = 1.0 - length(p) + (n - 0.5) * 0.7;
	float cut = mix(0.12, 0.8, age * age); // erosion threshold climbs until nothing is left
	float lit = p.y * 0.5 + (n - 0.5) * 1.2 + 0.25;
	vec3 col = mix(dark.rgb, mix(dark.rgb, light.rgb, 0.55), step(-0.1, lit));
	col = mix(col, light.rgb, step(0.35, lit));
	ALBEDO = col;
	ALPHA = smoothstep(cut, cut + 0.05, body) * opacity * (1.0 - smoothstep(0.75, 1.0, age)) * FX_SOFT;
}
