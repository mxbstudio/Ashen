// Sichelhieb: schwarze Aschesichel mit glühender Schneide. UV.x läuft den Bogen entlang, UV.y von innen nach außen.
// t 0 … 1: die Schneide fegt durch, dann frisst die Glut den Bogen vom Anfang her auf. smoke: Rauchfahne dahinter.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "asche_fx.gdshaderinc"
uniform float t = 0.0;
uniform float rate = 3.0;    // Dauer / Lauf der Front: so schnell fegt die Schneide
uniform float taper = 1.0;   // 1 Sichel mit Spitzen, 0 voller Kreis
uniform float smoke = 0.0;
uniform float len = 6.0;     // Bogenlänge (m), hält das Rauschen gleich grob

void fragment() {
	float x = UV.x;
	float n = texture(noise_tex, vec2(x * len * 0.06 - t * 0.3, UV.y * 0.5 + x * 0.1)).r;
	float fine = texture(noise_tex, vec2(x * len * 0.11 - t * 0.8, UV.y * 1.3 + x * 0.2)).r;
	float head = min(t * rate, 1.0) * 1.12;
	float w = mix(1.0, pow(max(sin(3.14159 * x), 0.0), 0.75), taper) * smoothstep(0.0, 0.12, head - x);
	float y = (UV.y - 1.0 + w) / max(w, 0.001);   // 0 innen, 1 Schneide
	float eat = smoothstep(0.42, 1.0, t) * 1.9 - x * 0.7 - fine * 0.5;   // > 0: verglüht
	if (y < 0.0 || eat > 0.0) {
		discard;
	}
	if (smoke > 0.5) {
		ALBEDO = vec3(0.075, 0.068, 0.064);
		ALPHA = smoothstep(0.35, 0.75, n + y * 0.3) * (1.0 - t) * 0.6 * smoothstep(0.0, 0.3, y);
	} else {
		float edge = smoothstep(0.74, 1.0, y + (fine - 0.5) * 0.3);
		float vein = smoothstep(0.55, 0.7, fine) * 0.62 * smoothstep(0.25, 0.8, y);
		float heat = max(edge * (1.05 - 0.45 * smoothstep(0.25, 0.9, t)), vein);
		heat = max(heat, smoothstep(-0.1, 0.0, eat) * 0.8);
		ALBEDO = glut(heat);
		ALPHA = clamp(smoothstep(0.1, 0.55, y + (n - 0.5) * 0.9) + edge, 0.0, 1.0);
	}
}
