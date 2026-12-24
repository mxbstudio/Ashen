// Bodensiegel: das Zeichen brennt sich in die Erde. Verkohlter Fleck, geschlagene Ringe mit Inschrift, Risse nach außen;
// die Glut läuft hinein, bricht weiß auf und kühlt zu schwarzer Kruste ab.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "rune.gdshaderinc"
uniform sampler2D siegel : filter_linear_mipmap, repeat_disable;   // R Ringe, G Risse, B Fleck, A Umlauf
uniform float age = 0.0;
uniform float life = 1.6;
uniform float sweep = 0.16;   // s, bis Ring und Zeichen geschrieben sind
uniform float power = 1.0;

float zeichen(vec2 uv, out float order) {
	vec2 p = (uv - 0.5) * 2.05 + 0.5;
	order = 1.0;
	if (min(min(p.x, p.y), min(1.0 - p.x, 1.0 - p.y)) < 0.02) {
		return -0.2;
	}
	vec4 k = texture(kerbe, (p + vec2(mod(cell, 3.0), floor(cell / 3.0))) / 3.0);
	order = k.a;
	return (k.b - 0.5) / 3.2 / 2.05;
}

void fragment() {
	vec4 s = texture(siegel, UV);
	float order;
	float g = zeichen(UV, order);
	float ring = (s.r - 0.5) / 14.0;
	float o2;
	float dx = max(zeichen(UV + vec2(0.003, 0.0), o2), (texture(siegel, UV + vec2(0.003, 0.0)).r - 0.5) / 14.0);
	float dy = max(zeichen(UV + vec2(0.0, 0.003), o2), (texture(siegel, UV + vec2(0.0, 0.003)).r - 0.5) / 14.0);
	float d = max(g, ring);
	float r = length(UV - 0.5) * 2.0;
	float n = texture(noise_tex, UV * 1.7 + vec2(age * 0.05, -age * 0.08)).r;
	float fine = texture(noise_tex, UV * 5.3).r;
	float at = g > ring ? order * sweep : abs(s.a - 0.5) * 2.0 * sweep;   // Ring schließt sich von einer Seite aus
	float since = age - at - (fine - 0.5) * 0.05;
	float on = smoothstep(0.0, 0.04, since);
	float cool = exp(-max(since, 0.0) * 2.4 / life);
	float hot = on * cool * (1.0 + exp(-max(since, 0.0) * 11.0)) * power;
	float out_t = 1.0 - smoothstep(life * 0.62, life, age + (fine - 0.5) * 0.7);
	// Erde: verkohlt, Kerbränder werfen Licht und Schatten
	float charr = s.b * smoothstep(0.0, sweep * 1.4, age - r * sweep) * (0.62 + 0.3 * fine);
	float edge = smoothstep(-0.010, 0.0, d) * (1.0 - smoothstep(0.0, 0.006, d));
	float slope = clamp((dx - d) * 260.0 - (dy - d) * 260.0, -1.0, 1.0);
	vec3 c = vec3(0.012, 0.010, 0.010) * charr + vec3(0.20, 0.17, 0.15) * edge * max(slope, 0.0) * on * 0.8;
	float a = max(charr, edge * 0.55 * on);
	float deep = smoothstep(-0.0015, 0.0085, d);
	vec3 lava = schmelze(deep, hot, n) * step(0.02, deep) * smoothstep(0.02, 0.25, hot);
	a = max(a, deep * on * 0.96);
	c = mix(c, lava, clamp(deep * 1.4, 0.0, 1.0) * on) + schein(max(-d, 0.0) * 1.5, hot) * on * (0.5 + 0.9 * n) * 0.8 * smoothstep(0.0, 0.6, s.b);
	// Risse
	float ct = age - sweep * 0.8 - max(r - 0.66, 0.0) * 0.35;
	float ch = smoothstep(0.0, 0.07, ct) * exp(-max(ct, 0.0) * 2.4 / life) * power;
	float cr = smoothstep(0.12, 0.6, s.g);
	c += glut(clamp(cr * ch * (0.7 + 0.7 * n), 0.0, 1.0)) * cr * 1.8 * step(0.02, ch) + mix(vec3(0.45, 0.07, 0.01), vec3(0.24, 0.21, 0.15), pale) * s.g * ch;
	a = max(a, cr * smoothstep(0.0, 0.07, ct) * 0.8);
	ALBEDO = c * out_t;
	ALPHA = a * out_t;
}
