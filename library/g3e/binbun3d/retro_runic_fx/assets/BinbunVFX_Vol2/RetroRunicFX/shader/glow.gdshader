shader_type spatial;
render_mode blend_add, unshaded;

group_uniforms Color;
uniform vec3 primary_color : source_color = vec3(1.0, 0.85, 0.5);
uniform vec3 secondary_color : source_color = vec3(1.0, 0.5, 0.2);
uniform vec3 tertiary_color : source_color = vec3(0.7, 0.1, 0.0);
uniform float emission = 2.0;

group_uniforms Shape;
uniform int pixel_scale : hint_range(4, 128, 1) = 16;
uniform vec2 effect_scale = vec2(1.0, 1.0);
uniform vec2 effect_scale_mult = vec2(1.0, 1.0);

uniform float open_amount : hint_range(0.0, 1.0, 0.05) = 1.0;

group_uniforms Transparency;
uniform float proximity_fade_distance : hint_range(0.0, 32.0, 0.1) = 2.0;
uniform sampler2D depth_texture : hint_depth_texture;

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
	
	// value
	float value = radius;
	value = smoothstep(0.0, 1.0, value);
	value = clamp(value - (1.0 - open_amount), 0.0, 1.0);
	
	// color
	vec3 color = mix(secondary_color, primary_color, value);
	color = mix(color, tertiary_color, uv.y);
	
	ALBEDO = color * emission;
	
	// alpha
	float alpha = value;
	
	// Proximity Fade: Enabled
	float proximity_depth_tex = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	vec4 ndc = OUTPUT_IS_SRGB ? vec4(vec3(SCREEN_UV, proximity_depth_tex) * 2.0 - 1.0, 1.0) : vec4(SCREEN_UV * 2.0 - 1.0, proximity_depth_tex, 1.0);
	vec4 proximity_view_pos = INV_PROJECTION_MATRIX * ndc;
	proximity_view_pos.xyz /= proximity_view_pos.w;
	alpha *= clamp(1.0 - smoothstep(proximity_view_pos.z + proximity_fade_distance, proximity_view_pos.z, VERTEX.z), 0.0, 1.0);
	
	ALPHA = alpha * 0.2;
}