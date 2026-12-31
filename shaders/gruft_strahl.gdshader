// Lichtstrahl von der Decke (Gruft): schräger Kegel mit treibendem Staub. Steht senkrecht zur Kamera, über der Dunkelheit.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 col : source_color = vec3(0.66, 0.74, 0.9);
uniform float strength = 0.3;
uniform float lean = 0.16;       // Neigung (Anteil der Breite je Höhe)
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], vec4(0.0, 1.0, 0.0, 0.0), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float h = 1.0 - UV.y;                                  // 0 Boden, 1 Decke
	float x = (UV.x - 0.5 - lean * h) / mix(0.34, 0.15, h);    // nach oben schmaler
	float seed = MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.21;
	float streak = texture(noise_tex, vec2(x * 0.22 + seed, 0.1 + TIME * 0.006)).r;
	float dust = texture(noise_tex, vec2(x * 0.3 + seed + TIME * 0.01, h * 0.7 + TIME * 0.02)).g;
	float edge = 1.0 - smoothstep(0.25, 1.0, abs(x));
	float k = edge * smoothstep(0.3, 0.7, streak) * mix(0.55, 1.25, dust);
	k *= smoothstep(0.0, 0.1, h + (1.0 - x * x) * 0.03) * smoothstep(1.0, 0.45, h);
	ALBEDO = col * k * strength;
}
