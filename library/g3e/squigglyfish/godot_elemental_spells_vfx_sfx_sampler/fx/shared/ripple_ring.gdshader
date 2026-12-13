// Clean, hard-edged ripple ring that lies on a surface: a three-band crest with an
// optional dark trough trailing inside it, and a solid disc on its first frames.
// Put it on a horizontal PlaneMesh a few cm above the floor (1-particle layer, use
// local_coords). No depth fade: it is meant to lie on geometry. Stack a few with
// rising `delay` and falling `reach` for staggered ripples. `ticks` adds short radial
// dashes just outside the crest.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://g3e/squigglyfish/godot_elemental_spells_vfx_sfx_sampler/fx/shared/ripple.gdshaderinc"
