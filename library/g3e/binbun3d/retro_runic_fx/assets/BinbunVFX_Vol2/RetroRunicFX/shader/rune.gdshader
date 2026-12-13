shader_type spatial;
render_mode unshaded, cull_disabled;

group_uniforms Color;
uniform vec3 primary_color : source_color = vec3(1.0, 0.85, 0.5);
uniform vec3 secondary_color : source_color = vec3(1.0, 0.5, 0.2);
uniform vec3 tertiary_color : source_color = vec3(0.7, 0.1, 0.0);
uniform float emission = 2.0;

group_uniforms Rune;
uniform int rune_seed = 0;
uniform float change_rate = 0.0;
uniform ivec2 rune_grid = ivec2(1, 1);
uniform float rune_size : hint_range(0.1, 1.0, 0.05) = 0.7;
uniform vec2 rune_scroll = vec2(0.0, 0.0);

group_uniforms Noise;
uniform sampler2D noise_texture;
uniform vec2 noise_scale = vec2(1.0);
uniform vec2 noise_scroll = vec2(0.0, 0.5);
uniform float noise_shape : hint_range(0.0, 8.0, 0.1) = 1.0;

group_uniforms Shape;
uniform vec3 wave_frequency = vec3(3.0);
uniform vec3 wave_strength = vec3(0.05, 0.1, 0.05);
uniform float wave_speed = 3.0;
uniform float wave_step = 1.0;

uniform int pixel_scale : hint_range(4, 128, 1) = 16;
uniform vec2 effect_scale = vec2(1.0, 1.0);
uniform vec2 effect_scale_mult = vec2(1.0, 1.0);

uniform bool billboard = false;

uniform bool particle = false;
uniform float open_amount : hint_range(0.0, 1.0, 0.05) = 1.0;

varying flat int instance_id;

const ivec4 RUNES[8] = {
	ivec4(0, 4, 8, 6), ivec4(0, 4, 8, 5),   // diagonal
	ivec4(0, 2, 8, 6),   // L via 2
	ivec4(0, 6, 8, 5),   // L via 6
	ivec4(2, 4, 6, 0), ivec4(2, 4, 6, 2),   // diagonal
	ivec4(2, 0, 6, 0),   // L via 0
	ivec4(2, 8, 6, 2)    // L via 8
};

const ivec2 DOTS[9] = {
	ivec2(0, 0),
	ivec2(1, 1),
	ivec2(2, 2),
	ivec2(0, 1),
	ivec2(1, 0),
	ivec2(0, 2),
	ivec2(2, 0),
	ivec2(1, 2),
	ivec2(2, 1)
};

float sd_segment(vec2 p, vec2 a, vec2 b, out float h) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

vec2 cell_pos(int i) {
	return (vec2(float(i % 3), float(i / 3)) - 1.0) * (rune_size * 0.5);
}

float rune_distance(vec2 p, ivec4 r) {
	
	vec2 a = cell_pos(r.x);
	vec2 m = cell_pos(r.y);
	vec2 b = cell_pos(r.z);
	
	float reveal = open_amount * 2.0;
	float d = 1e5;
	float h;
	
	float d1 = sd_segment(p, a, m, h);
	d = min(d, d1);
	
	float d2 = sd_segment(p, m, b, h);
	d = min(d, d2);
	
	return d;
}

float overlay(float base, float blend){
	float limit = step(0.5, base);
	return mix(2.0 * base * blend, 1.0 - 2.0 * (1.0 - base) * (1.0 - blend), limit);
}

void vertex(){
	if (billboard) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
				MAIN_CAM_INV_VIEW_MATRIX[0],
				MAIN_CAM_INV_VIEW_MATRIX[1],
				MAIN_CAM_INV_VIEW_MATRIX[2],
				MODEL_MATRIX[3]);
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
	
	instance_id = INSTANCE_ID;
	
	float wave_scroll = floor(TIME * wave_speed * wave_step) / wave_step;
	float wave_x = sin(UV.x * TAU * wave_frequency.x + wave_scroll);
	float wave_y = sin(UV.x * TAU * wave_frequency.y + wave_scroll);
	float wave_z = cos(UV.x * TAU * wave_frequency.z + wave_scroll);
	
	VERTEX += vec3(wave_x, wave_y, wave_z) * wave_strength;
}

void fragment() {
	vec2 effect_scaling = effect_scale * effect_scale_mult;
	vec2 pixels = float(pixel_scale) * effect_scaling;
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	
	
	// rune cell
	vec2 grid_uv = uv * vec2(rune_grid);
	vec2 cell = floor(grid_uv);
	vec2 p = ((fract(grid_uv) - 0.5) * effect_scaling) / vec2(rune_grid);
	p /= max(effect_scaling.x / float(rune_grid.x), effect_scaling.y / float(rune_grid.y));
	
	int seed = abs(rune_seed + int(cell.x) * 17 + int(cell.y) * 31 + int(floor(TIME * change_rate)) * 7);

	// rune distance
	ivec4 rune = RUNES[seed % 8];
	float d = rune_distance(p, rune);

	// dots
	vec2 dot_offset = (vec2(DOTS[rune.w]) - 1.0) / 4.0;
	float radius = length((fract(grid_uv) + dot_offset) * 2.0 - 1.0);
	
	// noise
	vec2 noise_uv = ((uv) * noise_scale + (noise_scroll * TIME));
	float noise = texture(noise_texture, noise_uv).r;
	noise = pow(noise, noise_shape);
	
	// value
	float dot_value = smoothstep(0.6, 0.0, radius);
	float stroke_value = smoothstep(0.2, 0.0, d);
	float value = max(stroke_value, dot_value);
	
	float decay = particle ? 1.0 - COLOR.a : 1.0 - open_amount;
	
	value = overlay(value, noise);
	value = clamp(value - decay, 0.0, 1.0);
	value = floor(value * 8.0) / 7.0;
	
	// color
	vec3 color = mix(secondary_color, primary_color, value);
	color = mix(color, tertiary_color, uv.y);
	
	ALBEDO = color * emission;
	ALPHA = value;
}
