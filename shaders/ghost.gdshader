// Nachbild (18.12.): dunkler Schemen mit glühendem Rand, verblasst über `fade` (1 → 0).
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled;

uniform float fade = 1.0;
uniform float pale = 0.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0 - 1.4 * pale);
	ALBEDO = mix(mix(vec3(0.08, 0.05, 0.04), vec3(0.17, 0.16, 0.145), pale), mix(vec3(1.0, 0.45, 0.12), vec3(0.85, 0.8, 0.7), pale) * 1.6, rim);
	ALPHA = (mix(0.5, 0.8, pale) + 0.5 * rim) * fade;
}
