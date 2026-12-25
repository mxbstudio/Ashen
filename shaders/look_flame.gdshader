// Lagerfeuer (24.12. neu, vorher harte Farbstufen): Zungen aus zwei verbogenen Rauschlagen, die schneller steigen, je höher
// sie kommen, und oben abreißen. Farbe nach Hitze: tiefrot, orange, nur innen am Fuß hellgelb. Billboard.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float seed = 0.0;

void vertex() {
	// behält die Skalierung der Node (fire.gd lässt die Flamme damit tanzen)
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
			INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float h = 1.0 - UV.y;                               // 0 unten, 1 oben
	float x = UV.x - 0.5;
	float t = TIME;
	float sway = texture(noise_tex, vec2(seed + t * 0.13, h * 0.35 - t * 0.42)).r - 0.5;
	x += sway * h * 0.75;
	vec2 q = vec2(x * 0.75 + seed, h * 0.42 - t * 0.62);
	float w = texture(noise_tex, q * 0.8 + 0.3).g - 0.5;
	float n = texture(noise_tex, q + vec2(w * 0.35, 0.0)).r;
	float n2 = texture(noise_tex, vec2(x * 2.1 - seed, h * 0.95 - t * 1.25) + w * 0.4).g;
	float lick = n * 0.62 + n2 * 0.38;
	float body = 1.0 - abs(x) / mix(0.40, 0.10, pow(h, 0.8));     // breiter Fuß, schmale Spitze
	float f = body - h * 0.62 + (lick - 0.47) * (0.9 + 2.3 * h);
	f *= smoothstep(0.0, 0.14, h + (0.5 - abs(x)) * 0.12);        // runder Fuß
	f *= smoothstep(0.5, 0.38, abs(UV.x - 0.5)) * smoothstep(1.0, 0.85, h);
	float heat = f - h * 0.18;
	vec3 col = mix(vec3(0.22, 0.012, 0.0), vec3(0.86, 0.15, 0.012), smoothstep(0.02, 0.26, heat));
	col = mix(col, vec3(1.0, 0.42, 0.06), smoothstep(0.24, 0.48, heat));
	col = mix(col, vec3(1.0, 0.76, 0.34), smoothstep(0.5, 0.86, heat));
#ifdef TUSCHE      // Ashen V2: rote Glut wie im Vorbild, nur der Kern ist hell
	col = mix(vec3(0.20, 0.008, 0.008), vec3(0.80, 0.075, 0.035), smoothstep(0.02, 0.26, heat));
	col = mix(col, vec3(1.0, 0.17, 0.065), smoothstep(0.24, 0.52, heat));
	col = mix(col, vec3(1.0, 0.52, 0.24), smoothstep(0.55, 0.90, heat));
#endif
	float a = smoothstep(0.02, 0.2, f);
	ALBEDO = col * a;
	ALPHA = a * 0.55;                                   // deckt den Hintergrund halb ab, der Rest leuchtet dazu
}
