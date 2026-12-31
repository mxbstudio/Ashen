// Glutlinie des Dorffeuers (RuneFx.vein): läuft als haarfeiner Riss durch den Boden. UV.x = m quer, UV.y = m entlang.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/rune_boden.gdshaderinc"
uniform float head = 0.0;     // m, so weit ist die Glut gelaufen
uniform float fade = 1.0;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	VERTEX.y -= senke(at);
}

void fragment() {
	vec4 e = relief(at);
	float wob = textureLod(noise_tex, at * 0.11, 2.0).r - 0.5;
	float fine = textureLod(noise_tex, at * 0.6, 1.0).r - 0.5;
	float x = UV.x + e.x + wob * 0.9 + fine * 0.12;
	float d = abs(x);
	float px = max(fwidth(at.x) + fwidth(at.y), 0.001) * 0.6;
	float w = 0.016;
	float side = abs(x - 0.10 - 0.05 * sin(UV.y * 1.7));   // zweiter, noch feinerer Riss daneben
	float edge = 1.0 - smoothstep(0.7, 1.0, abs(UV.x) / 1.1);
	vec3 s = vec3(clamp((w - d) / px + 0.5, 0.0, 1.0) * min(2.0 * w / px, 1.0), exp(-d * 26.0) * 0.8, exp(-d * 7.0) * 0.7 * edge);
	s.r += clamp((0.006 - side) / px + 0.5, 0.0, 1.0) * 0.5;
	float k = step(UV.y, head) * fade;
	float hot = k * (1.5 + 1.4 * exp(-(head - UV.y) * 0.55));
	ALBEDO = zeichen_glut(s, hot, texture(noise_tex, at * 0.3).r) * mix(e.z, 1.0, 0.7);
	ALPHA = clamp(s.r, 0.0, 1.0) * 0.4 * e.z * k;
}
