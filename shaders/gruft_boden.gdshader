// Boden der Gruft: Sechseck-Platten aus rauem Stein mit Fugen und Pfützen, je Raum eigenes Material: Aschewehe (drift).
// Was sich im Wasser spiegelt, zeichnet gruft_spiegel.gdshader darüber.
shader_type spatial;
uniform float gain = 1.0;
uniform vec3 tint = vec3(0.95, 0.99, 1.06);
#include "res://shaders/gruft_nass.gdshaderinc"
varying vec3 wp;
void vertex(){ wp = VERTEX; }
void fragment(){
	float n = texture(noise_tex, wp.xz*0.07).r;
	float n2 = texture(noise_tex, wp.xz*0.31+0.3).g;
	vec4 q = texture(stone_tex, wp.xz / 3.4 + COLOR.gb * 7.0);
	float groove = 1.0 - smoothstep(0.015, 0.09, UV.x - n2*0.05);
	vec3 c = mix(vec3(0.16,0.165,0.175), vec3(0.34, 0.345, 0.35) * (0.15 + 1.3 * q.a), 0.5);
	c *= tint * COLOR.r * 0.84;
	c *= mix(0.7, 1.1, smoothstep(0.25,0.75,n2));
	float pool = pool_at(n, n2, q.b, groove);
	groove *= 1.0 - pool;
	c = mix(c, c*0.35, pool);
	c = mix(c, vec3(0.006,0.006,0.007), groove*0.95);
	float ash = ash_at(wp.xz, n, n2);
	c = mix(c, vec3(0.098, 0.1, 0.106) * mix(0.55, 1.2, n2) * mix(1.0, 0.8, groove), ash);
	ALBEDO = c * gain;
	pool *= 1.0 - ash;
	ROUGHNESS = mix(mix(0.42, 0.85, ash), 0.10, pool);
	SPECULAR = mix(0.6, 1.0, pool);
	NORMAL_MAP = vec3(q.rg, 1.0);
	NORMAL_MAP_DEPTH = mix(0.9, 0.03, max(pool, ash * 0.8));
}
