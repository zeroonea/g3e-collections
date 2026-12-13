// The bolt shader for every layer that is not a beam's "length" layer: beam_length is fixed at 1, the mesh's own length,
// so the layer takes no per-instance slot in the Compatibility renderer.
// What it draws, how to use it and its uniforms: bolt.gdshaderinc.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
const float beam_length = 1.0;
#include "res://g3e/squigglyfish/godot_elemental_spells_vfx_sfx_sampler/fx/shared/bolt.gdshaderinc"
