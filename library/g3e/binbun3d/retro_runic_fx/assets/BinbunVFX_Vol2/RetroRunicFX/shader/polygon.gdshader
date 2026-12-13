shader_type spatial;
render_mode blend_add, unshaded;

group_uniforms Color;
uniform vec3 primary_color : source_color = vec3(1.0, 0.85, 0.5);
uniform vec3 secondary_color : source_color = vec3(1.0, 0.5, 0.2);
uniform vec3 tertiary_color : source_color = vec3(0.7, 0.1, 0.0);
uniform float emission = 2.0;

group_uniforms Rings;
uniform float ring1_radius = 0.8;
uniform float ring2_radius = 0.3;

group_uniforms Star;
uniform int star_points = 8;
uniform float star_skip = 2.0;
uniform float star_radius = 0.7;
uniform float star_scroll = 0.4;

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

float sd_segment(vec2 p, vec2 a, vec2 b, out float h) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

float star_distance(vec2 p, float r) {
	float d = 1e5;
	float scroll = TIME * star_scroll;
	for (int i = 0; i < int(star_points); i++) {
		float a0 = TAU * float(i) / float(star_points) + PI * 0.5;
		float a1 = TAU * (float(i) + star_skip) / float(star_points) + PI * 0.5;
		float h;
		d = min(d, sd_segment(p, star_radius * vec2(cos(a0 + scroll), sin(a0 + scroll)), star_radius * vec2(cos(a1 + scroll), sin(a1 + scroll)), h));
	}
	return d;
}

void fragment() {
	vec2 pixels = float(pixel_scale) * effect_scale * effect_scale_mult;
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	vec2 pos = uv * 2.0 - 1.0;
	
	float radius = length(pos);
	float angle = atan(pos.x, pos.y) / PI;
	
	// noise
	vec2 noise_uv = (vec2(angle, radius) * noise_scale - (noise_scroll * TIME));
	float noise = texture(noise_texture, noise_uv).r;
	noise = pow(noise, noise_shape);
	
	// value
	float ring1 = smoothstep(0.95, 1.0, 1.0 - abs(radius / ring1_radius - 1.0));
	float ring2 = smoothstep(0.9, 1.0, 1.0 - abs(radius / ring2_radius - 1.0));
	float value = smoothstep(0.95, 1.0, 1.0 - star_distance(pos, radius));
	value = value - (1.0 - noise);
	value = clamp((value + ring1 + ring2 - (1.0 - open_amount)) * open_amount, 0.0, 1.0);
	
	// color
	vec3 color = mix(secondary_color, primary_color, value);
	color = mix(color, tertiary_color, radius);
	
	ALBEDO = color * emission;
	
	ALPHA = value;
}
