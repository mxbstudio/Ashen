// Weicher Schein (Billboard, additiv) über der Dunkelheit – Wegmarken (21.12.). Nur Bild: kein Licht für Kriecher.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform float strength = 1.0;
uniform float upright = 0.0;   // 1 = steht senkrecht (Lichtsäule), statt sich zur Kamera zu neigen
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], mix(INV_VIEW_MATRIX[1], vec4(0.0, 1.0, 0.0, 0.0), upright), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float f = pow(max(1.0 - r, 0.0), 2.2) + pow(max(1.0 - r * 4.0, 0.0), 2.0) * 0.8;
	f *= 0.9 + 0.1 * sin(TIME * 2.3 + MODEL_MATRIX[3].x);
	ALBEDO = col.rgb * f * strength;
}
