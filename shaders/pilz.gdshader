shader_type spatial;
// Pilze (scripts/look/mushrooms.gd): fleckiger Hut, vom Rand her aufgerissen.
render_mode cull_disabled, specular_schlick_ggx;
#include "res://shaders/pilz.gdshaderinc"
uniform sampler2D n : repeat_enable, filter_linear_mipmap;
void vertex(){ w=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment(){
	float a=texture(n,w.xz*1.3+w.y*1.1).r; float b=mix(texture(n,w.xz*2.6).r,texture(n,w.xy*2.6).r,0.5);
	vec3 col=COLOR.rgb*mix(0.75,2.0,a)*mix(0.5,2.0,smoothstep(0.25,0.75,b));
	float j=texture(n,vec2(UV.y+w.x*0.4,UV2.x*0.6+w.z*0.4)).r-0.5; float j2=texture(n,vec2(UV.y*4.0+w.z*0.7,UV2.x*2.2+w.x*0.7)).r-0.5;
	float e; float cr=crack(UV,UV2,j*2.6+j2*0.7,e);   // feine dunkle Adern; die leuchtenden Risse sind glatt
	float wart=smoothstep(0.62,0.7,texture(n,vec2(UV.y*1.5+w.x*0.1,UV2.x*0.9+w.z*0.1)).r)*UV2.y*(1.0-e);
	col=mix(col,vec3(0.2,0.17,0.13)*mix(0.5,1.5,b),wart*0.85);
	col*=1.0-0.75*e; col=mix(col,vec3(0.02,0.05,0.045),cr);
	ALBEDO=col;
	ROUGHNESS=mix(0.95,0.5,UV.x)-0.15*e*UV2.y+0.3*(b-0.5); SPECULAR=0.35;
}
