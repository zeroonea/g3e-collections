shader_type spatial;
render_mode blend_add;

uniform sampler2D viewport_texture : filter_nearest;

group_uniforms Color;
uniform vec3 primary_color : source_color = vec3(0.5, 0.85, 1.0);
uniform vec3 secondary_color : source_color = vec3(0.2, 0.5, 1.0);
uniform vec3 tertiary_color : source_color = vec3(0.0, 0.1, 0.7);
uniform float emission = 2.0;

group_uniforms Noise;
uniform sampler2D noise_texture;
uniform vec2 noise_scale = vec2(1.0);
uniform vec2 noise_scroll = vec2(0.0, 0.1);
uniform float noise_shape : hint_range(0.0, 8.0, 0.1) = 1.0;

group_uniforms Shape;
uniform int pixel_scale : hint_range(4, 128, 1) = 16;
uniform vec2 effect_scale = vec2(1.0, 1.0);
uniform vec2 effect_scale_mult = vec2(1.0, 1.0);
uniform float open_amount : hint_range(0.0, 1.0, 0.05) = 1.0;

group_uniforms Scanlines;
uniform float scanline_strength = 0.1;
uniform float scanline_size = 8.0;
uniform float scanline_sscroll = 0.1;

group_uniforms Wobble;
uniform float wobble_strength = 0.05;
uniform float wobble_size = 1.0;
uniform float wobble_scroll = 0.2;

void fragment() {
	vec2 pixels = float(pixel_scale) * effect_scale * effect_scale_mult;
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	
	float snapped_time = floor(TIME * 16.0) / 16.0;
	
	// Jitter
	float wobble = (sin((uv.y + TIME * wobble_scroll) * TAU * wobble_size) / effect_scale.x) * wobble_strength;
	
	// noise
	vec2 noise_uv = (uv * noise_scale + (noise_scroll * TIME));
	float noise = texture(noise_texture, noise_uv).r;
	noise = pow(noise, noise_shape);
	
	// value
	vec2 border_uv = max(abs(uv * 2.0 - 1.0) * effect_scale - (effect_scale - 1.0), 0.0);
	float border = max(border_uv.x, border_uv.y);
	float border_value = pow(border, 8.0);
	
	vec2 viewport_uv = uv + vec2(wobble, 0.0);
	vec4 viewport = texture(viewport_texture, viewport_uv) * (1.0 - pow(border, 1.0));
	float viewport_value = (viewport.r + viewport.g + viewport.b) / 3.0;
	
	float value = (viewport_value + border_value);
	
	// scanline
	float scanlines = sin((uv.y + TIME * scanline_sscroll) * TAU * scanline_size);
	value += scanlines * scanline_strength - (1.0 - noise) * 0.4;
	value = max(value - (1.0 - open_amount) * 2.0 , 0.0);
	
	// color
	vec3 color = mix(secondary_color, primary_color, value);
	
	ALBEDO = color * emission;
	//ALBEDO = vec3(wobble);
	ALPHA = value;
}