// Wegmarken (22.12., Max' Midjourney-Bilder): gemaltes Bild wie look_prop, aber über der Dunkelheits-Maske
// gezeichnet (durchsichtiger Durchgang, render_priority nach der Maske) – nachts als Silhouette im Mondlicht.
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_always;
#define OVER

#include "res://shaders/look_prop.gdshaderinc"
