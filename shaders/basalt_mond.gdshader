// Wegmarken aus Basalt (21.12., Max): stehen nachts als Mondsilhouette über der Dunkelheits-Maske
// (durchsichtiger Durchgang, render_priority nach der Maske), damit man sie auch ohne Laterne erkennt.
shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_always;
#define MOON

#include "res://shaders/basalt.gdshaderinc"
