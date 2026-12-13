shader_type spatial;
render_mode unshaded, blend_add, cull_disabled;

group_uniforms Color;
uniform vec3 primary_color : source_color;
uniform float flash_emission = 8.0;

group_uniforms Shape;
uniform float streaks_frequency_1 = 16.0;
uniform float streaks_frequency_2 = 11.0;
uniform int pixel_scale : hint_range(4, 128, 1) = 16;
uniform vec2 effect_scale = vec2(1.0, 1.0);
uniform vec2 effect_scale_mult = vec2(3.0, 3.0);

void fragment() {
	vec2 uv = floor(UV * (float(pixel_scale) * effect_scale) * effect_scale_mult) / (float(pixel_scale) * effect_scale * effect_scale_mult - 1.0);
	vec2 pos = uv * 2.0 - 1.0;
	
	float radius = length(pos) + COLOR.r * 0.5;
	float angle = atan(pos.x, pos.y);
	
	float streaks1 = sin(angle * streaks_frequency_1 + TIME * 3.0);
	float streaks2 = sin(angle * streaks_frequency_2 + TIME * 3.0);
	float streaks = streaks1 + streaks2;
	
	float value = streaks - radius * 2.0;
	
	float decay = 1.0 - clamp((1.0 - radius) - 1.0 + (COLOR.a * 2.0), 0.0, 1.0);
	value = clamp(value * decay, 0.0, 1.0);
	
	// color
	vec3 color = mix(vec3(1.0), primary_color, value);
	
	ALBEDO = color * flash_emission;
	
	ALPHA = value;
}