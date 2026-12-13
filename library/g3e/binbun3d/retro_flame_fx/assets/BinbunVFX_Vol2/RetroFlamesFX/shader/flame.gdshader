shader_type spatial;
render_mode unshaded, blend_add;

group_uniforms Color;
uniform vec3 primary_color : source_color;
uniform vec3 secondary_color : source_color;
uniform vec3 tertiary_color : source_color;
uniform float emission = 2.0;

group_uniforms Noise;
uniform sampler2D noise_texture;
uniform vec2 noise_scale = vec2(1.0);
uniform vec2 noise_scroll = vec2(0.0, 0.5);
uniform float noise_shape : hint_range(0.0, 8.0, 0.1) = 1.0;

group_uniforms Shape;
uniform int pixel_scale : hint_range(4, 128, 1) = 16;
uniform vec2 effect_scale = vec2(1.0, 1.0);
uniform vec2 effect_scale_mult = vec2(1.0, 1.0);

void fragment() {
	vec2 uv = floor(UV * (float(pixel_scale) * effect_scale) * effect_scale_mult) / (float(pixel_scale) * effect_scale * effect_scale_mult - 1.0);
	vec2 pos = uv * 2.0 - 1.0;
	
	float radius = length(pos);
	float angle = atan(pos.x, pos.y) / TAU;
	
	// noise
	vec2 noise_uv = (uv * noise_scale + (noise_scroll * TIME)) + COLOR.r;
	float noise = texture(noise_texture, noise_uv).r;
	noise = pow(noise, noise_shape);
	
	// value
	float value =  (1.0 - radius) - (1.0 - noise);
	value = clamp(value- (1.0 - COLOR.a), 0.0, 1.0);
	
	// color
	vec3 color = mix(secondary_color, primary_color, value);
	color = mix(tertiary_color, color, COLOR.a);
	
	ALBEDO = color * emission;
	
	ALPHA = value;
}
