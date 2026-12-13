shader_type spatial;
render_mode unshaded, blend_add;

uniform float emission = 2.0;

uniform float decay : hint_range(0.0, 1.0, 0.05) = 0.0;

uniform int pixel_scale : hint_range(4, 128, 1) = 16;
uniform vec2 effect_scale = vec2(1.0);
uniform vec2 effect_scale_mult = vec2(1.0, 1.0);

uniform bool billboard = true;

void vertex() {
	if(billboard){
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
				MAIN_CAM_INV_VIEW_MATRIX[0],
				MAIN_CAM_INV_VIEW_MATRIX[1],
				MAIN_CAM_INV_VIEW_MATRIX[2],
				MODEL_MATRIX[3]);
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

void fragment() {
	vec2 uv = floor(UV * (float(pixel_scale) * effect_scale * effect_scale_mult)) / (float(pixel_scale) * effect_scale * effect_scale_mult - 1.0); 
	
	vec2 center_uv = uv * 2.0 - 1.0;
	float angle = atan(center_uv.x, center_uv.y);
	float radius = max(length(center_uv), 0.0);
	
	float value = smoothstep(decay * 2.0 - 1.0, 1.0, radius);
	value -= step(0.8 + decay * 0.2, radius);
	value = clamp(floor(value * 8.0) / 8.0, 0.0, 1.0);
	
	ALBEDO = vec3(emission);
	ALPHA = value;
}