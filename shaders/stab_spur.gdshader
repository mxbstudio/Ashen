// Schmierspur des Stabs (kampfkunst.gd): UV.x = Alter (0 = am Stab, 1 = Ende), UV.y = 0 innen, 1 Spitze.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable;
uniform vec3 hot_color = vec3(1.0, 0.42, 0.14);

void fragment() {
	float n = texture(noise_tex, vec2(UV.y * 1.7, UV.x * 0.22)).r;
	float cut = pow(UV.x, 0.8) + (n - 0.45) * 0.9 * (0.25 + UV.x);   // Zacken fressen sich von innen nach außen
	float body = smoothstep(cut - 0.03, cut + 0.03, UV.y);
	float hot = pow(1.0 - UV.x, 4.0) * smoothstep(0.35, 1.0, UV.y);
	float rim = smoothstep(0.86, 1.0, UV.y) * (1.0 - UV.x);
	vec3 ash = mix(vec3(0.02, 0.018, 0.018), vec3(0.2, 0.17, 0.15), n * UV.y);
	ALBEDO = ash + hot_color * (hot * 1.1 + rim * 0.9) + vec3(0.9, 0.7, 0.5) * hot * rim;
	ALPHA = body * COLOR.a * (1.0 - UV.x * UV.x);
}
