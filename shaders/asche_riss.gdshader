// Aufgerissener Boden (schwerer Schlag, ash_fx.slam): verkohlte Platten, dazwischen glühende Risse, Rand wie trockener Pinsel.
// Netz: Fächer oder Kreis bis zum Umriss der Waben. UV.y 0 Mitte … 1 Rand des Netzes, `rim` davon ist der Wabenrand.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "asche_fx.gdshaderinc"
uniform float age = 0.0;     // s seit dem Schlag
uniform float sweep = 0.2;   // so lange läuft die Front bis zum Rand (HexField.clock)
uniform float hit = 0.0;
uniform float life = 1.7;
uniform float rim = 0.8;
uniform vec2 origin;
uniform bool fan = false;    // Fächer: auch die Seiten fransen aus
const float N = 13.0;        // Platten je Umlauf
varying vec2 wp;

vec2 hash2(vec2 p) {
	p.x = mod(p.x, N);
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = wp - origin;
	float r = max(length(p), 0.05);
	float n = texture(noise_tex, wp * 0.11).r;
	float fine = texture(noise_tex, wp * 0.37).r;
	float v = UV.y / rim;
	// Platten in Log-Polar: klein am Einschlag, groß am Rand, Risse laufen vom Helden weg
	vec2 g = vec2(atan(p.y, p.x) / 6.28318 * N, log(r) * 1.55) + (vec2(n, fine) - 0.5) * vec2(2.2, 1.5);   // stark verzogen, sonst sieht es aus wie ein Netz
	vec2 cell = floor(g);
	vec2 f = fract(g);
	float d1 = 9.0;
	float d2 = 9.0;
	vec2 id = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 o = vec2(float(i), float(j));
			vec2 h = hash2(cell + o);
			vec2 q = o + 0.12 + 0.76 * h - f;
			float dd = dot(q, q);
			if (dd < d1) {
				d2 = d1;
				d1 = dd;
				id = h;
			} else if (dd < d2) {
				d2 = dd;
			}
		}
	}
	float gap = (sqrt(d2) - sqrt(d1)) * r * 0.42;   // etwa m bis zum Riss
	float s = age - hit - sweep * min(v, 1.0) - (n + fine - 0.9) * 0.16;       // s seit die Front hier war
	if (s <= 0.0) {
		discard;
	}
	float cool = exp(-s * 1.5);
	float open = smoothstep(0.0, 0.10, s);
	float wide = (0.035 + 0.13 * exp(-s * 5.0) + 0.05 * cool) * smoothstep(0.30, 0.62, n * 0.6 + fine * 0.4) * 2.0 * mix(1.3, 0.6, min(r * 0.3, 1.0)) * open;   // mal klafft es, mal reißt der Riss ab
	float line = pow(1.0 - smoothstep(0.0, wide * 1.25, gap), 0.7);   // heißer Kern, zum Rand dunkelrot
	float halo = exp(-gap * 7.0) * cool * 0.36;
	// Rand: trockene Pinselstriche nach außen, die Farbe geht büschelweise aus statt an einer Kreislinie
	float ang = atan(p.y, p.x) / 6.28318;
	float clump = texture(noise_tex, vec2(ang * 3.0, r * 0.03)).r;
	float hair = texture(noise_tex, vec2(ang * 16.0, r * 0.07)).r;
	float paint = clump * 0.4 + hair * 0.3 + (fine - 0.5) * 1.1 + 0.3;
	float cover = smoothstep(0.0, 0.07, paint - mix(0.25, 0.95, max(smoothstep(0.25, 1.15, v), fan ? 1.0 - smoothstep(0.0, 0.22, min(UV.x, 1.0 - UV.x)) : 0.0)));
	float streak = texture(noise_tex, vec2(dot(wp, normalize(id - 0.5 + 0.01)) * 0.12, dot(wp, normalize(vec2(0.5 - id.y, id.x - 0.51))) * 0.9)).r;
	float die = smoothstep(life * 0.35, life, s);
	float flow = texture(noise_tex, wp * 0.22 + vec2(age * 0.35, -age * 0.22)).r;   // die Glut wandert
	float pit = smoothstep(1.3, 0.1, r + (fine - 0.5) * 1.6) * exp(-s * 2.6);     // aufgerissene Mitte
	float heat = max(line * (0.25 + 0.75 * cool) * (0.35 + 1.3 * flow), pit * (0.55 + 0.7 * flow));
	heat = max(heat, halo * (0.5 + fine));
	heat = max(heat, exp(-s * 16.0) * smoothstep(0.42, 0.62, fine) * 0.9);          // Front: kurz alles weiß glühend
	heat *= 1.0 - smoothstep(life * 0.35, life * 0.95, s);
	vec3 plate = vec3(0.034, 0.031, 0.030) * (0.25 + 1.3 * id.x) + vec3(0.075, 0.069, 0.064) * smoothstep(0.50, 0.68, streak) * (0.3 + id.y);
	plate *= smoothstep(0.0, 0.16, gap);   // Platten wölben sich, Fugen dunkel
	ALBEDO = plate + glut(clamp(heat, 0.0, 1.0)) * smoothstep(0.02, 0.2, heat);
	ALPHA = max(cover * 0.93 * smoothstep(die - 0.01, die + 0.12, 0.12 + 0.75 * smoothstep(0.3, 0.7, fine)), line * cover * step(0.12, heat)) * (1.0 - smoothstep(0.85, 1.0, die));
}
