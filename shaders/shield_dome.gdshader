// Schild-Kuppel (18.12., Max: „knallweiße, leuchtende Halbkugel um den Helden“; 19.12. „filigraner“):
// feines Wabennetz aus dünnen Lichtlinien, schmaler Fresnel-Saum, fast durchsichtige Fläche; ein Lichtband läuft
// langsam nach oben. Am Boden ein haarfeiner Ring mit gestricheltem Innenring. Additiv, keine Tiefe.
// Ein Shader für Kuppel und Bodenscheibe (ground). Mesh in Einheitsgröße (Halbmesser 1), skaliert der Knoten.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled;

uniform bool ground = false;
uniform float strength = 1.0;   // 0 … 1: Ein-/Ausblenden, sinkt mit dem Rest des Schilds
uniform float flash = 0.0;      // Treffer-Aufblitzen
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

// Abstand zur nächsten Wabenkante (Waben mit Innenradius 0,5)
float hex_edge(vec2 p) {
	vec2 r = vec2(1.0, 1.7320508);
	vec2 a = mod(p, r) - r * 0.5;
	vec2 b = mod(p - r * 0.5, r) - r * 0.5;
	vec2 g = abs(dot(a, a) < dot(b, b) ? a : b);
	return 0.5 - max(dot(g, vec2(0.5, 0.8660254)), g.x);
}

// dünne Linie: 1 auf der Kante, nach `w` Bildpunkten 0
float thin(float d, float w) {
	return 1.0 - smoothstep(0.0, clamp(fwidth(d), 0.004, 0.06) * w, d);
}

void fragment() {
	float v;
	float ang = atan(lp.z, lp.x) / 6.2832;
	if (ground) {
		float r = length(lp.xz);
		float dash = step(0.45, fract(ang * 36.0));
		v = 1.3 * thin(abs(r - 1.0), 1.4) + 0.1 * exp(-pow((r - 1.0) / 0.06, 2.0))
				+ 0.45 * thin(abs(r - 0.9), 1.0) * dash;
	} else {
		if (lp.y < 0.001 && length(lp.xz) < 0.98) {
			discard;   // SphereMesh-Halbkugel hat einen Boden-Deckel
		}
		float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 4.0);
		float h = asin(clamp(lp.y, 0.0, 1.0)) / 1.5708;   // 0 am Boden, 1 am Scheitel
		float grid = thin(hex_edge(vec2(ang * 16.0, h * 4.5)), 1.1) * (1.0 - smoothstep(0.5, 0.88, h));
		float band = exp(-pow((h - fract(TIME * 0.35)) / 0.06, 2.0));   // Lichtband steigt auf
		float n = texture(noise_tex, vec2(ang * 3.0, lp.y * 0.8 - TIME * 0.25)).r;
		float foot = thin(lp.y, 2.0);
		v = 0.012 + 0.8 * f + grid * (0.28 + 0.9 * band) + 0.12 * smoothstep(0.8, 0.95, n) * f + 0.7 * foot;
	}
	ALBEDO = vec3(1.0, 0.99, 0.96) * v * strength * (1.0 + 2.5 * flash);
}
