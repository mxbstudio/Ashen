// Dash-Nachbild (18.12.): dunkler Schemen mit glühendem Rand, verblasst über `fade` (1 → 0).
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;

uniform float fade = 1.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(vec3(0.08, 0.05, 0.04), vec3(1.0, 0.45, 0.12) * 1.6, rim);
	ALPHA = (0.5 + 0.5 * rim) * fade;
}
