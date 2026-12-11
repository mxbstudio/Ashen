// Look-Prototyp: gemalte Flamme auf einem Billboard (Rauschen steigt nach oben, harte Farbstufen).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float seed = 0.0;

void vertex() {
	// Billboard, behält aber die Skalierung der Node (fire.gd lässt die Flamme damit tanzen)
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
			INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float h = 1.0 - UV.y;                               // 0 unten, 1 oben
	float n = texture(noise_tex, vec2(UV.x * 0.8 + seed, h * 0.6 - TIME * 0.9)).r;
	float n2 = texture(noise_tex, vec2(UV.x * 1.7 - seed, h * 1.2 - TIME * 1.6)).r;
	float f = 1.0 - abs(UV.x - 0.5) / mix(0.45, 0.04, h) - h * 0.35;
	f -= (1.0 - smoothstep(0.0, 0.2, h)) * 0.7;          // runder Fuß
	f += (n * 0.6 + n2 * 0.4 - 0.5) * 1.1 * (0.4 + h);
	vec3 col = mix(vec3(0.8, 0.2, 0.03), vec3(1.0, 0.52, 0.1), step(0.35, f));
	col = mix(col, vec3(1.0, 0.85, 0.45), step(0.62, f));
	ALBEDO = col * step(0.1, f);
}
