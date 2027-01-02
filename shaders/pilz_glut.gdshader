shader_type spatial;
// Pilze: türkises Leuchten in Rissen, Lamellen und Augenhöhlen (COLOR.a), über der Dunkelheit gezeichnet.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "res://shaders/pilz.gdshaderinc"
uniform vec3 c=vec3(0.18,0.62,0.52);
varying float ph;
void vertex(){ w=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; vec3 o=MODEL_MATRIX[3].xyz; ph=o.x*1.7+o.z*2.3; VERTEX+=NORMAL*0.002; }
void fragment(){ float e; float cr=crack(UV,UV2,1.65,e); float p=0.82+0.18*sin(TIME*1.1+ph); ALBEDO=c*max(COLOR.a,cr*cr*0.95+e*e*0.07)*p; ALPHA=1.0; }
