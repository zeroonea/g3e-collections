shader_type spatial;
render_mode blend_add, unshaded, cull_disabled;

group_uniforms Color;
uniform vec3 primary_color : source_color;
uniform vec3 secondary_color : source_color;
uniform vec3 tertiary_color : source_color;
uniform float emission = 2.0;

group_uniforms Noise;
uniform sampler2D noise_texture;
uniform vec2 noise_scale = vec2(1.0);
uniform vec2 noise_scroll = vec2(0.0, 0.2);
uniform float noise_shape : hint_range(0.0, 8.0, 0.1) = 1.0;

group_uniforms Shape;
uniform int pixel_scale : hint_range(4, 128, 1) = 16;
uniform vec2 effect_scale = vec2(1.0, 1.0);
uniform vec2 effect_scale_mult = vec2(1.0, 1.0);
uniform float pixel_mult = 3.0; 

uniform float open_amount : hint_range(0.0, 1.0, 0.05) = 1.0;

void fragment() {
	vec2 uv = floor(UV * (float(pixel_scale) * effect_scale * effect_scale_mult) * pixel_mult) / (float(pixel_scale) * effect_scale * effect_scale_mult * pixel_mult - 1.0);
	
	float mask = uv.y * 2.0;
	
	vec2 noise_uv = (uv * noise_scale + (noise_scroll * TIME));
	float noise = texture(noise_texture, noise_uv).r;
	noise = pow(noise, noise_shape);
	noise = floor(noise * 8.0) / 7.0;
	float value = clamp(smoothstep(0.0, 0.8, noise * mask) + pow(mask, 4.0), 0.0, 1.0);
	value = max(value - (1.0 - open_amount), 0.0);
	
	vec3 color = mix(secondary_color, primary_color, noise);
	color = mix(tertiary_color, color, mask);
	
	ALBEDO = color * 0.5 * emission;
	
	ALPHA = value;
}