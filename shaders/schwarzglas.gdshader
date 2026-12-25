// Schwarzglas der Gruft: dunkler Kristall mit kalt glühenden Kanten. Liegt über der Dunkelheit, damit man ihn von weitem findet.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled;
varying float h;
void vertex() { h = VERTEX.y; }
void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float face = max(dot(n, normalize(vec3(0.9, 0.5, 0.15))), 0.0);
	float edge = smoothstep(0.09, 0.0, min(UV.x, min(UV.y, 1.0 - UV.x - UV.y)));   // Kanten der Splitter
	float pulse = 0.85 + 0.15 * sin(TIME * 1.7 + h * 2.0);
	vec3 c = mix(vec3(0.035, 0.03, 0.09), vec3(0.3, 0.32, 0.72), face * face);
	c += vec3(0.62, 0.68, 1.0) * edge * mix(0.35, 1.0, clamp(h / 1.8, 0.0, 1.0)) * pulse;
	c += vec3(0.25, 0.22, 0.7) * smoothstep(0.7, 0.0, h) * 0.5 * pulse;               // von unten durchleuchtet
	ALBEDO = c;
	ALPHA = 1.0;
}
