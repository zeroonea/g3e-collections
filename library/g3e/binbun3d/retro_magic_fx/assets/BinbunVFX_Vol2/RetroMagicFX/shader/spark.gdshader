shader_type spatial;
render_mode blend_add, unshaded, cull_disabled;

group_uniforms Color;
uniform vec3 primary_color : source_color;
uniform vec3 secondary_color : source_color;
uniform vec3 tertiary_color : source_color;
uniform float emission = 2.0;

uniform int pixel_scale : hint_range(4, 128, 1) = 16;
uniform float pixel_mult = 1.0;

void vertex() {
	// Called for every vertex the material is visible on.
}

void fragment() {
	vec2 uv = floor(UV * (float(pixel_scale)) * pixel_mult) / (float(pixel_scale - 1) * pixel_mult);
	vec2 pos = uv * 2.0 - 1.0;
	
	float radius = 1.0 - length(pos);
	
	float value = max(radius - COLOR.a, 0.0);
	
	vec3 color = mix(secondary_color, primary_color, value);
	
	ALBEDO = color * emission;
	
	ALPHA = value;
}

//void light() {
//	// Called for every pixel for every light affecting the material.
//	// Uncomment to replace the default light processing function with this one.
//}
