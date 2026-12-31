// Kugel des Gravecallers: schwarzes, poliertes Glas. Je mehr Glut er geraubt hat (fill), desto mehr glüht darin; crack = sie reißt auf.
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float fill = 0.0;
uniform float crack = 0.0;
varying vec3 at;
void vertex() { at = normalize(VERTEX); }
void fragment() {
	vec3 n = normalize(NORMAL);
	float rim = pow(1.0 - max(dot(n, VIEW), 0.0), 3.5);
	vec3 up = normalize((VIEW_MATRIX * vec4(-0.35, 0.8, 0.5, 0.0)).xyz);
	float spot = pow(max(dot(n, up), 0.0), 60.0) + 0.12 * smoothstep(0.55, 0.95, dot(n, up));
	vec3 c = vec3(0.006, 0.006, 0.008) + vec3(0.30, 0.33, 0.38) * rim * 0.5 + vec3(0.62, 0.66, 0.72) * spot;
	vec2 q = vec2(atan(at.x, at.z) * 0.16, at.y * 0.28);
	float a = texture(noise_tex, q + vec2(TIME * 0.012, -TIME * 0.02)).r;
	float b = texture(noise_tex, q * 1.7 + 0.35 * a - vec2(TIME * 0.016, TIME * 0.008)).r;
	float deep = pow(max(dot(n, VIEW), 0.0), 2.0);                                   // die Glut sitzt innen: in der Mitte am hellsten
	float vein = smoothstep(0.10, 0.0, abs(a - b)) * smoothstep(0.0, 0.5, fill);
	float line = smoothstep(0.03 + 0.05 * crack, 0.0, abs(a + b - 1.0)) * crack;
	c += vec3(0.95, 0.30, 0.05) * (deep * fill * (0.35 + 0.9 * vein) + line * 1.8) + vec3(1.0, 0.62, 0.28) * pow(deep, 3.0) * vein * fill * 0.8;
	ALBEDO = c;
}
