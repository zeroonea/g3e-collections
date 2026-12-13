shader_type spatial;
render_mode unshaded, blend_add, cull_disabled;

uniform float decay : hint_range(0.0, 1.0, 0.05) = 0.0;

void fragment() {
	float value = pow(UV.y * 2.0, 4.0);
	float mask = smoothstep(0.8, 1.0, UV.y * 2.0);
	value = max((value - mask) * (1.0 - decay), 0.0);
	
	ALBEDO = vec3(value);
}