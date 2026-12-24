// Bodensiegel: das Zeichen brennt sich in die Erde. Verkohlter Fleck, geschlagene Ringe mit Inschrift, Risse nach außen;
// die Glut läuft hinein, bricht weiß auf und kühlt zu schwarzer Kruste ab.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "rune.gdshaderinc"
uniform sampler2D siegel : filter_linear_mipmap, repeat_disable;   // R Ringe, G Risse, B Fleck, A Umlauf
uniform sampler2D symbol : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float age = 0.0;
uniform float life = 1.6;
uniform float sweep = 0.16;   // s, bis Ring und Zeichen geschrieben sind
uniform float power = 1.0;

vec3 zeichen(vec2 uv) {
	vec2 p = (uv - 0.5) * 1.55 + 0.5;
	return texture(symbol, feld(clamp(p, 0.002, 0.998))).rgb * step(max(abs(p.x - 0.5), abs(p.y - 0.5)), 0.498);
}

void fragment() {
	vec4 s = texture(siegel, UV);
	vec3 z = zeichen(UV);
	float d = (s.r - 0.5) / 14.0;
	float dx = (texture(siegel, UV + vec2(0.003, 0.0)).r - 0.5) / 14.0;
	float dy = (texture(siegel, UV + vec2(0.0, 0.003)).r - 0.5) / 14.0;
	float r = length(UV - 0.5) * 2.0;
	float n = texture(noise_tex, UV * 1.7 + vec2(age * 0.05, -age * 0.08)).r;
	float fine = texture(noise_tex, UV * 5.3).r;
	vec2 at = vec2(abs(s.a - 0.5) * 2.0, 1.0 - UV.y) * sweep;   // Ring schließt sich von einer Seite aus, das Zeichen füllt sich von unten
	vec2 since = age - at - (fine - 0.5) * 0.05;
	vec2 on = smoothstep(0.0, 0.10, since);
	vec2 hot = on * exp(-max(since, 0.0) * 2.4 / life) * (1.0 + exp(-max(since, 0.0) * 11.0)) * power;
	float out_t = 1.0 - smoothstep(life * 0.62, life, age + (fine - 0.5) * 0.7);
	// Erde: verkohlt, Kerbränder werfen Licht und Schatten
	float charr = s.b * smoothstep(0.0, sweep * 1.4, age - r * sweep) * (0.62 + 0.3 * fine);
	float edge = smoothstep(-0.010, 0.0, d) * (1.0 - smoothstep(0.0, 0.006, d));
	float slope = clamp((dx - d) * 260.0 - (dy - d) * 260.0, -1.0, 1.0);
	vec3 c = vec3(0.012, 0.010, 0.010) * charr + vec3(0.20, 0.17, 0.15) * edge * max(slope, 0.0) * on.x * 0.8;
	float a = max(charr, edge * 0.55 * on.x);
	vec3 rune = vec3(smoothstep(-0.0012, 0.0018, d), exp(min(d, 0.0) * 190.0), exp(min(d, 0.0) * 60.0) * 0.6) * smoothstep(0.0, 0.6, s.b);
	a = max(a, max(rune.r * on.x, z.r * on.y) * 0.9);
	c += zeichen_glut(rune, hot.x, n) + zeichen_glut(z, hot.y, n);
	// Risse
	float ct = age - sweep * 0.8 - max(r - 0.66, 0.0) * 0.35;
	float ch = smoothstep(0.0, 0.07, ct) * exp(-max(ct, 0.0) * 2.4 / life) * power;
	float cr = smoothstep(0.12, 0.6, s.g);
	c += glut(clamp(cr * ch * (0.7 + 0.7 * n), 0.0, 1.0)) * cr * 1.8 * step(0.02, ch) + vec3(0.45, 0.07, 0.01) * s.g * ch;
	a = max(a, cr * smoothstep(0.0, 0.07, ct) * 0.8);
	ALBEDO = c * out_t;
	ALPHA = a * out_t;
}
