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

void fragment() {
	vec2 uv = floor(UV * (float(pixel_scale/2) * effect_scale) * pixel_mult) / (float(pixel_scale/2 - 1) * effect_scale * pixel_mult);
	vec2 pos = uv * 2.0 - 1.0;
	
	float radius = length(pos);
	float wave = sin((radius + COLOR.a) * PI * 1.3 - PI);
	
	float mask = max(1.0 - pow(radius, 2.0), 0.0);
	float value = max(wave * mask, 0.0);
	value = smoothstep(0.2, 1.0, value);
	
	
	vec3 color = mix(secondary_color, primary_color, floor(value * 5.0) / 4.0);
	color = mix(tertiary_color, color, COLOR.r);
	
	ALBEDO = color * emission;
	
	float alpha = sqrt(value);
	
	ALPHA = step(0.01, alpha);
}