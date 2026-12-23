// Boden unter einer Kiefer (23.12.): Schatten der Krone und ein Teppich aus abgefallenen Nadeln. Ein Viereck je Baum.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec2 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float n = texture(noise_tex, wp * 0.09).r;
	float fine = texture(noise_tex, wp * vec2(1.3, 0.7)).g;
	float a = smoothstep(1.0, 0.15, d + (n - 0.5) * 0.7);
	float needles = smoothstep(0.52, 0.62, fine);
	ALBEDO = mix(vec3(0.012, 0.012, 0.014), vec3(0.10, 0.045, 0.022), needles * 0.7);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = a * mix(0.45, 0.7, needles);
}
