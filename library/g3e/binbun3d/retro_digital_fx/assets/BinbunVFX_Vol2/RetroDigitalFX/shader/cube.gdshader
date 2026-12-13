shader_type spatial;
render_mode unshaded, blend_add, cull_disabled;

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

void vertex() {
	VERTEX += NORMAL * COLOR.b;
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
	vec2 abs_uv = abs(uv * 2.0 - 1.0);
	float value = max(abs_uv.x, abs_uv.y);
	value = value * 2.0 - 1.0;
	value = clamp(value - noise + value * 0.5 - (1.0 - COLOR.a), 0.0, 1.0);
	
	// color
	vec3 color = mix(secondary_color, primary_color, value);
	if(!FRONT_FACING) {
		color = mix(tertiary_color, secondary_color, value);
	}
	
	color = mix(color, tertiary_color, 1.0 - COLOR.a);
	
	ALBEDO = color * emission;
	
	ALPHA = value;
}