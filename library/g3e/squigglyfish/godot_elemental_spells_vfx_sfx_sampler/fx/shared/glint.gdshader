// Sharp four-point glint for a 1-particle, camera-facing layer: pops at full size,
// white with a coloured edge, then shrinks to nothing. `delay` holds it back so it
// can fire part-way through an effect. The particle angle turns it.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://g3e/squigglyfish/godot_elemental_spells_vfx_sfx_sampler/fx/shared/common.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0, 0.85, 0.4, 1.0); // edge band; the middle is white
uniform float delay : hint_range(0.0, 0.9) = 0.0; // stays hidden for this fraction of the lifetime
uniform float pinch : hint_range(0.3, 1.0) = 0.5; // smaller = thinner arms

varying float age;

void vertex() {
	age = FX_AGE;
	FX_BILLBOARD
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float t = clamp((age - delay) / (1.0 - delay), 0.0, 1.0);
	float size = pow(1.0 - t, 1.5);
	float d = pow(pow(p.x, pinch) + pow(p.y, pinch), 1.0 / pinch) / max(size, 0.0001);
	float aa = min(fwidth(d) * 1.5, 0.5);
	ALBEDO = mix(vec3(1.0), color.rgb, smoothstep(0.5 - aa, 0.5, d));
	ALPHA = (1.0 - smoothstep(1.0 - aa, 1.0, d)) * step(delay, age) * color.a * FX_SOFT;
}
