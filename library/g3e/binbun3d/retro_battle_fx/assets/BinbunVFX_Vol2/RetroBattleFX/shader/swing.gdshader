shader_type spatial;
render_mode unshaded, blend_add, cull_disabled;

group_uniforms Color;
uniform vec3 primary_color : source_color;
uniform vec3 secondary_color : source_color;
uniform vec3 tertiary_color : source_color;
uniform float emission = 2.0;

group_uniforms Noise;
uniform sampler2D noise_texture;
uniform vec2 noise_scale = vec2(1.0);
uniform vec2 noise_scroll = vec2(0.8, 0.2);
uniform float noise_shape : hint_range(0.0, 8.0, 0.1) = 1.0;

group_uniforms Shape;
uniform int pixel_scale : hint_range(4, 128, 1) = 16;
uniform vec2 effect_scale = vec2(3.0, 3.0);
uniform vec2 effect_scale_mult = vec2(1.0, 1.0);
uniform vec2 center_offset = vec2(0.0,0.0);

uniform float decay : hint_range(0.0, 1.0, 0.01) = 0.5;

vec2 sample_coords(vec2 uv) {
	vec2 pos = uv * 2.0 - 1.0;
	
	vec2 to_pos = pos - center_offset;
	float dist = length(to_pos);
	float b = dist > 0.0 ? dot(center_offset, to_pos) / dist : 0.0;
	float edge_dist = -b + sqrt(b * b - dot(center_offset, center_offset) + 1.0);
	
	float radius = 1.0 - (dist / edge_dist);
	float angle = atan(to_pos.x, to_pos.y)/PI;
	
	return vec2(angle, radius);
}

void fragment() {
	vec2 uv = floor(UV * (float(pixel_scale) * effect_scale * effect_scale_mult)) / (float(pixel_scale) * effect_scale * effect_scale_mult - 1.0);
	
	// coords
	vec2 coords = sample_coords(uv);
	float angle = coords.x;
	float radius = coords.y;
	
	// noise
	vec2 noise_uv = coords + noise_scroll * TIME;
	float noise = texture(noise_texture, noise_uv).r;
	noise = pow(noise, noise_shape);
	
	// mask
	float swing_decay = (decay * PI - (PI / 2.0));
	float mask_angle = (angle + swing_decay);
	float mask = smoothstep(0.3, 0.7, abs(mask_angle));
	
	float tail_mask = 1.0 - smoothstep(swing_decay - 0.5, swing_decay + 0.5, -angle);
	
	// value
	float value = sin(radius * TAU);
	value = value - mask;
	value = (value - (1.0 - noise)) + value - tail_mask;
	value *= smoothstep(0.0, 1.0, 1.0 - abs(angle));
	value = clamp(value, 0.0, 1.0);
	value = floor(value * 4.0) / 3.0;
	
	// color
	vec3 color = mix(secondary_color, primary_color, value);
	color = mix(color, tertiary_color, tail_mask);
	
	ALBEDO = color * emission;
	
	ALPHA = value;
}