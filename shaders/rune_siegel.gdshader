// Bodensiegel: das Zeichen glimmt im Boden auf. Haarfeine Ringe mit Inschrift, feine Risse nach außen; die Glut läuft
// hinein und verlischt wieder in der Asche.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "rune_boden.gdshaderinc"
uniform sampler2D siegel : filter_linear_mipmap_anisotropic, repeat_disable;   // R Ringe, G Risse, B Fleck, A Umlauf
uniform sampler2D symbol : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float age = 0.0;
uniform float life = 1.6;
uniform float sweep = 0.30;   // s, bis Ring und Zeichen geschrieben sind
uniform float power = 1.0;
uniform float size = 5.0;     // m Kantenlänge

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	VERTEX.y -= senke(at);
}

vec3 zeichen(vec2 uv) {
	vec2 p = (uv - 0.5) * 1.55 + 0.5;
	return texture(symbol, feld(clamp(p, 0.002, 0.998))).rgb * step(max(abs(p.x - 0.5), abs(p.y - 0.5)), 0.498);
}

void fragment() {
	vec4 e = relief(at);
	vec2 uv = UV + (e.xy * mat2(normalize(MODEL_MATRIX[0].xz), normalize(MODEL_MATRIX[2].xz))) / size;
	vec4 s = texture(siegel, uv);
	vec3 z = zeichen(uv);
	z.r = smoothstep(0.45, 1.0, z.r);   // vergrößert, darum die Striche wieder schmaler
	float d = (s.r - 0.5) / 28.0;   // Anteil des Bildes, innen > 0
	float r = length(uv - 0.5) * 2.0;
	float n = texture(noise_tex, at * 0.33 + vec2(age * 0.04, -age * 0.06)).r;
	float fine = texture(noise_tex, at * 0.9).r;
	vec2 start = vec2(abs(s.a - 0.5) * 2.0, 1.0 - UV.y) * sweep;   // Ring schließt sich von einer Seite aus, das Zeichen füllt sich von unten
	vec2 since = age - start - (fine - 0.5) * 0.08;
	vec2 on = smoothstep(0.0, 0.18, since);
	vec2 hot = on * exp(-max(since, 0.0) * 1.9 / life) * (0.95 + 0.7 * exp(-max(since, 0.0) * 7.0)) * power * (0.75 + 0.5 * e.w);
	float px = max(length(vec2(dFdx(UV.x), dFdy(UV.y))), 0.0001);
	vec3 rune = vec3(clamp(d / px + 0.5, 0.0, 1.0), exp(min(d, 0.0) * 300.0), exp(min(d, 0.0) * 110.0) * 0.7) * smoothstep(0.0, 0.6, s.b);
	vec3 c = zeichen_glut(rune, hot.x, n) + zeichen_glut(z, hot.y, n);
	float a = s.b * smoothstep(0.0, sweep, age - r * sweep) * 0.22 * (0.5 + fine);   // Asche leicht verkohlt
	a = max(a, max(rune.r * on.x, z.r * on.y) * 0.6);
	float ch = smoothstep(0.0, 0.12, age - sweep * 0.8 - max(r - 0.66, 0.0) * 0.8);
	c += zeichen_glut(vec3(smoothstep(0.35, 0.9, s.g), s.g * 0.6, 0.0), ch * hot.x * 0.7, n);
	float out_t = 1.0 - smoothstep(life * 0.55, life, age + (fine - 0.5) * 0.6);
	ALBEDO = c * e.z * out_t;
	ALPHA = a * e.z * out_t;
}
