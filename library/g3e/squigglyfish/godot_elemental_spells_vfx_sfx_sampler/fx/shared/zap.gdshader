// Forked lightning arcs jumping out from the centre in three flat bands (white core, coloured body
// and rim), round an optional crackling ball. The arcs re-roll `flicker` times a second. 1-2 particle
// layer; give the particles a random angle (it is only a seed). Camera-facing QuadMesh by default;
// billboard = false and a horizontal PlaneMesh a few cm above the floor makes arcs that crawl over
// the ground (use local_coords; no depth fade then).
//   One-shot: set thin (and grow to make the arcs run outward).
//   Looping: leave thin and grow at 0, so a respawn doesn't show; amount = 2 doubles the arcs.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://g3e/squigglyfish/godot_elemental_spells_vfx_sfx_sampler/fx/shared/common.gdshaderinc"

uniform vec4 core : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 body : source_color = vec4(0.4, 0.93, 1.0, 1.0);
uniform vec4 rim : source_color = vec4(0.52, 0.28, 1.0, 1.0);
uniform float count = 7.0; // angular slots
uniform float fill : hint_range(0.0, 1.0) = 0.7; // fraction of the slots that hold an arc at any moment
uniform float width = 0.03; // half-thickness of an arc at its root, in quad half-widths
uniform float flicker = 20.0; // re-rolls per second
uniform float inner_radius = 0.1;
uniform float reach = 0.95; // length of the longest arcs
uniform float sway : hint_range(0.0, 1.0) = 0.55; // how far the zigzag swings
uniform float kinks = 9.0; // corners along a full-length arc
uniform float forks : hint_range(0.0, 1.0) = 0.7; // chance that an arc has a side fork
uniform float ball = 0.0; // radius of the solid ball in the middle (0 = none)
uniform float grow : hint_range(0.0, 1.0) = 0.0; // fraction of the lifetime the arcs need to run out (0 = full length at once)
uniform float thin : hint_range(0.0, 1.0) = 0.0; // 1 = thins to nothing over its life (one-shots)
uniform float strobe : hint_range(0.0, 1.0) = 0.0; // chance that everything is dark on a re-roll
uniform float delay : hint_range(0.0, 0.9) = 0.0; // stays hidden for this fraction of the lifetime
uniform bool billboard = true;

varying float age;
varying flat float seed;

float jag(float x, float s) {
	return mix(fx_hash(vec2(floor(x), s)), fx_hash(vec2(floor(x) + 1.0, s)), fract(x)) - 0.5;
}

void vertex() {
	age = FX_AGE;
	seed = float(INSTANCE_ID) * 7.0 + floor(INSTANCE_CUSTOM.x * 10.0);
	if (billboard) {
		FX_BILLBOARD_ROT(0.0)
	}
}

void fragment() {
	float t = clamp((age - delay) / (1.0 - delay), 0.0, 1.0);
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float s = seed + mod(floor(TIME * flicker), 512.0) * 7.0;
	float left = 1.0 - thin * t * t;
	float out_k = grow > 0.0 ? mix(0.3, 1.0, 1.0 - pow(1.0 - clamp(t / grow, 0.0, 1.0), 2.0)) : 1.0;
	float n = mod((atan(p.y, p.x) / TAU + 0.5) * count + fx_hash(vec2(s, 1.0)) * count, count); // the slots turn on every re-roll
	float id = floor(n);
	float len = mix(0.55, 1.0, fx_hash(vec2(id, s + 5.0))) * reach * out_k;
	float along = (r - inner_radius) / max(len - inner_radius, 0.001); // 0 at the root, 1 at the tip
	float bend = (jag(r * kinks, s + id) * 0.6 + jag(r * kinks * 2.6, s + id + 3.0) * 0.25) * sway * smoothstep(0.0, 0.25, along);
	float arc = TAU / count * r; // width of a slot here
	float d = abs(fract(n) - 0.5 + bend) * arc / max(width * (1.0 - 0.75 * along) * left, 0.00001);
	float root = mix(0.2, 0.5, fx_hash(vec2(id, s + 6.0)));
	float tf = (along - root) / 0.4; // 0 where the fork leaves the arc, 1 at its tip
	float side = fx_hash(vec2(id, s + 7.0)) < 0.5 ? -1.0 : 1.0;
	float bend2 = clamp(bend + side * tf * 0.25, -0.47, 0.47);
	float d2 = abs(fract(n) - 0.5 + bend2) * arc / max(width * 0.55 * (1.0 - tf) * left, 0.00001);
	if (tf > 0.0 && tf < 1.0 && fx_hash(vec2(id, s + 11.0)) < forks) {
		d = min(d, d2);
	}
	if (along < 0.0 || along > 1.0 || fx_hash(vec2(id, s + 2.0)) >= fill) {
		d = 99.0;
	}
	if (ball > 0.0) {
		vec2 dir = p / max(r, 0.001);
		d = min(d, r / (ball * left * out_k * (0.8 + 0.3 * fx_noise(dir * 2.5 + s)))); // lumpy, and it boils with the re-rolls
	}
	float aa = clamp(fwidth(d) * 1.5, 0.001, 0.5); // never 0: smoothstep with equal edges is undefined (solid quads in the Compatibility renderer)
	vec3 col = mix(core.rgb, body.rgb, smoothstep(0.4 - aa, 0.4, d));
	col = mix(col, rim.rgb, smoothstep(0.72 - aa, 0.72, d));
	float alpha = (1.0 - smoothstep(1.0 - aa, 1.0, d)) * step(strobe, fx_hash(vec2(s, 9.0))) * step(delay, age) * core.a;
	if (billboard) {
		alpha *= FX_SOFT;
	}
	ALBEDO = col;
	ALPHA = alpha;
}
