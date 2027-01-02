// Glutsymbol, das um den Helden durch den Boden zieht (runes.gd): kalt nur eine feine Aschespur, mit fill glimmt es auf.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "rune_boden.gdshaderinc"
uniform sampler2D symbol : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float size = 1.0;     // m Kantenlänge des Felds

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	VERTEX.y -= senke(at);
}

void fragment() {
	vec4 e = relief(at);
	mat2 turn = mat2(normalize(MODEL_MATRIX[0].xz), normalize(MODEL_MATRIX[2].xz));
	vec3 s = texture(symbol, feld(clamp(UV + (e.xy * turn) / size, 0.002, 0.998))).rgb;
	float n = texture(noise_tex, at * 0.35 + vec2(TIME * 0.022, -TIME * 0.035)).r;
	float order = 0.82 - UV.y * 0.95 + UV.x * 0.10 + (n - 0.5) * 0.25;   // füllt sich von unten, mit weicher Front
	float lit = smoothstep(0.0, 0.30, fill * 1.45 - order);
	float seen = smoothstep(0.0, 0.5, heat);
	ALBEDO = zeichen_glut(s, heat * (0.75 + 0.5 * e.w), n) * lit * e.z * seen;
	ALPHA = clamp(s.r * 0.55 + s.g * 0.14, 0.0, 0.7) * e.z * seen;
}
