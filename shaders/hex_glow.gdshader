// Waben der Bodenanzeige (16.12., Wunsch Max: „mehr ins Gelände“): leuchten additiv wie Glut im Boden,
// das Rauschen bricht die Fläche auf, Figuren verdecken sie (Tiefentest an, kein Tiefenschreiben).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec2 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float n = texture(noise_tex, wp / 5.0).r;
	ALBEDO = COLOR.rgb * (0.25 + 1.5 * n * n);
	ALPHA = COLOR.a;
}
