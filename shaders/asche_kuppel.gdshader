// Aschekuppel: Schleier aus treibender Asche mit glimmendem Saum; Treffer (hit_dir, flash) brennen einen Fleck
// hinein, der als Ring über die Kuppel läuft. Netz: Halbkugel mit Radius 1.
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;
#include "asche_fx.gdshaderinc"
uniform float strength = 1.0;
uniform float flash = 0.0;
uniform vec3 hit_dir = vec3(0.0, 1.0, 0.0);
varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	if (lp.y < 0.001 && length(lp.xz) < 0.98) {
		discard;
	}
	float a = atan(lp.z, lp.x) / 6.28318;
	float n = texture(noise_tex, vec2(a * 2.0 + lp.y * 0.6 - TIME * 0.10, lp.y * 0.5 - TIME * 0.06)).r;
	float fine = texture(noise_tex, vec2(a * 5.0 + lp.y * 1.4 - TIME * 0.22, lp.y * 1.3)).r;
	float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
	float veil = smoothstep(0.44, 0.6, n * 0.5 + fine * 0.5);
	float d = distance(normalize(lp), normalize(hit_dir));
	float spot = flash * (1.0 - smoothstep(0.0, 0.45, d)) + 0.7 * flash * (1.0 - smoothstep(0.0, 0.16, abs(d - (1.0 - flash) * 1.6)));
	float heat = f * (0.5 + 0.6 * fine) + smoothstep(0.58, 0.68, fine) * veil * 0.45 + spot * (0.6 + 0.6 * fine);
	heat += (1.0 - smoothstep(0.0, 0.05, lp.y)) * 0.45;
	ALBEDO = glut(clamp(heat, 0.0, 1.0)) + vec3(0.15, 0.135, 0.125) * veil * (1.0 - clamp(heat, 0.0, 1.0));
	ALPHA = clamp(0.12 + veil * 0.5 * (0.5 + 0.5 * lp.y) + f * 0.75 + spot, 0.0, 0.95) * strength;
}
