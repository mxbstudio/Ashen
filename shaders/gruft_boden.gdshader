// Boden der Gruft: Sechseck-Platten aus Basalt mit Fugen und Nässe, je Raum eigenes Material: Aschewehe (drift)
shader_type spatial;
uniform sampler2D top_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D nrm_tex : filter_linear_mipmap, repeat_enable;
uniform float wet = 0.4;
uniform float gain = 1.0;
uniform vec3 tint = vec3(0.95, 0.99, 1.06);
uniform vec4 drift = vec4(0.0);      // Mitte x, z · Halbmesser · Deckung: helle Asche liegt über Platten und Fugen
varying vec3 wp;
void vertex(){ wp = VERTEX; }
void fragment(){
	vec3 c = texture(top_tex, wp.xz/3.2 + COLOR.gb*7.0).rgb;
	float n = texture(noise_tex, wp.xz*0.07).r;
	float n2 = texture(noise_tex, wp.xz*0.31+0.3).g;
	float e = UV.x;
	float groove = 1.0 - smoothstep(0.015, 0.09, e - n2*0.05);
	c = mix(vec3(dot(c,vec3(0.333)))*0.0+vec3(0.16,0.165,0.175), c, 0.5);
	c *= tint * COLOR.r * 0.8;
	c *= mix(0.7, 1.1, smoothstep(0.25,0.75,n2));
	float pool = smoothstep(0.56 - wet*0.35, 0.62 - wet*0.35 + 0.06, n) * step(0.01, wet);
	c = mix(c, c*0.35, pool);
	c = mix(c, vec3(0.006,0.006,0.007), groove*0.95);
	float ash = 0.0;
	if (drift.w > 0.0) {
		ash = smoothstep(1.0, 0.45, length(wp.xz - drift.xy) / drift.z + (n - 0.5) * 0.9 + (n2 - 0.5) * 0.3) * drift.w;
		c = mix(c, vec3(0.098, 0.1, 0.106) * mix(0.55, 1.2, n2) * mix(1.0, 0.8, groove), ash);
	}
	ALBEDO = c * gain;
	pool *= 1.0 - ash;
	ROUGHNESS = mix(0.86 - 0.25*n2, 0.16, pool);
	SPECULAR = mix(0.35, 0.75, pool);
	NORMAL_MAP = texture(nrm_tex, wp.xz/3.2 + COLOR.gb*7.0).rgb;
	NORMAL_MAP_DEPTH = mix(0.55, 0.12, max(pool, ash * 0.8));
}
