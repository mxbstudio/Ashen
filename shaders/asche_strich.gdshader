// Pinselstrich aus Glut und Asche (schwerer Schlag, ash_fx.slam): harte, ausgefranste Borsten statt weicher Partikel.
// UV.x läuft den Strich entlang, UV.y quer. INSTANCE_CUSTOM: r Verzögerung (s), g Zufall, b Hitze, a Dauer (s).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "asche_fx.gdshaderinc"
uniform float age = 0.0;
varying flat vec4 d;

void vertex() {
	d = INSTANCE_CUSTOM;
	float k = clamp((age - d.r) / d.a, 0.0, 1.0);
	float x = UV.x;
	VERTEX.y += (d.g - 0.5) * 1.5 * x * x;                       // geschwungen
	VERTEX.x += 0.22 * (1.0 - pow(1.0 - k, 3.0));                // schießt noch ein Stück weiter
}

void fragment() {
	float k = (age - d.r) / d.a;
	if (k <= 0.0 || k >= 1.0) {
		discard;
	}
	float x = UV.x;
	float y = UV.y;
	float s = d.g * 7.31;
	float hair = texture(noise_tex, vec2(x * 0.10 + s, y * 1.7 + s * 1.7)).r;    // einzelne Borsten, längs gezogen
	float clump = texture(noise_tex, vec2(x * 0.05 + s * 2.3, y * 0.32 + s)).r;  // Borstenbüschel
	float fleck = texture(noise_tex, vec2(x * 0.5 + s, y * 0.7 - s)).r;
	float b = smoothstep(0.3, 0.7, hair * 0.75 + clump * 0.25);
	float head = (1.0 - pow(1.0 - min(k * 3.2, 1.0), 3.0)) * 1.35;              // aufsetzen: in einem Drittel der Zeit
	float tail = smoothstep(0.18, 1.0, k) * 2.0 - 0.75;                          // dann reißt der Strich von hinten ab
	float half_w = 0.5 * smoothstep(-0.05, 0.22, x) * (1.0 - 0.45 * x) * (0.62 + 0.55 * clump);
	float in_w = half_w - abs(y - 0.5);
	float in_l = min(head - b * 0.45 - x, x - tail - (1.0 - hair) * 0.8);
	float dry = b * 0.75 + fleck * 0.35 - mix(0.16, 0.70, x) - k * 0.3;         // zum Ende hin geht die Farbe aus
	float aa = 0.03;
	float a = smoothstep(0.0, aa, in_w) * smoothstep(0.0, aa, in_l) * smoothstep(0.0, 0.08, dry);
	if (a < 0.02) {
		discard;
	}
	// deckende Farbe in wenigen Stufen wie aufgetragen, nicht verlaufend
	float strand = smoothstep(0.35, 0.68, hair);
	float heat = d.b * (1.05 - 0.62 * x - 0.8 * k) * (0.45 + 0.75 * strand);   // nur einzelne Borsten tragen Glut, der Rest ist verkohlt
	heat = mix(heat, floor(heat * 9.0 + 0.5) / 9.0, 0.5);
	vec3 ash = mix(vec3(0.010), vec3(0.17, 0.156, 0.145), smoothstep(0.5, 0.72, hair) * (1.0 - 0.6 * k));   // fahle Borsten: nachts lesbar
	ALBEDO = mix(ash, glut(clamp(heat, 0.0, 1.0)), step(0.2, d.b));
	ALPHA = a;
}
