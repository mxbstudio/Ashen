// Boden unter einer Kiefer (23.12.): Schatten der Krone und ein Teppich aus abgefallenen Nadeln. Ein Viereck je Baum.
shader_type spatial;
render_mode unshaded, blend_mul, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec2 wp;
varying flat vec2 stem;   // Breite des Vierecks und Halbmesser des Rings (m)

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	stem = vec2(length(MODEL_MATRIX[0].xyz), INSTANCE_CUSTOM.x);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float n = texture(noise_tex, wp * 0.09).r;
	float fine = texture(noise_tex, wp * vec2(1.3, 0.7)).g;
	float a = smoothstep(1.0, 0.15, d + (n - 0.5) * 0.7);
	float needles = smoothstep(0.40, 0.75, fine);
	// multipliziert: so hell wie die Asche darunter
	ALBEDO = mix(vec3(1.0), mix(vec3(0.42, 0.43, 0.46), vec3(0.40, 0.27, 0.21), needles), a * mix(0.34, 0.44, needles));   // zart: der Nebel liegt schon darüber
	// Ring um den Stamm (1.1., Max): Mulde in der Asche, außen ein freier, heller Rand – so sieht man, wo der Baum steht
	float m = d * 0.5 * stem.x / stem.y + (n - 0.5) * 0.30 + (fine - 0.5) * 0.10;   // 1 = auf dem Ring
	float rim = smoothstep(0.86, 0.98, m) * smoothstep(1.16, 1.04, m);
	float hollow = smoothstep(1.0, 0.80, m) + 0.55 * smoothstep(1.06, 1.16, m) * smoothstep(1.65, 1.20, m);
	ALBEDO = mix(ALBEDO * (1.0 - 0.36 * hollow), vec3(1.0), rim);
}
