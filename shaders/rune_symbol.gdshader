// Glutsymbol, das um den Helden über den Boden kreist (runes.gd): kalt nur eine feine Aschespur, mit fill zieht die Glut hinein.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "rune.gdshaderinc"
uniform sampler2D symbol : filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec3 s = texture(symbol, feld(UV)).rgb;
	float n = texture(noise_tex, UV * 0.45 + vec2(TIME * 0.022, -TIME * 0.035)).r;
	float order = 0.82 - UV.y * 0.95 + UV.x * 0.10 + (n - 0.5) * 0.25;   // füllt sich von unten, mit weicher Front
	float lit = smoothstep(0.0, 0.30, fill * 1.45 - order);
	float seen = smoothstep(0.0, 0.5, heat);
	vec3 cold = s.r * vec3(0.10, 0.030, 0.014);
	ALBEDO = (cold * (1.0 - lit) + zeichen_glut(s, heat, n) * lit) * seen;
	ALPHA = clamp(s.r * 0.85 + s.g * 0.30 + s.b * 0.22, 0.0, 0.92) * seen;
}
