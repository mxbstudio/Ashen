// Pinseltupfer des schweren Schlags (ash_fx.slam): jeder fliegt seine eigene Bahn, zieht sich mit dem Tempo in die Länge
// und wird wie von Hand etwa 14-mal je Sekunde neu gemalt. Farbe geht büschelweise aus, nichts blendet weich weg.
// Instanz: x-Achse Geschwindigkeit (m/s), y-Achse (Länge, Breite, Fallkraft), Ursprung Startpunkt.
// INSTANCE_CUSTOM: r Verzögerung (s), g Zufall, b Hitze (< 0: Gesteinsbrocken, 0: Asche), a Dauer (s).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
#include "asche_fx.gdshaderinc"
uniform float age = 0.0;
const float DRAG = 4.0;
varying flat vec4 d;
varying flat float redraw;   // Nummer der Zeichnung
varying flat vec2 size;

float hash(float n) {
	n = fract(n * 0.1031);
	n *= n + 33.33;
	return fract(n * (n + n));
}

void vertex() {
	d = INSTANCE_CUSTOM;
	float t = max(age - d.r, 0.0);
	redraw = floor((age + d.g) * 14.0);
	vec3 v = MODEL_MATRIX[0].xyz;
	vec3 form = MODEL_MATRIX[1].xyz;
	float slow = exp(-DRAG * t);
	vec3 at = MODEL_MATRIX[3].xyz + v * (1.0 - slow) / DRAG - vec3(0.0, form.z * t * t * 0.5, 0.0);
	at.y = max(at.y, MODEL_MATRIX[3].y);
	vec3 now = v * slow - vec3(0.0, form.z * t * step(MODEL_MATRIX[3].y + 0.001, at.y), 0.0);
	vec2 way = (VIEW_MATRIX * vec4(now, 0.0)).xy;
	float speed = length(way);
	float a = atan(way.y, way.x + 0.0001) + (hash(redraw + d.g * 91.0) - 0.5) * 0.16;
	if (d.b < 0.0) {
		a = d.g * 6.28 + t * (d.g - 0.5) * 14.0;   // Brocken taumeln
	} else {
		form.x *= 0.65 + 0.10 * speed;              // schnell: langer Wisch, langsam: Klecks
	}
	form.xy *= smoothstep(0.0, 0.05, t) * (0.92 + 0.16 * hash(redraw * 1.7 + d.g * 37.0));
	size = form.xy;
	vec2 c = VERTEX.xy * form.xy;
	c.y += form.y * (d.g - 0.5) * 1.6 * VERTEX.x * VERTEX.x * 4.0 * step(0.0, d.b);   // Schwung im Handgelenk
	vec3 view = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	view.xy += mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * c;
	view.z += 0.35;
	VERTEX = view;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float k = (age - d.r) / d.a;
	if (k <= 0.0 || k >= 1.0) {
		discard;
	}
	vec2 m = (UV - 0.5) * size;   // Meter auf dem Tupfer
	vec2 seed = vec2(d.g * 7.31 + redraw * 0.37, d.g * 3.7 + redraw * 0.61);
	float hair = texture(noise_tex, vec2(m.x * 0.10, m.y * 1.5) + seed).r;
	float clump = texture(noise_tex, vec2(m.x * 0.16, m.y * 0.42) + seed * 1.7).r;
	float grain = texture(noise_tex, m * 1.3 + seed * 2.3).r;
	float b = smoothstep(0.3, 0.7, hair * 0.6 + clump * 0.4);
	float g = smoothstep(0.3, 0.7, grain);
	float x = UV.x;
	float y = abs(UV.y - 0.5) * 2.0;
	float a;
	vec3 col;
	if (d.b < 0.0) {
		// Brocken: kantig, schwarz, mit angerissener Farbe und Glut in den Kanten
		vec2 q = (UV - 0.5) * 2.0;
		float r = 0.0;
		for (int i = 0; i < 6; i++) {
			float w = (float(i) + hash(d.g * 50.0 + float(i)) * 0.8) * 1.0472;
			r = max(r, dot(q, vec2(cos(w), sin(w))) / (0.55 + 0.35 * hash(d.g * 77.0 + float(i) * 3.0)));
		}
		r += (b - 0.5) * 0.22 + smoothstep(0.6, 1.0, k) * (0.4 + g);
		a = 1.0 - smoothstep(0.94, 1.0, r);
		float ember = smoothstep(0.62, 0.98, r + (g - 0.5) * 0.35) * (1.0 - k * 1.3);
		col = mix(mix(vec3(0.012), vec3(0.13, 0.118, 0.11), b * g), glut(0.75), clamp(ember, 0.0, 1.0));
	} else {
		float w = 0.45 + 0.6 * clump;                                         // Breite schwankt
		float side = w * smoothstep(-0.1, 0.35, x) * smoothstep(1.12, 0.55, x) * 1.35 - y - (g - 0.5) * 0.25;
		float ends = min(x - 0.30 * (1.0 - b), 1.0 - x - 0.55 * b * hair);   // Borsten setzen ungleich auf und ab
		float dry = 0.30 + 0.45 * b + 0.40 * g - (0.30 + 0.25 * x) - smoothstep(0.25, 1.0, k) * 0.95;
		a = smoothstep(0.0, 0.10, side) * smoothstep(0.0, 0.05, ends) * smoothstep(0.0, 0.10, dry);
		float heat = d.b * (1.1 - 0.95 * k - 0.25 * y) * (0.55 + 0.35 * b + 0.40 * clump) + (g - 0.5) * 0.16;
		vec3 ash = mix(vec3(0.020, 0.018, 0.017), vec3(0.17, 0.156, 0.145), b * g * (1.0 - 0.5 * k));
		col = d.b < 0.05 ? ash : glut(clamp(heat, 0.0, 1.0));
	}
	if (a < 0.02) {
		discard;
	}
	ALBEDO = col;
	ALPHA = a;
}
