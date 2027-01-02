// Hauchdünner Schnitt durch einen Gegner: leuchtet auf, bleibt stehen, reißt auf.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled;
uniform float k = 0.0;   // 0 … 1 zieht sich durch
uniform float open = 0.0;
void fragment() {
	float x = UV.x;
	float body = pow(max(sin(3.14159 * x), 0.0), 0.5) * step(x, k);
	float d = abs(UV.y - 0.5) * 2.0;
	float line = smoothstep((0.16 + 0.7 * open) * body, 0.0, d);
	ALBEDO = mix(vec3(1.0, 0.5, 0.16), vec3(1.0, 0.93, 0.8), line) * line * 1.6;
	ALPHA = line * (1.0 - open);
}
