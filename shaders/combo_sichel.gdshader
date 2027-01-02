// Aschesichel der Combos (skills/combo.gd): bleibt nach dem Hieb stehen, reißt sich los und fliegt. Auch der Schnittring.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "asche_fx.gdshaderinc"
uniform float born = 0.0;    // 0 … 1 entsteht
uniform float hot = 0.0;     // 0 schwebt glimmend, 1 fliegt weißglühend
uniform float eat = 0.0;     // 0 … 1 zerfällt
uniform float clock = 0.0;
uniform float full = 0.0;    // 1: geschlossener Ring statt Sichel
void fragment() {
	float x = UV.x;
	float n = texture(noise_tex, vec2(x * 0.5 + clock * 0.05, UV.y * 0.5 - clock * 0.5)).r;
	float fine = texture(noise_tex, vec2(x * 1.1, UV.y * 1.2 - clock * 1.1)).r;
	float w = mix(pow(max(sin(3.14159 * x), 0.0), 0.7), 1.0, full) * smoothstep(0.0, 0.15, born * 1.15 - x);
	float y = (UV.y - 1.0 + w) / max(w, 0.001);
	if (y < 0.0 || eat * 1.5 - fine * 0.7 - y * 0.3 > 0.0 && eat > 0.0) { discard; }
	float edge = smoothstep(0.8 - 0.25 * hot, 1.0, y + (fine - 0.5) * 0.25);
	float vein = smoothstep(0.52, 0.7, fine) * (0.5 + 0.4 * hot) * smoothstep(0.1, 0.8, y);
	float heat = max(edge * (0.72 + 0.4 * hot), vein);
	ALBEDO = glut(heat) * (1.0 + 0.5 * hot * edge);
	ALPHA = clamp(smoothstep(0.15, 0.6, y + (n - 0.5) * 0.9) * (0.75 + 0.2 * hot) + edge, 0.0, 1.0);
}
