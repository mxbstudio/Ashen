// Vorwarnung eines schweren Gegnerschlags: feiner blutroter Rand steht sofort in voller Größe, innen läuft eine weiche
// Welle nach außen; erreicht sie den Rand, schlägt er zu. Bewusst kühleres Rot als die Glut des Helden.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float k = 0.0;         // 0 … 1 Ausholen
uniform float radius = 1.3;    // m

void fragment() {
	float d = length(UV * 2.0 - 1.0) * 1.08;
	float px = 0.035 / radius;   // Randbreite 3,5 cm
	float rim = 1.0 - smoothstep(px, px * 2.4, abs(d - 0.96));
	float wave = d < k ? exp(-(k - d) * 7.0) : 0.0;
	float fill = (1.0 - smoothstep(0.94, 0.98, d)) * (0.10 + 0.55 * wave * k);
	float near = smoothstep(0.8, 1.0, k);
	ALBEDO = mix(vec3(0.42, 0.012, 0.03), vec3(1.0, 0.16, 0.14), max(rim * 0.75, near * wave));
	ALPHA = clamp(rim * (0.65 + 0.35 * near) + fill, 0.0, 0.9) * smoothstep(0.0, 0.12, k);
}
