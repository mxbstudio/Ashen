// Begehbarer Boden der Gruft, auch außerhalb des Laternenlichts lesbar (über der Dunkelheit, next_pass des Bodens):
// fahler Knochenstaub auf den Platten und eine helle Kante, wo die Wand beginnt. Verliert sich mit dem Abstand zum Helden.
// UV.y = 1 an einer Plattenkante, hinter der Wand steht (GruftBau._tile).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 hero = vec3(0.0);     // relativ zum Boden
varying vec3 wp;
varying float top;
void vertex() {
	top = step(0.5, NORMAL.y);
	wp = VERTEX;
}
void fragment() {
	float n = texture(noise_tex, wp.xz * 0.21).g;
	float d = distance(wp.xz, hero.xz);
	float far = smoothstep(17.0, 7.0, d);
	float plate = smoothstep(0.03, 0.14, UV.x) * (0.55 + 0.9 * n);
	float rim = smoothstep(0.7, 0.97, UV.y - (n - 0.5) * 0.16);
	vec3 c = vec3(0.034, 0.036, 0.043) * plate * smoothstep(1.0, 6.0, d) + vec3(0.36, 0.31, 0.24) * rim * (0.65 + 0.7 * n);
	ALBEDO = c * top * far;
}
