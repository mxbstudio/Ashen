// Schwarzes Wasser der Drowned Nave (zones/flut.gd): kniehoch und glatt wie Öl, bis jemand einen Schritt tut. Jeder Ring trägt das
// Laternenlicht ein Stück mit sich fort. Mit „#define CREST“ davor: nur die Kämme der Ringe und die Kante an der Wand, über der Dunkelheit.
// UV.y = 1 an einer Plattenkante, hinter der Wand steht (GruftBau._tile). Die Seiten der Platten fallen zusammen: Alles liegt auf einer Höhe.
shader_type spatial;
#ifdef CREST
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
#else
render_mode unshaded, shadows_disabled;
#endif
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 rings[16];            // x, z, Halbmesser der Front, Stärke 0…1
uniform int ring_count = 0;
uniform vec3 hero = vec3(0.0);
varying vec3 wp;

void vertex() {
	VERTEX.y = 0.02;
	wp = VERTEX;
}

// x, y Neigung der Fläche, z Kamm
vec3 waves(vec2 p) {
	vec3 o = vec3(0.0);
	for (int i = 0; i < ring_count; i++) {
		vec2 v = p - rings[i].xy;
		float d = length(v);
		float x = d - rings[i].z;
		if (abs(x) > 1.6) {
			continue;
		}
		float env = exp(-x * x * (x > 0.0 ? 14.0 : 2.2)) * rings[i].w;   // vorn steil, dahinter laufen kleinere nach
		float w = x * 8.5;
		o.xy += v / max(d, 0.05) * cos(w) * env;
		o.z += max(sin(w + 1.2), 0.0) * env;
	}
	return o;
}

void fragment() {
	vec2 p = wp.xz;
	vec3 o = waves(p);
#ifdef CREST
	float d = distance(p, hero.xz);
	float n = texture(noise_tex, p * 0.21).g;
	float rim = smoothstep(0.7, 0.97, UV.y - (n - 0.5) * 0.16) * smoothstep(17.0, 7.0, d);
	ALBEDO = vec3(0.10, 0.15, 0.16) * o.z * (0.6 + 0.8 * n) + vec3(0.13, 0.15, 0.15) * rim * (0.6 + 0.7 * n);
#else
	vec2 q = p * 0.11 + vec2(TIME * 0.006, -TIME * 0.004);
	vec2 calm = (texture(noise_tex, q).rg - 0.5) * 0.35 + (texture(noise_tex, p * 0.43 - vec2(TIME * 0.013, 0.0)).gr - 0.5) * 0.16;
	vec3 N = normalize(vec3(calm.x * 0.35 - o.x * 0.75, 1.0, calm.y * 0.35 - o.y * 0.75));
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 L = hero + vec3(0.5, 1.5, 0.5) - wp;                        // die Laterne
	float far = length(L);
	float spec = pow(max(dot(N, normalize(L / far + V)), 0.0), 70.0) * 3.4 + pow(max(dot(N, normalize(L / far + V)), 0.0), 12.0) * 0.34;
	vec3 R = reflect(-V, N);
	float veil = texture(noise_tex, R.xz * 0.35 + p * 0.02 + TIME * 0.002).b;   // Dunst, der sich spiegelt
	vec3 c = mix(vec3(0.006, 0.011, 0.014), vec3(0.060, 0.082, 0.088), smoothstep(0.35, 0.8, veil) * 0.55);
	c += vec3(0.95, 0.80, 0.60) * spec / (1.0 + far * far * 0.05);
	c += vec3(0.10, 0.13, 0.14) * o.z;
	c *= mix(1.0, 0.35, smoothstep(0.55, 1.0, UV.y));                // dunkel am Fuß der Wand
	ALBEDO = c;
#endif
}
