shader_type spatial;
render_mode unshaded, blend_add;

group_uniforms Color;
uniform vec3 primary_color : source_color = vec3(0.5, 0.85, 1.0);
uniform vec3 secondary_color : source_color = vec3(0.2, 0.5, 1.0);
uniform vec3 tertiary_color : source_color = vec3(0.0, 0.1, 0.7);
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

uniform float open_amount : hint_range(0.0, 1.0, 0.05) = 1.0;


float overlay(float base, float blend){
	float limit = step(0.5, base);
	return mix(2.0 * base * blend, 1.0 - 2.0 * (1.0 - base) * (1.0 - blend), limit);
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			MAIN_CAM_INV_VIEW_MATRIX[0],
			MAIN_CAM_INV_VIEW_MATRIX[1],
			MAIN_CAM_INV_VIEW_MATRIX[2],
			MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 pixels = float(pixel_scale) * effect_scale * effect_scale_mult;
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	
	float radius = 1.0 - length(uv * 2.0 - 1.0);
	
	// noise
	vec2 noise_uv = (uv * noise_scale + (noise_scroll * TIME));
	float noise = texture(noise_texture, noise_uv).r;
	noise = pow(noise, noise_shape);
	
	// value
	float value = radius;
	value = smoothstep(0.0, 1.0, value - (1.0 - noise) + value);
	value = clamp(value - (1.0 - open_amount), 0.0, 1.0);
	
	// color
	vec3 color = mix(secondary_color, primary_color, value);
	color = mix(color, tertiary_color, uv.y);
	
	ALBEDO = color * emission;
	
	// alpha
	float alpha = value;
	
	ALPHA = alpha;
}