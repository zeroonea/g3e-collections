shader_type spatial;
render_mode unshaded, blend_add;

group_uniforms Color;
uniform vec3 primary_color : source_color = vec3(1.0, 0.85, 0.5);
uniform vec3 secondary_color : source_color = vec3(1.0, 0.5, 0.2);
uniform vec3 tertiary_color : source_color = vec3(0.7, 0.1, 0.0);
uniform float emission = 2.0;

group_uniforms Shape;
uniform int pixel_scale : hint_range(4, 128, 1) = 16;
uniform vec2 effect_scale = vec2(1.0, 1.0);
uniform vec2 effect_scale_mult = vec2(1.0, 1.0);

uniform float open_amount : hint_range(0.0, 1.0, 0.05) = 1.0;

void fragment() {
	vec2 effect_scaling = effect_scale * effect_scale_mult;
	vec2 pixels = float(pixel_scale) * effect_scaling;
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	
	float radius = 1.0 - length(uv * 2.0 - 1.0);
	
	// value
	float value = clamp(radius, 0.0, 1.0);
	value = pow(value, 2.0);
	value = clamp(value - (1.0 - open_amount), 0.0, 1.0);
	
	float wave = sin(radius * TAU + TIME) * 0.5 + 0.5;
	
	// color
	vec3 wave_color = mix(secondary_color, tertiary_color, wave);
	vec3 color = mix(wave_color, primary_color, value);
	
	ALBEDO = color * emission;
	
	ALPHA = value;
}