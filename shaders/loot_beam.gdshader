// Beute (18.12.): schmale Lichtsäule in der Farbe der Seltenheit, unten hell, nach oben verlöschend, weiche Ränder.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 col = vec3(1.0, 0.7, 0.3);
uniform float energy = 1.0;
uniform float height = 6.0;
varying float h;

void vertex() {
	h = clamp(VERTEX.y / height + 0.5, 0.0, 1.0);   // Zylinder um die Mitte: 0 unten, 1 oben
}

void fragment() {
	float edge = pow(clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.5);   // Mitte hell, Rand weich
	float up = pow(1.0 - h, 2.2);
	float pulse = 0.85 + 0.15 * sin(TIME * 2.4);
	ALBEDO = mix(col, vec3(1.0, 0.95, 0.85), pow(edge, 6.0) * 0.4) * (0.7 + 0.5 * up);   // Kern heller
	ALPHA = clamp(pow(edge, 2.0) * up * energy * pulse * 0.8, 0.0, 1.0);
}
