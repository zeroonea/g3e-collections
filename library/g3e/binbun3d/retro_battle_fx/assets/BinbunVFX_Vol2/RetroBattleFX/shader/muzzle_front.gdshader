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
uniform vec2 noise_scroll = vec2(0.5, 0.0);
uniform float noise_shape : hint_range(0.0, 8.0, 0.1) = 1.0;

group_uniforms Shape;
uniform float streaks_frequency_1 = 8.0;
uniform float streaks_frequency_2 = 5.0;
uniform int pixel_scale : hint_range(4, 128, 1) = 16;
uniform vec2 effect_scale = vec2(1.0, 1.0);
uniform vec2 effect_scale_mult = vec2(1.0, 1.0);

uniform float open_amount : hint_range(0.0, 1.0, 0.05) = 1.0;

vec2 sample_coords(vec2 pos) {
	vec2 coords = vec2(atan(pos.x, pos.y)/PI, 1.0 - length(pos));
	
	return coords;
}

void fragment() {
	vec2 uv = floor(UV * (float(pixel_scale) * effect_scale.y) * effect_scale_mult) / (float(pixel_scale) * effect_scale.y * effect_scale_mult - 1.0);
	vec2 pos = uv * 2.0 - 1.0;
	
	// coords
	vec2 coords1 = sample_coords(pos * 2.0);
	vec2 coords2 = sample_coords(pos);
	
	float radius = coords1.y;
	float angle = coords1.x;
	
	// noise
	vec2 noise_uv = (vec2(radius * 0.5, angle) * noise_scale + (noise_scroll * TIME));
	float noise = texture(noise_texture, noise_uv).r;
	noise = pow(noise, noise_shape);
	
	
	float streaks1 = sin(coords2.x * PI * streaks_frequency_1 + TIME * 3.0);
	float streaks2 = sin(coords2.x * PI * streaks_frequency_2 + TIME * 2.0);
	float streaks = max(streaks1 * streaks2 - (1.0 - coords2.y) - (1.0 - open_amount), 0.0);
	
	// value
	float value = clamp(radius - (1.0 - noise) + (radius * 2.0) - (1.0 - open_amount) * 3.0, 0.0, 1.0);
	value = max(clamp(value, 0.0, 1.0), streaks);
	
	// color
	vec3 color = mix(secondary_color, primary_color, value);
	color = mix(color, tertiary_color, 1.0 - coords2.y);
	
	ALBEDO = color * emission;
	
	float alpha = value;
	float fresnel = smoothstep(0.0, 1.0, clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0));
	alpha *= fresnel;
	
	ALPHA = alpha;
}