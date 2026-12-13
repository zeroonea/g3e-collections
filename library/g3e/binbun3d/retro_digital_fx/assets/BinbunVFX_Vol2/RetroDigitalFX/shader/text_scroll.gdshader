shader_type canvas_item;

uniform sampler2D text_texture : filter_nearest;

uniform sampler2D noise_texture : filter_nearest;
uniform vec2 noise_scroll = vec2(0.0, 0.1);

uniform vec2 text_tile = vec2(16.0, 8.0);

void fragment() {
	vec2 noise_uv = floor(UV * text_tile) / text_tile;
	noise_uv = fract(noise_uv + TIME * noise_scroll);
	float noise = texture(noise_texture, noise_uv).r;
	noise = floor(noise * 10.0) / 10.0;
	
	vec2 coords = fract(UV * text_tile);
	coords = (coords / vec2(10.0, 1.0)) + vec2(noise, 0.0);
	
	vec4 text = texture(text_texture, coords);
	
	COLOR = text;
}
