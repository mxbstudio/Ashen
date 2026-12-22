// Strahl: fahler Kern in einem Mantel aus schwarzer Asche. UV.y läuft den Strahl entlang, UV.x quer.
// t 0 … 1: schießt vor, schwillt kurz an und reißt dann von der Quelle her ab.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "asche_fx.gdshaderinc"
uniform float t = 0.0;
uniform float len = 12.0;
uniform float rate = 4.0;    // Dauer / Lauf der Front

void fragment() {
	float s = UV.y * len;
	float a = abs(UV.x * 2.0 - 1.0);
	float side = UV.x * 2.0 - 1.0 + 0.10 * sin(s * 1.7 - TIME * 22.0);
	float n = texture(noise_tex, vec2(s * 0.10 - TIME * 1.9, side * 0.30 + s * 0.03)).r;
	float fine = texture(noise_tex, vec2(s * 0.28 - TIME * 3.4, side * 0.45 + 0.5)).r;
	float front = min(t * rate, 1.0) * (len + 1.6);
	float back = smoothstep(0.68, 1.0, t) * (len + 2.0);
	float tip = smoothstep(0.0, 1.6, front - s) * smoothstep(0.0, 2.6, s - back + 2.6 * step(back, 0.01));
	float swell = (0.8 + 0.5 * smoothstep(0.5, 0.66, t)) * tip;
	float core = 0.19 * swell + (fine - 0.5) * 0.2 * tip;
	float mantle = smoothstep(0.42, 0.56, n + 0.42 * swell - a * 0.75) * step(0.01, tip) * (1.0 - smoothstep(0.75, 1.0, a));
	float hot = 1.0 - smoothstep(core * 0.3, core + 0.16, a);
	float seam = smoothstep(0.55, 0.7, fine) * (1.0 - smoothstep(0.2, 0.75, a)) * 0.6;
	float heat = max(hot * step(0.01, tip) * (0.72 + 0.5 * fine), seam);
	vec3 ash = vec3(0.13, 0.115, 0.105) * smoothstep(0.4, 0.68, n) * smoothstep(0.1, 0.5, a);   // fahle Schwaden
	ALBEDO = glut(heat) + ash * (1.0 - heat);
	ALPHA = clamp(max(mantle * 0.92, hot * step(0.02, core)), 0.0, 1.0);
}
