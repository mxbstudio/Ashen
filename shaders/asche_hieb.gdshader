// Sichelhieb: schmale, scharfe Schneide mit kurzem Schweif, der Boden darunter bleibt frei. UV.x läuft den Bogen entlang, UV.y von innen nach außen.
// t 0 … 1: die Schneide fegt durch und verglüht vom Anfang her. smoke: dünne Rauchfahne dahinter.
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
	float back = head - x;   // 0 an der Spitze des Hiebs, wächst nach hinten
	float w = mix(1.0, pow(max(sin(3.14159 * x), 0.0), 0.75), taper) * smoothstep(0.0, 0.05, back);
	w *= mix(0.30 + 0.70 * exp(-back * 3.2), 1.0, smoke);   // Schweif läuft schmal aus
	float y = (UV.y - 1.0 + w) / max(w, 0.001);   // 0 innen, 1 Schneide
	float eat = smoothstep(0.34, 1.0, t) * 1.9 - x * 0.7 - fine * 0.45;   // > 0: verglüht
	if (y < 0.0 || eat > 0.0) {
		discard;
	}
	if (smoke > 0.5) {
		ALBEDO = vec3(0.075, 0.068, 0.064);
		ALPHA = smoothstep(0.35, 0.75, n + y * 0.3) * (1.0 - t) * 0.3 * smoothstep(0.0, 0.5, y);
	} else {
		float young = exp(-back * 2.6);   // frisch geschnitten: weißglühend
		float edge = smoothstep(0.80, 0.97, y);
		float core = smoothstep(0.90, 0.98, y) * (0.55 + 0.45 * young);
		float wisp = smoothstep(0.35, 0.75, n * 0.55 + y * 0.6 - 0.12);   // feine Fäden nach innen
		float cool = 1.0 - smoothstep(0.2, 0.85, t);
		float heat = max(max(edge * mix(0.62, 0.95, young), core * 1.05), wisp * y * (0.35 + 0.4 * young));
		ALBEDO = glut(heat * mix(0.55, 1.0, cool)) + vec3(0.55, 0.42, 0.28) * core * young * (1.0 - 0.6 * pale);
		ALPHA = clamp(edge + wisp * y * y * (0.25 + 0.6 * young), 0.0, 1.0) * mix(0.5, 1.0, cool);
	}
}
