shader_type spatial;
render_mode blend_add, unshaded;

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
uniform int pixel_scale : hint_range(4, 128, 1) = 16;
uniform vec2 effect_scale = vec2(2.0, 1.0);
uniform float pixel_mult = 1.0;
uniform float center_offset : hint_range(-0.99, 0.99, 0.01) = 0.5;

uniform float open_amount : hint_range(0.0, 1.0, 0.05) = 1.0;

void vertex() {
	vec3 x_axis = normalize(MODEL_MATRIX[0].xyz);
	vec3 to_cam = normalize(INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz);
	vec3 y_axis = normalize(cross(to_cam, x_axis));
	vec3 z_axis = cross(x_axis, y_axis);

	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(x_axis * length(MODEL_MATRIX[0].xyz), 0.0),
		vec4(y_axis * length(MODEL_MATRIX[1].xyz), 0.0),
		vec4(z_axis * length(MODEL_MATRIX[2].xyz), 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 uv = floor(UV * (float(pixel_scale) * effect_scale) * pixel_mult) / (float(pixel_scale) * effect_scale * pixel_mult - 1.0);
	vec2 pos = uv * 2.0 - 1.0;
	
	vec2 to_pos = pos - vec2(center_offset, 0.0);
	float dist = length(to_pos);
	float b = dist > 0.0 ? center_offset * to_pos.x / dist : 0.0;
	float edge_dist = -b + sqrt(b * b - center_offset * center_offset + 1.0);
	
	float radius = 1.0 - (dist / edge_dist);
	
	vec2 noise_uv = (uv * noise_scale + (noise_scroll * TIME));
	float noise = texture(noise_texture, noise_uv).r;
	noise = pow(noise, noise_shape);
	
	float value = clamp(radius - (1.0 - noise) + (radius * 2.0) - (1.0 - open_amount) * 3.0, 0.0, 1.0);
	
	vec3 color = mix(secondary_color, primary_color, value);
	color = mix(tertiary_color, color, uv.x * uv.x);
	
	ALBEDO = color * emission * 2.0;
	
	float alpha = value;
	float fresnel = smoothstep(0.0, 0.7, clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0));
	alpha *= fresnel;
	
	ALPHA = alpha;
}