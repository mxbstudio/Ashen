// Druckwelle aus Asche: ein niedriger, zerrissener Wall läuft nach außen, am Fuß glühend, und zerstäubt am Rand.
// Netz: Zylinder mit Halbmesser 1 oder der Umriss der Waben (ash_fx.wave), UV.x Winkel, UV.y Höhe. age in s, Tempo wie die Front im Boden.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "asche_fx.gdshaderinc"
uniform float age = 0.0;
uniform float delay = 0.0;
uniform float sweep = 0.2;
uniform float radius = 4.0;
uniform float height = 1.0;
varying float k;

void vertex() {
	k = (age - delay) / sweep;
	float shape = length(VERTEX.xz);   // Umriss: am Anfang rund, läuft in die Form der Waben
	float r = mix(1.0, shape, min(k, 1.0)) * radius * (min(k, 1.0) + 0.12 * (1.0 - exp(-max(k - 1.0, 0.0) * 0.5)));   // läuft weich aus
	float a = UV.x * 6.28318;
	float lean = UV.y * height * 0.45;
	float h = height * UV.y * (0.35 + 0.65 * smoothstep(0.0, 0.6, k)) * (1.0 + 0.25 * sin(a * 7.0) * sin(a * 3.0 + 1.0));
	VERTEX = vec3(cos(a) * (r + lean), h, sin(a) * (r + lean));
}

void fragment() {
	float out_t = max(k - 1.0, 0.0) * sweep / 0.4;   // 0 … 1 Zerstäuben
	if (k <= 0.0 || out_t >= 1.0) {
		discard;
	}
	float v = UV.y;
	float n = texture(noise_tex, vec2(UV.x * 3.0, v * 0.35 - age * 0.5)).r;
	float fine = texture(noise_tex, vec2(UV.x * 8.0, v * 0.8 - age * 1.2)).r;
	float m = n * 0.55 + fine * 0.45;
	float heat = (1.0 - smoothstep(0.0, 0.5, v + (fine - 0.5) * 0.5)) * (1.0 - out_t);
	ALBEDO = glut(heat) + vec3(0.12, 0.108, 0.1) * smoothstep(0.35, 0.65, fine) * (1.0 - heat);
	ALPHA = smoothstep(0.12 + 0.45 * v + 0.5 * out_t, 0.40 + 0.45 * v + 0.5 * out_t, m) * (1.0 - out_t) * 0.92 * smoothstep(0.0, 0.10, v + (fine - 0.4) * 0.15);
}
