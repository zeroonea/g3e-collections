// Body of ripple_ring.gdshader and ripple_ring_air.gdshader (the air one defines
// RIPPLE_SOFT before including this, to fade where the ring nears scene geometry).
#include "res://g3e/squigglyfish/godot_elemental_spells_vfx_sfx_sampler/fx/shared/common.gdshaderinc"

uniform vec4 core : source_color = vec4(1.0, 1.0, 0.95, 1.0); // inner band of the crest; its alpha fades the whole ring
uniform vec4 body : source_color = vec4(1.0, 0.85, 0.5, 1.0);
uniform vec4 rim : source_color = vec4(0.85, 0.55, 0.25, 1.0); // outer band
uniform vec4 trough : source_color = vec4(0.05, 0.04, 0.04, 0.0); // dark band trailing inside the crest; alpha = strength
uniform float thickness = 0.18; // crest width at the start, in quad half-widths
uniform float start_radius = 0.12;
uniform float reach = 0.97; // final radius, in quad half-widths
uniform float delay : hint_range(0.0, 0.9) = 0.0; // stays hidden for this fraction of the lifetime
uniform float pop : hint_range(0.0, 1.0) = 1.0; // solid disc inside the ring on its first frames (0 = none)
uniform float ease = 2.5; // higher = faster start, slower finish
uniform float ticks = 0.0; // short radial dashes riding just outside the crest (0 = none)

varying float age;
varying float seed;

void vertex() {
	age = FX_AGE;
	seed = floor(INSTANCE_CUSTOM.x * 10.0);
}

void fragment() {
	float t = clamp((age - delay) / (1.0 - delay), 0.0, 1.0);
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float radius = mix(start_radius, reach, 1.0 - pow(1.0 - t, ease));
	float w = thickness * (0.15 + 0.85 * pow(1.0 - t, 1.5)); // never sub-pixel thin: it fades out instead
	float d = (radius - r) / max(w, 0.0001); // 0 on the outer edge, 1 on the inner edge of the crest
	float aa = min(fwidth(d) * 1.5, 0.5);
	float crest = smoothstep(0.0, aa, d) * (1.0 - smoothstep(1.0 - aa, 1.0, d));
	float disc = smoothstep(0.0, aa, d) * pop * (1.0 - smoothstep(0.04, 0.14, t));
	vec3 c = mix(rim.rgb, body.rgb, smoothstep(0.3 - aa, 0.3, d));
	c = mix(c, core.rgb, smoothstep(0.6 - aa, 0.6, d));
	float n = (atan(p.y, p.x) / TAU + 0.5) * max(ticks, 1.0);
	float out_d = -d - 0.35; // distance outside the crest, in crest widths, after a small gap
	float len = mix(0.5, 1.4, fx_hash(vec2(mod(floor(n), max(ticks, 1.0)), 4.0 + seed)));
	float tw = 0.02 * (1.0 - out_d / len); // dash half-width: tapers to a point
	float lateral = abs(fract(n) - 0.5) * TAU / max(ticks, 1.0) * r;
	float tick = (1.0 - smoothstep(tw * 0.6, tw, lateral)) * step(0.0, out_d) * step(out_d, len) * step(0.5, ticks) * (1.0 - t);
	c = mix(c, body.rgb, tick * (1.0 - max(crest, disc)));
	float top = max(max(crest, disc), tick);
	float low = trough.a * smoothstep(0.0, aa, d - 1.0) * clamp(1.0 - (d - 1.0) / 2.5, 0.0, 1.0) * (1.0 - top);
	float a = top + low;
	ALBEDO = (c * top + trough.rgb * low) / max(a, 0.0001);
	a *= step(delay, age) * (1.0 - smoothstep(0.55, 1.0, t)) * core.a;
#ifdef RIPPLE_SOFT
	a *= FX_SOFT;
#endif
	ALPHA = a;
}
