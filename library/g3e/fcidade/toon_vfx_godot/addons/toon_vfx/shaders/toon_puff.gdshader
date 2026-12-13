// Toon VFX by Francisco Cidade. Licensed for use in your own projects, see LICENSE.txt.
// Cel-shaded puff for smoke, fire, dust and clouds. Use on the draw pass of a GPUParticles3D
// with a QuadMesh. The particle color (color ramp) tints the puff; its alpha dissolves the puff
// (alpha erosion): a hard cut through a field made of the puff's own roundness, the light
// direction and coarse noise, with a toon colour band along the cut. Fade the alpha to 0 at the
// end of the ramp instead of shrinking only.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;

#include "res://g3e/fcidade/toon_vfx_godot/addons/toon_vfx/shaders/toon_vfx.gdshaderinc"

group_uniforms colors;
/** Multiplies the particle color on the lit side. */
uniform vec4 lit_color : source_color = vec4(1.0);
/** Multiplies the particle color on the shadow side. */
uniform vec4 shadow_color : source_color = vec4(0.62, 0.6, 0.72, 1.0);
/** Color of the small highlight band; alpha is how much of it shows. */
uniform vec4 highlight_color : source_color = vec4(1.0, 1.0, 1.0, 0.0);
/** Ink line around the puff and around the holes. */
uniform vec4 outline_color : source_color = vec4(0.13, 0.1, 0.16, 1.0);
/** Per-effect color, set by the ToonVfx node. */
uniform vec4 tint : source_color = vec4(1.0);

group_uniforms shading;
/** Direction of the fake light in screen space (x right, y up). */
uniform vec2 light_direction = vec2(-0.55, 0.75);
/** How much of the puff is in shadow. 0 = none, 1 = all. */
uniform float shadow_amount : hint_range(0.0, 1.0) = 0.45;
/** Size of the highlight band. */
uniform float highlight_amount : hint_range(0.0, 1.0) = 0.15;
/** Width of the ink line. 0 turns it off. */
uniform float outline_width : hint_range(0.0, 0.3) = 0.0;

group_uniforms shape;
/** Wobble of the outer edge. */
uniform float edge_noise : hint_range(0.0, 1.0) = 0.3;
/** Size of the noise that breaks the edge and makes the holes. */
uniform float noise_scale : hint_range(0.5, 8.0) = 2.6;
/** How fast the edge boils over the particle's life. */
uniform float boil_speed : hint_range(0.0, 4.0) = 1.0;
/** Narrows the top of the puff into a flame tongue. 0 = round. */
uniform float taper : hint_range(0.0, 1.0) = 0.0;
/** Turn off to use the quad as it is (ground decals, trails). */
uniform bool billboard = true;

group_uniforms dissolve;
/** Size of the noise blobs that the dissolve cuts through. Low = few big bites, high = many small holes. */
uniform float dissolve_scale : hint_range(0.3, 6.0) = 1.2;
/** How much the dissolve eats from the rim inwards (1) instead of by noise only (0). */
uniform float dissolve_from_rim : hint_range(0.0, 1.0) = 0.6;
/** How much the shadow side goes first, so the lit side holds longest. */
uniform float dissolve_from_shadow : hint_range(0.0, 1.0) = 0.3;
/** Width of the colour band along the dissolve cut. 0 turns it off. */
uniform float dissolve_band : hint_range(0.0, 0.3) = 0.07;
/** Multiplies the puff color inside the band (darker than the puff reads as a rim). */
uniform vec4 dissolve_band_color : source_color = vec4(0.7, 0.66, 0.8, 1.0);

varying float v_seed;
varying float v_age;
varying float v_angle;

void vertex() {
	v_seed = fract(INSTANCE_CUSTOM.x * 3.17 + float(INSTANCE_ID) * 0.618);
	v_age = INSTANCE_CUSTOM.y;
	v_angle = INSTANCE_CUSTOM.x;
	if (billboard) {
		mat4 world = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
		world = world * mat4(vec4(cos(INSTANCE_CUSTOM.x), -sin(INSTANCE_CUSTOM.x), 0.0, 0.0), vec4(sin(INSTANCE_CUSTOM.x), cos(INSTANCE_CUSTOM.x), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
		MODELVIEW_MATRIX = VIEW_MATRIX * world;
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	// Light stays fixed on screen even when the particle spins.
	vec2 q = billboard ? vfx_rotate(p, -v_angle) : p;
	vec2 offset = vec2(v_seed * 37.0, v_seed * 91.0) + vec2(0.0, v_age * boil_speed);
	float n = vfx_fbm(p * noise_scale + offset);
	vec2 s = q;
	if (taper > 0.0) {
		s.x /= max(1.0 - taper * clamp(q.y * 0.5 + 0.5, 0.0, 1.0), 0.1);
	}
	float r = length(s) + (n - 0.5) * edge_noise;
	if (r > 1.0) {
		discard;
	}
	float erosion = clamp(1.0 - COLOR.a, 0.0, 1.0);
	// Dissolve field in 0..1: what survives longest has the highest value.
	float rim = clamp(1.0 - r, 0.0, 1.0);
	float lit = dot(normalize(q + vec2(0.0001)), normalize(light_direction)) * 0.5 + 0.5;
	lit = mix(0.5, lit, clamp(length(q) * 1.5, 0.0, 1.0));
	float blobs = smoothstep(0.22, 0.78, vfx_fbm(p * dissolve_scale + offset * 0.5 + 5.3));
	// Late in the dissolve the rim takes over, so the puff ends as one shrinking blob, not crumbs.
	float rim_weight = mix(dissolve_from_rim, 0.9, erosion * erosion);
	float field = (rim * rim_weight + blobs * (1.0 - rim_weight)) * (1.0 - dissolve_from_shadow * 0.5) + lit * dissolve_from_shadow * 0.5;
	// 0.9: the field rarely reaches 1, so a full-strength cut would end the puff before its alpha does.
	float keep = field - erosion * 0.9;
	if (keep < 0.0) {
		discard;
	}
	// The band only exists while the dissolve runs, so a full puff has no stray band pixels.
	float band = dissolve_band * step(0.001, erosion);
	vec2 sn = s / max(length(s), 1.0);
	vec3 normal = normalize(vec3(sn, sqrt(max(0.0, 1.0 - dot(sn, sn))) + 0.35));
	float ndl = dot(normal, normalize(vec3(light_direction, 0.55)));
	vec3 base = COLOR.rgb * tint.rgb;
	vec3 col = base * lit_color.rgb;
	float shadow_edge = mix(-1.0, 1.0, shadow_amount);
	if (ndl < shadow_edge + (n - 0.5) * 0.25) {
		col = base * shadow_color.rgb;
	} else if (ndl > 1.0 - highlight_amount) {
		col = mix(col, highlight_color.rgb, highlight_color.a);
	}
	if (keep < band) {
		col = base * dissolve_band_color.rgb;
	}
	// Ink only on the outer silhouette: ink along the cut turns small leftovers into black specks.
	if (outline_width > 0.0 && r > 1.0 - outline_width) {
		col = outline_color.rgb;
	}
	ALBEDO = col;
}
