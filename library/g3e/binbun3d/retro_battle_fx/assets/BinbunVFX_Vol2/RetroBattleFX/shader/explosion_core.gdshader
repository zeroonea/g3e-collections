shader_type spatial;
render_mode unshaded, blend_add;

group_uniforms Color;
uniform vec3 primary_color : source_color;
uniform float flash_emission = 8.0;

varying vec4 node_position_clip;

group_uniforms Shape;
uniform int pixel_scale : hint_range(4, 128, 1) = 16;
uniform vec2 effect_scale = vec2(1.0, 1.0);
uniform vec2 effect_scale_mult = vec2(1.0, 1.0);


void fragment() {
	vec2 uv = floor(UV * (float(pixel_scale) * effect_scale) * effect_scale_mult) / (float(pixel_scale) * effect_scale * effect_scale_mult - 1.0);
	vec2 pos = uv * 2.0 - 1.0;
	
	float radius = 1.0 - length(pos);
	float angle = atan(pos.x, pos.y);
	
	// streaks
	float streak_scroll = (TIME * 3.0) * (COLOR.g * 2.0 - 1.0);
	float streaks1 = sin((angle + COLOR.r) * 8.0 + streak_scroll);
	float streaks2 = sin((angle + COLOR.r) * 5.0 + streak_scroll);
	float streaks = max(1.0 - (streaks1 + streaks2), 0.0);
	
	// value
	float value = max(radius - streaks * 0.1 - COLOR.r, 0.0);
	value = smoothstep(0.1, 0.4, value);
	
	// color
	vec3 color = mix(vec3(1.0), primary_color, value);
	
	ALBEDO = color * flash_emission;
	
	ALPHA = value;
}