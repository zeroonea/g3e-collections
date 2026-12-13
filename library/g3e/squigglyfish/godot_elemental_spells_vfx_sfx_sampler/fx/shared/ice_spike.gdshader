// Faceted ice crystal for a 5-sided CylinderMesh (top_radius = bottom_radius, rings = 1, no caps): the
// shader pulls the top ring to a point and sets the foot's width, so one mesh gives ground spikes
// (base near 1) and double-pointed crystals (base = 0). Flat facets in three tones, lit from the upper
// left of the screen, so it reads the same from every side and in every renderer. Opaque.
// The crystal stands on the particle's origin and points along its +Y: on many-particle layers use
// CPUParticles3D particle_flag_align_y (the builder's transform_align = 3) with a tiny velocity and no
// gravity, so each crystal points where it was fired. It shoots out, holds, then crumbles from the tip.
// Looping 1-crystal layers (a projectile): erupt = 0, flash = 0, crumble_from = 1.
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec4 core : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 body : source_color = vec4(0.62, 0.9, 1.0, 1.0);
uniform vec4 rim : source_color = vec4(0.16, 0.42, 0.95, 1.0);
uniform float height = 1.0; // the mesh's height
uniform float base : hint_range(0.0, 1.0) = 0.8; // width at the foot against the widest part (0 = pointed at both ends)
uniform float shoulder : hint_range(0.05, 0.95) = 0.3; // how far up the widest part sits
uniform float erupt : hint_range(0.0, 1.0) = 0.1; // fraction of the lifetime it needs to shoot out (0 = full size at once)
uniform float flash : hint_range(0.0, 1.0) = 0.06; // all white for this fraction of the lifetime
uniform float crumble_from : hint_range(0.0, 1.0) = 0.7; // fraction of the lifetime where it starts to break up (1 = never)
uniform float delay : hint_range(0.0, 0.9) = 0.0; // stays hidden for this fraction of the lifetime
uniform float spin = 0.0; // turns per second round its own axis
uniform float chunks = 6.0; // size of the pieces it crumbles into (pieces along its height)

varying float t;
varying float along;
varying vec3 pos;

void vertex() {
	float age = clamp(INSTANCE_CUSTOM.y / max(INSTANCE_CUSTOM.w, 0.001), 0.0, 1.0);
	t = clamp((age - delay) / (1.0 - delay), 0.0, 1.0);
	float row = VERTEX.y / height + 0.5; // 0 foot, 0.5 middle ring, 1 top ring
	float width = row < 0.25 ? base : (row < 0.75 ? 1.0 : 0.0);
	along = row < 0.75 ? row * 2.0 * shoulder : 1.0;
	float a = INSTANCE_CUSTOM.x + TIME * spin * TAU;
	vec2 xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xz * width;
	float k = erupt > 0.0 ? clamp(t / erupt, 0.0, 1.0) : 1.0;
	float grow = (1.0 - pow(1.0 - k, 3.0)) * step(delay, age);
	pos = vec3(xz.x, along * height, xz.y);
	VERTEX = pos * vec3(mix(0.5, 1.0, grow), 1.0, mix(0.5, 1.0, grow)) * grow;
}

float hash3(vec3 c) {
	return fract(sin(dot(c, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	float burn = clamp((t - crumble_from) / max(1.0 - crumble_from, 0.001), 0.0, 1.0);
	if (burn > 0.0 && hash3(floor(pos * chunks / height) + 0.5) + (1.0 - along) * 0.5 < burn * 1.5) {
		discard; // crumbles in chunks, the tip first
	}
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX))); // facet normal, view space
	n = n.z < 0.0 ? -n : n;
	float d = dot(n, normalize(vec3(-0.45, 0.55, 0.7))) + (along - 0.5) * 0.2; // tips catch more light
	vec3 col = d > 0.8 ? core.rgb : (d > 0.42 ? body.rgb : rim.rgb);
	ALBEDO = mix(col, core.rgb, step(t, flash) * step(0.0001, flash));
}
