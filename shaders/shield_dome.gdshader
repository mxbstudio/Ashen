// Schild-Kuppel (18.12., Max: „knallweiße, leuchtende Halbkugel um den Helden“): Rand grell weiß (Fresnel),
// Mitte durchscheinend, Lichtschlieren steigen auf, heller Saum und Lichtfleck am Boden. Additiv, keine Tiefe.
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

void fragment() {
	float v;
	if (ground) {
		float r = length(lp.xz);
		v = 1.4 * exp(-pow((r - 1.0) / 0.03, 2.0)) + 0.3 * exp(-pow((r - 1.0) / 0.15, 2.0))
				+ 0.07 * smoothstep(1.7, 0.6, r);
	} else {
		if (lp.y < 0.001 && length(lp.xz) < 0.98) {
			discard;   // SphereMesh-Halbkugel hat einen Boden-Deckel
		}
		float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
		float n = texture(noise_tex, vec2(atan(lp.z, lp.x) / 6.2832 * 3.0, lp.y * 0.8 - TIME * 0.25)).r;
		float foot = smoothstep(0.07, 0.0, lp.y);
		v = 0.07 + 1.2 * f + 0.45 * smoothstep(0.5, 0.9, n) * (0.3 + f) + 0.8 * foot + 0.25 * smoothstep(0.75, 1.0, lp.y);
	}
	ALBEDO = vec3(1.0, 0.99, 0.96) * v * strength * (1.0 + 2.5 * flash);
}
