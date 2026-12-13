// Toon VFX by Francisco Cidade. Licensed for use in your own projects, see LICENSE.txt.
// Shared helpers for the Toon VFX shaders.

float vfx_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vfx_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = vfx_hash(i);
	float b = vfx_hash(i + vec2(1.0, 0.0));
	float c = vfx_hash(i + vec2(0.0, 1.0));
	float d = vfx_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Two octaves, range 0..1.
float vfx_fbm(vec2 p) {
	return vfx_noise(p) * 0.65 + vfx_noise(p * 2.13 + 17.1) * 0.35;
}

vec2 vfx_rotate(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}
