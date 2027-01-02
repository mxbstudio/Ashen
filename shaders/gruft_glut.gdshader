// Glut in den Fugen des Gruftbodens rund um ein Portal oder Ankerfeuer (next_pass des Bodens, über der Dunkelheit).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 spot = vec3(0.0);
uniform float heat = 0.0;      // 0 … 1
uniform float reach = 4.6;
varying vec3 wp;
varying float side;
void vertex() {
	side = 1.0 - step(0.5, NORMAL.y);
	wp = VERTEX;
}
void fragment() {
	float n = texture(noise_tex, wp.xz * 0.12 + 0.17).r;
	float n2 = texture(noise_tex, wp.xz * 0.45).g;
	float r = length(wp.xz - spot.xz) / reach;
	float on = smoothstep(heat, heat - 0.35, r + (n - 0.5) * 0.75) * smoothstep(1.15, 0.1, r);
	float line = 1.0 - smoothstep(0.0, 0.045, UV.x + (n2 - 0.5) * 0.04);
	line = mix(line, 0.9 * smoothstep(-0.35, 0.0, wp.y), side);   // auch der Spalt zwischen den Platten glüht
	float halo = 1.0 - smoothstep(0.0, 0.26, UV.x);
	float pulse = 0.7 + 0.3 * sin(TIME * 1.3 - r * 7.0 + n * 6.0);
	vec3 c = mix(vec3(0.85, 0.17, 0.02), vec3(1.0, 0.62, 0.28), smoothstep(0.55, 0.05, r)) * line * 1.35 + vec3(0.36, 0.05, 0.007) * halo * halo * 0.7 * (1.0 - side);
	ALBEDO = c * on * pulse;
}
