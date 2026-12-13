// Patch of frost: a star-edged sheet of ice with a bright rim, veins along its points and a growth
// line inside, that spreads out, lingers and fades. Put it on a horizontal PlaneMesh a few cm above
// the floor (1-particle layer, local_coords; no depth fade, it is meant to lie on geometry), or set
// `billboard` and use a QuadMesh for a camera-facing crystal star (a cast's snap, a hit).
// The particle angle turns it and seeds the points. Looping: amount = 2, spread = 0, set fade_in.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://g3e/squigglyfish/godot_elemental_spells_vfx_sfx_sampler/fx/shared/common.gdshaderinc"

uniform vec4 core : source_color = vec4(1.0, 1.0, 1.0, 0.9); // rim and veins
uniform vec4 body : source_color = vec4(0.62, 0.9, 1.0, 0.45); // the sheet; alpha = how solid
uniform float points = 14.0;
uniform float jag : hint_range(0.0, 0.95) = 0.5; // how deep the edge cuts in between the points
uniform float spread : hint_range(0.0, 1.0) = 0.25; // fraction of the lifetime it needs to spread out (0 = full size at once)
uniform float fade_from : hint_range(0.0, 1.0) = 0.55; // fraction of the lifetime where it starts to fade
uniform float fade_in : hint_range(0.0, 0.5) = 0.0; // fades in over this fraction (looping layers cross-fade)
uniform float delay : hint_range(0.0, 0.9) = 0.0; // stays hidden for this fraction of the lifetime
uniform bool billboard = false;

varying float age;
varying flat float seed;
varying float turn;

void vertex() {
	age = FX_AGE;
	seed = floor(INSTANCE_CUSTOM.x * 10.0);
	turn = INSTANCE_CUSTOM.x;
	if (billboard) {
		FX_BILLBOARD_ROT(0.0)
	}
}

void fragment() {
	float t = clamp((age - delay) / (1.0 - delay), 0.0, 1.0);
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float grow = spread > 0.0 ? 1.0 - pow(1.0 - clamp(t / spread, 0.0, 1.0), 2.5) : 1.0;
	float n = fract(atan(p.y, p.x) / TAU + turn / TAU) * points;
	float h = fx_hash(vec2(mod(floor(n), points), 3.0 + seed));
	float f = abs(fract(n) - 0.5) * 2.0; // 0 between two points, 1 on a point's axis
	float a = PI / points;
	float tip = 0.96 * mix(0.2, 1.0, grow) * mix(0.72, 1.0, h);
	float valley = 0.96 * mix(0.2, 1.0, grow) * 0.72 * (1.0 - jag);
	float phi = (1.0 - f) * a;
	float edge = tip * valley * sin(a) / (tip * sin(phi) + valley * sin(a - phi)); // straight from each tip to the valleys beside it
	float d = r / max(edge, 0.0001);
	float aa = min(fwidth(d) * 1.5, 0.5);
	float lateral = (1.0 - f) * PI / points * r; // distance from the point's axis
	float vein = 1.0 - smoothstep(0.004, 0.012, lateral - 0.02 * (1.0 - d)); // tapers to the tip
	float line = max(max(smoothstep(0.9 - aa, 0.9, d), vein * step(0.12, d)), step(abs(d - 0.5), 0.035));
	vec4 c = mix(body, core, line);
	float pop = step(t, 0.08) * step(0.0001, spread); // opening frames: solid white
	ALBEDO = mix(c.rgb, core.rgb, pop);
	float alpha = (1.0 - smoothstep(1.0 - aa, 1.0, d)) * mix(c.a, 1.0, pop) * step(delay, age) * (1.0 - smoothstep(fade_from, 1.0, t));
	if (fade_in > 0.0) {
		alpha *= smoothstep(0.0, fade_in, t);
	}
	if (billboard) {
		alpha *= FX_SOFT;
	}
	ALPHA = alpha;
}
