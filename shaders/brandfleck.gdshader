// Boden, der bis zum Morgen weiterglimmt (builds/pyre.gd): verkohlter Fleck, in dessen Rissen die Glut langsam wandert.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/rune_boden.gdshaderinc"
uniform float grow = 1.0;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	VERTEX.y -= senke(at);
}

void fragment() {
	vec4 e = relief(at);
	vec2 q = (UV - 0.5) * 2.0;
	float edge = texture(noise_tex, at * 0.21).r * 0.55 + textureLod(noise_tex, at * 0.7, 1.0).r * 0.2;
	float body = smoothstep(0.0, 0.30, grow * 0.95 - length(q) - edge * 0.55 + 0.12);
	vec2 p = at + e.xy * 3.0;
	float a = abs(textureLod(noise_tex, p * 0.33, 1.0).r - 0.5);   // Risse: wo zwei Rauschfelder ihre Mitte kreuzen
	float b = abs(textureLod(noise_tex, p.yx * 0.47 + 0.37, 1.0).r - 0.5);
	float d = min(a, b * 1.2);
	float drift = texture(noise_tex, at * 0.16 + vec2(TIME * 0.018, -TIME * 0.012)).r;
	vec3 s = vec3(smoothstep(0.022, 0.006, d), smoothstep(0.075, 0.0, d), smoothstep(0.2, 0.0, d)) * body;
	ALBEDO = zeichen_glut(s, 0.5 + 1.4 * drift, drift) * mix(e.z, 1.0, 0.5);
	ALPHA = body * 0.62;
}
