shader_type spatial;
render_mode unshaded, blend_add;

group_uniforms Color;
uniform vec3 primary_color : source_color = vec3(0.5, 0.85, 1.0);
uniform vec3 secondary_color : source_color = vec3(0.2, 0.5, 1.0);
uniform vec3 tertiary_color : source_color = vec3(0.0, 0.1, 0.7);
uniform float emission = 2.0;

group_uniforms Noise;
uniform sampler2D noise_texture;
uniform vec2 noise_scale = vec2(1.0);
uniform vec2 noise_scroll = vec2(0.5, 0.0);
uniform float noise_shape : hint_range(0.0, 8.0, 0.1) = 1.0;

group_uniforms Shape;
uniform float scanner_degrees : hint_range(0.0, 180.0, 1.0) = 90.0;
uniform int pixel_scale : hint_range(4, 128, 1) = 16;
uniform vec2 effect_scale = vec2(2.0, 2.0);
uniform vec2 effect_scale_mult = vec2(1.0, 2.0);

uniform float open_amount : hint_range(0.0, 1.0, 0.05) = 1.0;

group_uniforms Scanlines;
uniform float scanline_strength = 0.5;
uniform float scanline_size = 8.0;
uniform float scanline_scroll = 0.4;

float overlay(float base, float blend){
	float limit = step(0.5, base);
	return mix(2.0 * base * blend, 1.0 - 2.0 * (1.0 - base) * (1.0 - blend), limit);
}

void fragment() {
	vec2 pixels = float(pixel_scale) * effect_scale * effect_scale_mult;
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	
	vec2 pos = (uv * 2.0 - vec2(0.0, 1.0)) / vec2(2.0, 1.0);
	
	float radius = length(pos);
	float angle = atan(pos.x, pos.y)/PI;
	
	// edges
	float deg = (1.0 - (scanner_degrees / 180.0) * open_amount);
	
	float angle_base = (1.0 - abs(angle * 2.0 - 1.0) - deg) * radius * PI;
	float radius_base = radius * 2.0 - 1.0;
	
	float angle_abs = abs(angle_base);
	float radius_abs = abs(radius_base);
	
	float radius_mask = max(radius_abs, -angle_base);
	float angle_mask = max(angle_abs, radius_base);
	
	float corner = smoothstep(0.5, 0.0, sqrt(angle_abs) + sqrt(radius_abs));
	
	float mask = min(angle_mask, radius_mask);
	
	// noise
	vec2 noise_uv = (uv * noise_scale * vec2(2.0, 4.0) - (noise_scroll * TIME));
	float noise = texture(noise_texture, noise_uv).r;
	noise = pow(noise, noise_shape);
	
	// value
	float value = smoothstep(0.04, 0.0, mask);
	value = value - (1.0 - noise) * 0.5;
	value = value + corner;
	
	float inside = step(0.0, angle_base) * step(radius_base, 0.0) * radius;
	
	inside = max(inside - (1.0 - noise) * 0.5 + inside, 0.0);
	inside = floor(inside * 8.0) / 7.0;
	
	value = max(value, inside * 0.4) * pow(radius * 2.0, 1.0);
	
	// scanlines
	float scanlines = sin((radius - TIME * scanline_scroll) * TAU * scanline_size) * scanline_strength;
	
	value *= 1.0 + scanlines;
	
	
	value = clamp(value * open_amount, 0.0, 1.0);
	
	// color
	vec3 color = mix(secondary_color, primary_color, value);
	color = mix(tertiary_color, color, radius);
	
	
	ALBEDO = color * emission;
	ALPHA = value;
}