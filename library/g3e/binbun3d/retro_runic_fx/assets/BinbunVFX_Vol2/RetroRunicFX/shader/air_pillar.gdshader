shader_type spatial;
render_mode unshaded, blend_add;

group_uniforms Color;
uniform vec3 primary_color : source_color = vec3(1.0, 0.85, 0.5);
uniform vec3 secondary_color : source_color = vec3(1.0, 0.5, 0.2);
uniform vec3 tertiary_color : source_color = vec3(0.7, 0.1, 0.0);
uniform float emission = 2.0;
uniform float emission_mult = 1.0;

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
			vec4(normalize(cross(vec3(0.0, 1.0, 0.0), MAIN_CAM_INV_VIEW_MATRIX[2].xyz)), 0.0),
			vec4(0.0, 1.0, 0.0, 0.0),
			vec4(normalize(cross(MAIN_CAM_INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
			MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}


void fragment() {
	vec2 effect_scaling = effect_scale * effect_scale_mult;
	vec2 pixels = float(pixel_scale) * effect_scaling;
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	
	// noise
	vec2 noise_uv = (uv * noise_scale + (noise_scroll * TIME));
	float noise = texture(noise_texture, noise_uv).r;
	noise = pow(noise, noise_shape);
	
	// value
	float mask = sin(uv.x * PI);
	float value = pow(1.0 - abs(uv.y * 2.0 - 1.0), 2.0) *  mask;
	value = overlay(value, noise);
	value = clamp(value - (1.0 - open_amount), 0.0, 1.0);
	
	// color
	vec3 color = mix(secondary_color, primary_color, noise);
	color = mix(tertiary_color, color, value);
	
	ALBEDO = color * emission * emission_mult;
	
	ALPHA = value;
}