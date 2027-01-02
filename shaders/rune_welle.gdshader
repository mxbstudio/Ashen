// Der Schlag einer Rune läuft als hauchdünne Glutlinie nach außen durch den Boden, zwei schwächere folgen ihr.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "rune_boden.gdshaderinc"
uniform float age = 0.0;
uniform float life = 0.9;
uniform float radius = 4.0;
uniform bool inward = false;
uniform float size = 8.0;     // m Kantenlänge des Netzes

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	VERTEX.y -= senke(at);
}

void fragment() {
	vec4 e = relief(at);
	vec2 q = (UV - 0.5) * size + e.xy;
	float n = textureLod(noise_tex, at * 0.10, 3.0).r;
	float r = length(q) + (n - 0.5) * 0.45;
	float k = age / life;
	float front = radius * (1.0 - pow(1.0 - min(k, 1.0), 2.6));
	front = inward ? radius - front : front;
	float px = max(fwidth(r), 0.001);
	vec3 s = vec3(0.0);
	for (int i = 0; i < 3; i++) {
		float d = abs(r - front * (1.0 - 0.10 * float(i)) + 0.05 * float(i));
		float w = (0.011 - 0.003 * float(i));
		s += vec3(clamp((w - d) / px + 0.5, 0.0, 1.0) * min(2.0 * w / px, 1.0), exp(-d * 38.0) * 0.7, exp(-d * 10.0) * 0.6) * (1.0 - 0.33 * float(i));
	}
	float torn = smoothstep(0.30, 0.55, texture(noise_tex, at * 0.5 + 0.3).g + 0.25 * (1.0 - k));   // reißt stellenweise ab
	float hot = heat * pow(1.0 - min(k, 1.0), 1.3) * smoothstep(0.0, 0.06, k);
	ALBEDO = zeichen_glut(s, hot, n) * e.z * torn;
	ALPHA = clamp(s.r, 0.0, 1.0) * 0.4 * e.z * torn * smoothstep(0.0, 0.3, hot);
}
