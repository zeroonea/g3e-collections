// Toon VFX by Francisco Cidade. Licensed for use in your own projects, see LICENSE.txt.
// Spark streak that points along the particle's velocity and turns to face the camera.
// Needs "Align Y" (particle_flag_align_y) on the ParticleProcessMaterial. Make the QuadMesh
// taller than wide; the particle alpha makes the streak thinner and shorter over its life.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;

group_uniforms colors;
/** Multiplies the particle color on the outside. */
uniform vec4 edge_color : source_color = vec4(1.0);
/** Color of the middle line. */
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 0.92, 1.0);
/** Per-effect color, set by the ToonVfx node. */
uniform vec4 tint : source_color = vec4(1.0);

group_uniforms shape;
/** Width of the middle line, as a part of the streak. */
uniform float core_size : hint_range(0.0, 1.0) = 0.45;
/** Where the widest point sits: 0 at the tail, 1 at the head. */
uniform float head_position : hint_range(0.0, 1.0) = 0.75;

void vertex() {
	vec3 pos = MODEL_MATRIX[3].xyz;
	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	vec3 to_camera = normalize(INV_VIEW_MATRIX[3].xyz - pos);
	vec3 side = cross(up, to_camera);
	if (length(side) < 0.001) {
		side = normalize(INV_VIEW_MATRIX[0].xyz);
	}
	side = normalize(side);
	vec3 facing = normalize(cross(side, up));
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	mat4 world = mat4(vec4(side * sx, 0.0), vec4(up * sy, 0.0), vec4(facing, 0.0), vec4(pos, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * world;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float life = clamp(COLOR.a, 0.0, 1.0);
	float x = abs(UV.x * 2.0 - 1.0);
	float y = 1.0 - UV.y;
	// Shorter from the tail as it dies.
	float tail = 1.0 - life;
	if (y < tail * head_position) {
		discard;
	}
	float t = y < head_position ? (y - tail * head_position) / max(head_position * (1.0 - tail), 0.001) : (1.0 - y) / (1.0 - head_position);
	float width = clamp(t, 0.0, 1.0) * mix(0.35, 1.0, life);
	if (x > width) {
		discard;
	}
	vec3 col = COLOR.rgb * edge_color.rgb * tint.rgb;
	if (x < width * core_size) {
		col = core_color.rgb;
	}
	ALBEDO = col;
}
