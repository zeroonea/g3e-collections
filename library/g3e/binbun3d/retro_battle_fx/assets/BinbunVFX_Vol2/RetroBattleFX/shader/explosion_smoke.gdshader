shader_type spatial;
render_mode unshaded;

group_uniforms Color;
uniform vec3 primary_color : source_color;
uniform vec3 secondary_color : source_color;
uniform vec3 tertiary_color : source_color;
uniform float emission = 2.0;
uniform float flash_emission = 8.0;

group_uniforms Noise;
uniform sampler2D noise_texture;
uniform vec2 noise_scale = vec2(1.0);
uniform vec2 noise_scroll = vec2(0.0, 0.2);
uniform float noise_shape : hint_range(0.0, 8.0, 0.1) = 1.0;

group_uniforms Shape;
uniform int pixel_scale : hint_range(4, 128, 1) = 16;
uniform vec2 effect_scale = vec2(1.0, 1.0);
uniform vec2 effect_scale_mult = vec2(1.0, 1.0);

group_uniforms Transparency;
uniform float proximity_fade_distance : hint_range(0.0, 32.0, 0.1) = 1.0;
uniform sampler2D depth_texture : hint_depth_texture;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			MAIN_CAM_INV_VIEW_MATRIX[0],
			MAIN_CAM_INV_VIEW_MATRIX[1],
			MAIN_CAM_INV_VIEW_MATRIX[2],
			MODEL_MATRIX[3]);
}

void fragment() {
	vec2 uv = floor(UV * (float(pixel_scale) * effect_scale) * effect_scale_mult) / (float(pixel_scale) * effect_scale * effect_scale_mult - 1.0);
	vec2 pos = uv * 2.0 - 1.0;
	
	float radius = 1.0 - length(pos);
	
	// noise
	float noise_offset = (atan(NORMAL.x, NORMAL.z) / PI);
	
	vec2 base_noise_uv = (uv - vec2(noise_offset, 0.0));
	vec2 noise_uv = (base_noise_uv * noise_scale + (noise_scroll * TIME)) + COLOR.r;
	float noise = texture(noise_texture, noise_uv).r;
	noise = pow(noise, noise_shape);
	
	// value
	float value_decay = pow(1.0 - COLOR.a, 4.0);
	
	float value = ((radius * 3.0) - (1.0 - noise)) / 2.0;
	value = value - value_decay - COLOR.r * 0.5;
	value = floor(value * 4.0) / 3.0; 
	value = clamp(value, 0.0, 1.0);
	
	// color
	float flash_decay = smoothstep(0.8, 1.0, COLOR.a);
	float base_emission = mix(emission, flash_emission, flash_decay);
	
	vec3 color = mix(secondary_color, primary_color, value);
	float color_decay = floor(clamp(1.0 - noise + smoothstep(1.0, 0.2, COLOR.a) + COLOR.r * 0.5, 0.0, 1.0) * 3.0) / 3.0;
	color = mix(color * base_emission, tertiary_color, color_decay);
	
	ALBEDO = color;
	//ALBEDO = vec3(noise_offset);
	
	// alpha
	float alpha = value;
	
	// Proximity Fade: Enabled
	float proximity_depth_tex = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	vec4 ndc = OUTPUT_IS_SRGB ? vec4(vec3(SCREEN_UV, proximity_depth_tex) * 2.0 - 1.0, 1.0) : vec4(SCREEN_UV * 2.0 - 1.0, proximity_depth_tex, 1.0);
	vec4 proximity_view_pos = INV_PROJECTION_MATRIX * ndc;
	proximity_view_pos.xyz /= proximity_view_pos.w;
	alpha *= clamp(floor((1.0 - smoothstep(proximity_view_pos.z + proximity_fade_distance, proximity_view_pos.z, VERTEX.z)) * 4.0) / 3.0, 0.0, 1.0);
	
	ALPHA = alpha;
	
	// normal
	float z = radius;
	vec3 n = normalize(vec3(pos.x, -pos.y, z));
	
	NORMAL = n;
}
