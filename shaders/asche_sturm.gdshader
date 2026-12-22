// Aschesturm: Trichter aus dichter Asche mit Glutstreifen in den Furchen (ground false) und Strudel am Boden (true).
// Netz in Einheitsgröße: UV.x Winkel, UV.y Höhe. form 0 … 1: Aufbau und Zerfall.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "asche_fx.gdshaderinc"
uniform bool ground = false;
uniform float form = 1.0;
varying vec3 lp;

void vertex() {
	lp = VERTEX;
	if (!ground) {
		float v = UV.y;
		float a = UV.x * 6.28318;
		float r = mix(0.24, 0.66, pow(v, 1.5)) * mix(0.35, 1.0, form);
		r *= 1.0 + 0.07 * sin(v * 17.0 - a - TIME * 7.0) + 0.09 * v * sin(a * 2.0 + TIME * 5.0);
		vec2 sway = vec2(sin(v * 3.6 - TIME * 2.6), cos(v * 3.1 - TIME * 2.1)) * 0.09 * v;
		VERTEX = vec3(cos(a) * r + sway.x, v * form + 0.05 * v * sin(a * 3.0 - TIME * 6.0), sin(a) * r + sway.y);
		NORMAL = vec3(cos(a), -0.35, sin(a));
	}
}

void fragment() {
	if (ground) {
		float r = length(lp.xz) * 2.0;
		float a = atan(lp.z, lp.x) / 6.28318;
		float n = texture(noise_tex, vec2(a * 2.0 + r * 0.9 + TIME * 0.55, r * 0.35 - TIME * 0.05)).r;
		float fine = texture(noise_tex, vec2(a * 4.0 + r * 1.6 + TIME * 0.9, r * 0.8)).r;
		float body = (1.0 - smoothstep(0.78, 1.0, r + (n - 0.5) * 0.35));
		float arm = smoothstep(0.56, 0.74, n) * smoothstep(0.25, 0.6, r) * (0.55 + 0.6 * fine);
		ALBEDO = glut(arm * 0.95) + vec3(0.09, 0.08, 0.075) * smoothstep(0.42, 0.68, fine) * r;
		ALPHA = body * clamp(0.35 + arm + 0.5 * smoothstep(0.4, 0.65, fine), 0.0, 0.92) * form;
	} else {
		float v = UV.y;
		float n = texture(noise_tex, vec2(UV.x + v * 0.75 + TIME * 0.75, v * 0.55 - TIME * 0.12)).r;
		float fine = texture(noise_tex, vec2(UV.x * 2.0 + v * 2.1 + TIME * 1.5, v * 1.5 - TIME * 0.3)).r;
		float mixn = n * 0.65 + fine * 0.35;
		float groove = smoothstep(0.54, 0.66, mixn);
		float facing = abs(dot(normalize(NORMAL), VIEW));
		float heat = groove * (1.0 - 0.6 * v) * (0.7 + 0.5 * facing);
		vec3 ash = vec3(0.17, 0.15, 0.14) * smoothstep(0.36, 0.66, fine) * (0.25 + 0.75 * facing) * (0.5 + 0.5 * v);
		float see = FRONT_FACING ? 0.22 : 1.0;   // vorn durchscheinend, damit Held und Gegner darin sichtbar bleiben
		if (!FRONT_FACING) {   // Blick in den Trichter: dunkles Glimmen von unten
			heat = heat * 0.5 + 0.25 * (1.0 - v);
			ash *= 0.4;
		}
		ALBEDO = ash * (1.0 - heat) + glut(heat);
		float ragged = 1.0 - smoothstep(0.72, 1.0, v + (fine - 0.5) * 0.6);
		ALPHA = clamp((smoothstep(0.3, 0.45, mixn) * 0.8 + 0.2) * mix(see, 1.0, max(smoothstep(0.35, 0.8, v), groove * 0.3)), 0.0, 0.93) * ragged * smoothstep(0.0, 0.4, form);
	}
}
