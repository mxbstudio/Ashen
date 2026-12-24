// Glutsymbol, das um den Helden über den Boden kreist (runes.gd): kalt nur ein verkohlter Umriss, mit fill läuft Glut hinein.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "rune.gdshaderinc"

void fragment() {
	vec2 p = (UV - 0.5) * 1.5 + 0.5;   // Rand für den Schein
	float edge = min(min(p.x, p.y), min(1.0 - p.x, 1.0 - p.y));
	vec4 k = texture(kerbe, feld(clamp(p, 0.01, 0.99)));
	float d = (k.b - 0.5) / 3.2 + min(edge, 0.0);
	float n = texture(noise_tex, UV * 1.3 + vec2(TIME * 0.05, -TIME * 0.09)).r;
	float lit = fill > 0.0 ? smoothstep(-0.03, 0.03, fill * 1.06 - k.a - 0.03) : 0.0;
	float deep = smoothstep(-0.003, 0.012, d);
	float rim = smoothstep(-0.006, 0.0, d) * (1.0 - smoothstep(0.004, 0.014, d));
	float h = heat * (0.85 + 0.3 * n);
	vec3 cold = vec3(0.012, 0.010, 0.010) + vec3(0.16, 0.022, 0.004) * rim;   // glimmender Saum
	float far = 1.0 - smoothstep(0.30, 0.49, length(UV - 0.5));
	ALBEDO = deep * mix(cold, lava(d, h, n, UV), lit) + schein(max(-d, 0.0), h) * lit * far * (1.0 - deep) * 0.8;
	ALPHA = max(deep * mix(0.75, 0.97, lit), 0.45 * far * smoothstep(-0.06, 0.0, d));
}
