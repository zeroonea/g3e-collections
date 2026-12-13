// Jagged lightning bolt in three flat bands (white core, coloured body and rim) with side forks.
// It re-rolls its whole shape `flicker` times a second, so it never sits still. Use a QuadMesh:
// its width is the room the bolt has to zigzag in, its height the length. Two ways to place it:
//   Along the layer's local -Z from its origin (default; like ice_beam.gdshader: local_coords, 1-2 particles):
//     Beam (beam.gd layer with metadata/beam = "length"): height = 1, looping, amount = 2 for two strands.
//     Bolt from the sky (one-shot): turn the layer so -Z points up; set strike, strobe, thin and far_fade.
//   along_velocity = true: one small arc per particle, lying along its velocity (CPUParticles3D with
//     particle_flag_align_y, like spark.gdshader). Fire them at 2 cm/s to aim arcs that stay put.
// Give the particles a random angle: it is only used as a seed.
// bolt.gdshader and bolt_const.gdshader each declare beam_length, then include this file.
#include "res://g3e/squigglyfish/godot_elemental_spells_vfx_sfx_sampler/fx/shared/common.gdshaderinc"

uniform vec4 core : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 body : source_color = vec4(0.4, 0.93, 1.0, 1.0);
uniform vec4 rim : source_color = vec4(0.52, 0.28, 1.0, 1.0);
uniform bool along_velocity = false;
uniform float width : hint_range(0.01, 0.5) = 0.12; // half-thickness of the bolt, in quad half-widths
uniform float sway : hint_range(0.0, 0.8) = 0.4; // how far the zigzag swings, in quad half-widths (sway + fork_spread + width < 0.95)
uniform float kinks = 5.0; // corners per metre
uniform float flicker = 20.0; // re-rolls per second
uniform float forks : hint_range(0.0, 1.0) = 0.6; // chance of a side fork in each stretch
uniform float fork_every = 0.5; // metres per stretch
uniform float fork_spread : hint_range(0.0, 0.6) = 0.4; // how far a fork leaves the bolt, in quad half-widths
uniform float strobe : hint_range(0.0, 1.0) = 0.0; // chance that the bolt is dark on a re-roll
uniform float hold : hint_range(0.0, 1.0) = 0.0; // always lit for this first fraction of the lifetime (with strobe)
uniform float strike : hint_range(0.0, 1.0) = 0.0; // fraction of the lifetime it needs to come down from the far end (0 = there at once)
uniform float thin : hint_range(0.0, 1.0) = 0.0; // 1 = thins to nothing over its life (one-shots)
uniform float far_fade : hint_range(0.0, 1.0) = 0.0; // > 0: the far end is loose and fades out over this fraction of the length (sky)
uniform float fade : hint_range(0.0, 0.5) = 0.0; // fades in and out over this fraction of the lifetime

varying float age;
varying float len;
varying float half_width;
varying flat float seed;

vec2 jag(float x, float s) { // piecewise-linear noise: x = value (-0.5..0.5), y = slope
	float i = floor(x);
	float a = fx_hash(vec2(i, s)), b = fx_hash(vec2(i + 1.0, s));
	return vec2(mix(a, b, x - i) - 0.5, b - a);
}

void vertex() {
	age = FX_AGE;
	seed = float(INSTANCE_ID) * 7.0 + floor(INSTANCE_CUSTOM.x * 10.0);
	half_width = abs(VERTEX.x);
	if (along_velocity) {
		len = abs(VERTEX.y) * 2.0 * length(MODEL_MATRIX[1].xyz);
		half_width *= length(MODEL_MATRIX[0].xyz);
		FX_ALIGN_VELOCITY
		VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	} else {
		len = abs(VERTEX.y) * 2.0 * beam_length; // a QuadMesh only has its 4 corners, all at half its height
		vec3 on_axis = (MODELVIEW_MATRIX * vec4(0.0, 0.0, -(1.0 - UV.y) * len, 1.0)).xyz;
		vec3 dir = normalize((MODELVIEW_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz);
		vec3 side = cross(dir, on_axis);
		VERTEX = on_axis + side / max(length(side), 0.0001) * VERTEX.x;
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float m = (1.0 - UV.y) * len; // metres from the origin
	float x = (UV.x * 2.0 - 1.0) * half_width; // metres off the axis
	float tick = mod(floor(TIME * flicker), 512.0);
	float s = seed + tick * 7.0;
	float ends = min(0.3, len * 0.3);
	float pin = smoothstep(0.0, ends, m) * (far_fade > 0.0 ? 1.0 : smoothstep(0.0, ends, len - m)); // the ends stay on the axis
	float amp = 2.0 * sway * half_width * pin;
	vec2 j1 = jag(m * kinks, s), j2 = jag(m * kinks * 2.7, s + 3.0);
	float c = (j1.x * 0.7 + j2.x * 0.3) * amp;
	float slope = (j1.y * 0.7 + j2.y * 2.7 * 0.3) * kinks * amp;
	float from = strike > 0.0 ? len * (1.0 - clamp(age / strike, 0.0, 1.0)) : 0.0; // the tip on its way down
	float point = min(0.1, len * 0.15);
	float w = width * half_width * mix(0.7, 1.0, fx_hash(vec2(s, 4.0))) * (1.0 - thin * age * age)
			* clamp((m - from) / point, 0.0, 1.0) * (far_fade > 0.0 ? 1.0 : clamp((len - m) / point, 0.0, 1.0));
	float d = abs(x - c) / sqrt(1.0 + slope * slope) / max(w, 0.00001);

	float q = m / fork_every + fx_hash(vec2(s, 3.0)); // the stretches shift on every re-roll
	float id = floor(q);
	float root = 0.1 + 0.3 * fx_hash(vec2(id, s + 5.0));
	float t = (fract(q) - root) / (1.0 - root); // 0 where the fork leaves the bolt, 1 at its tip
	float side = fx_hash(vec2(id, s + 7.0)) < 0.5 ? -1.0 : 1.0;
	float c2 = c + (side * t * fork_spread * mix(0.6, 1.0, fx_hash(vec2(id, s + 9.0))) + jag(m * kinks * 2.3, s + id).x * t * 0.15) * half_width;
	float d2 = abs(x - c2) / max(w * 0.6 * (1.0 - t), 0.00001);
	if (t > 0.0 && fx_hash(vec2(id, s + 11.0)) < forks) {
		d = min(d, d2);
	}
	d += smoothstep(0.88, 1.0, abs(UV.x * 2.0 - 1.0)) * 4.0; // close the shape before the quad's border clips it flat

	float aa = clamp(fwidth(d) * 1.5, 0.001, 0.5); // never 0: smoothstep with equal edges is undefined (solid quads in the Compatibility renderer)
	vec3 col = mix(core.rgb, body.rgb, smoothstep(0.4 - aa, 0.4, d));
	col = mix(col, rim.rgb, smoothstep(0.72 - aa, 0.72, d));
	float lit = max(step(strobe, fx_hash(vec2(s, 9.0))), step(age, hold) * step(0.0001, hold));
	float window = fade > 0.0 ? smoothstep(0.0, fade, age) * (1.0 - smoothstep(1.0 - fade, 1.0, age)) : 1.0;
	float sky = far_fade > 0.0 ? clamp((len - m) / (far_fade * len), 0.0, 1.0) : 1.0;
	ALBEDO = col;
	ALPHA = (1.0 - smoothstep(1.0 - aa, 1.0, d)) * lit * window * sky * core.a * FX_SOFT;
}
