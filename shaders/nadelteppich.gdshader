// Boden unter einer Kiefer (23.12.): Schatten der Krone und ein Teppich aus abgefallenen Nadeln. Ein Viereck je Baum.
shader_type spatial;
render_mode unshaded, blend_mul, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec2 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float n = texture(noise_tex, wp * 0.09).r;
	float fine = texture(noise_tex, wp * vec2(1.3, 0.7)).g;
	float a = smoothstep(1.0, 0.15, d + (n - 0.5) * 0.7);
	float needles = smoothstep(0.52, 0.62, fine);
#ifdef TUSCHE
	float rim = d + (n - 0.5) * 0.9 + (fine - 0.5) * 0.25;   // roter Laubteppich mit gezeichnetem Rand
	if (rim > 0.70) {
		discard;
	}
	ALBEDO = vec3(mix(0.10, 0.25, step(0.55, n)), 0.0, 0.0);     // Kennfarbe, tusche.gdshader malt daraus Laub
#else
	// multipliziert: so hell wie die Asche darunter
	ALBEDO = mix(vec3(1.0), mix(vec3(0.42, 0.43, 0.46), vec3(0.40, 0.27, 0.21), needles), a * mix(0.65, 0.85, needles));
#endif
}
