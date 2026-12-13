shader_type spatial;

group_uniforms Color;
uniform vec3 primary_color : source_color;
uniform vec3 secondary_color : source_color;
uniform vec3 tertiary_color : source_color;
uniform float emission = 2.0;

group_uniforms Shape;
uniform float streaks_frequency_1 = 7.0;
uniform float streaks_frequency_2 = 4.0;
uniform int pixel_scale : hint_range(4, 128, 1) = 16;
uniform vec2 effect_scale = vec2(1.0, 1.0);
uniform vec2 effect_scale_mult = vec2(1.0, 1.0);

void fragment() {
	vec2 uv = floor(UV * (float(pixel_scale) * effect_scale) * effect_scale_mult) / (float(pixel_scale) * effect_scale * effect_scale_mult - 1.0);
	vec2 pos = uv * 2.0 - 1.0;
	
	float radius = length(pos);
	float angle = atan(pos.x, pos.y);
	
	float streaks1 = sin((angle + COLOR.r) * streaks_frequency_1 + TIME * 3.0);
	float streaks2 = sin((angle - COLOR.r) * streaks_frequency_2 + TIME * 3.0);
	float streaks = streaks1 + streaks2;
	
	float value = (streaks + 2.0) - radius * 4.0;
	
	float decay = 1.0 - clamp((1.0 - radius) - 1.0 + (COLOR.a * 2.0), 0.0, 1.0);
	value = max(value, (1.0 - radius - 0.2) * 0.2);
	value = clamp(value * decay, 0.0, 1.0);
	
	// color
	vec3 color = mix(secondary_color, primary_color, value);
	color = mix(color, tertiary_color, radius);
	
	ALBEDO = color * emission;
	
	ALPHA = value;
}
