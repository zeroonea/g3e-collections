shader_type spatial;
render_mode blend_add, unshaded, cull_disabled;

group_uniforms Color;
uniform vec3 primary_color : source_color;
uniform vec3 secondary_color : source_color;
uniform float emission = 2.0;

group_uniforms Noise;
uniform sampler2D noise_texture;
uniform vec2 noise_scale = vec2(1.0);
uniform vec2 noise_scroll = vec2(0.5, 0.0);
uniform float noise_shape : hint_range(0.0, 8.0, 0.1) = 1.0;

group_uniforms Shape;
uniform int pixel_scale : hint_range(4, 128, 1) = 16;
uniform vec2 effect_scale = vec2(1.0, 1.0);
uniform float pixel_mult = 1.0;

uniform float open_amount : hint_range(0.0, 1.0, 0.05) = 1.0;

void fragment() {
	vec2 uv = floor(UV * (float(pixel_scale) * effect_scale.y) * pixel_mult) / (float(pixel_scale) * effect_scale.y * pixel_mult - 1.0);
	vec2 pos = uv * 2.0 - 1.0;
	
	vec2 to_pos = pos - NORMAL.xy;
	float dist = length(to_pos);
	float b = dist > 0.0 ? dot(NORMAL.xy, to_pos) / dist : 0.0;
	float edge_dist = -b + sqrt(b * b - dot(NORMAL.xy, NORMAL.xy) + 1.0);
	
	float radius = 1.0 - (dist / edge_dist);
	float angle = atan(to_pos.x, to_pos.y)/PI;
	
	vec2 noise_uv = (vec2(radius * 0.5, angle) * noise_scale + (noise_scroll * TIME));
	float noise = texture(noise_texture, noise_uv).r;
	noise = pow(noise, noise_shape);
	
	float value = clamp(radius - (1.0 - noise) + (radius * 2.0) - (1.0 - open_amount) * 3.0, 0.0, 1.0);
	
	vec3 color = mix(secondary_color, primary_color, value);
	
	ALBEDO = color * emission;
	
	float alpha = value;
	float fresnel = smoothstep(0.7, 1.0, clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0));
	alpha *= fresnel;
	
	ALPHA = alpha;
}