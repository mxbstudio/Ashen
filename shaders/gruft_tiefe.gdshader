// Licht aus der Tiefe eines Schachts (Gruft): je tiefer, desto heller, mit quellenden Schwaden. Als next_pass der
// Schachtwand und als Scheibe am Grund. Über der Dunkelheit, nur Bild.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 low : source_color = vec3(0.5, 0.07, 0.01);    // Farbe weiter oben …
uniform vec3 hot : source_color = vec3(1.0, 0.42, 0.1);     // … und am Grund
uniform float from_y = -0.6;
uniform float to_y = -7.0;
uniform vec4 disc = vec4(0.0);  // Scheibe am Grund: Mitte x, z · Halbmesser (0 = Wand)
uniform float crust = 0.0;      // 1 = aufgerissene Kruste mit Glut in den Rissen, 0 = Dunst
varying vec3 wp;
void vertex() { wp = VERTEX + vec3(disc.x, 0.0, disc.y); }
void fragment() {
	float d = clamp((from_y - wp.y) / (from_y - to_y), 0.0, 1.0);
	vec2 q = wp.xz + vec2(wp.y * 0.6, -wp.y * 0.4);
	float n = texture(noise_tex, q * 0.09 + vec2(TIME * 0.011, -TIME * 0.007)).r;
	float n2 = texture(noise_tex, q * 0.23 - vec2(TIME * 0.017, TIME * 0.009)).g;
	float haze = smoothstep(0.25, 0.8, n * 0.6 + n2 * 0.4);
	float vein = 1.0 - smoothstep(0.0, 0.09, abs(texture(noise_tex, wp.xz * 0.16).r - 0.5));
	vein = max(vein, 0.8 * (1.0 - smoothstep(0.0, 0.05, abs(texture(noise_tex, wp.xz * 0.37 + 0.4).g - 0.5))));
	float k = d * d * mix(0.35 + haze, vein * (0.5 + haze) + 0.12 * haze, crust);
	k *= disc.z > 0.0 ? smoothstep(1.0, 0.35, distance(wp.xz, disc.xy) / disc.z) : 1.0;
	ALBEDO = mix(low, hot, d * k) * k;
}
