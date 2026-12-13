shader_type spatial;
render_mode unshaded;

group_uniforms Color;
uniform vec3 primary_color : source_color;
uniform vec3 secondary_color : source_color;
uniform vec3 tertiary_color : source_color;
uniform float emission = 2.0;

uniform int pixel_scale : hint_range(4, 128, 1) = 16;
uniform vec2 effect_scale = vec2(1.0);
uniform float pixel_mult = 1.0;
uniform float streak_scale = 5.0;
uniform float streak_scroll = 2.0;
uniform float streak_twist : hint_range(-32.0, 32.0, 0.1) = 0.0;

void fragment() {
	vec2 uv = floor(UV * (float(pixel_scale) * effect_scale * pixel_mult)) / (float(pixel_scale - 1) * effect_scale * pixel_mult); 
	
	vec2 center_uv = uv * 2.0 - 1.0;
	float angle = atan(center_uv.x, center_uv.y);
	float radius = max(length(center_uv), 0.0);
	
	float streaks1 = sin((angle + COLOR.g) * (streak_scale) + (TIME * streak_scroll) + (radius * streak_twist));
	float streaks2 = sin(angle * (streak_scale * 1.4) + (TIME * streak_scroll * 0.5) + (radius * streak_twist));
	float streaks = streaks1 + streaks2;
	
	float decay = clamp(((1.0 - radius) - 1.0) + COLOR.a, 0.0, 1.0);
	
	float value = streaks + (1.0 - radius) * 2.0;
	value = clamp(value - radius - decay * 6.0, 0.0, 1.0);
	
	vec3 color = mix(secondary_color, primary_color, floor(value * 5.0) / 4.0);
	
	ALBEDO = color * emission;
	ALPHA = value;
}