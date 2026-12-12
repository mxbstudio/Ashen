// Boden ums 3D-Gebäude (Max: „noch nicht smooth genug auf dem Boden“): der gemalte Boden aus dem Bild läuft weich
// und ausgefranst in den Foto-Boden aus, statt hart abgeschnitten zu enden; dazu ein weicher Kontaktschatten
// (Ersatz für Umgebungsverdeckung, die der Kompatibilitäts-Renderer im Web nicht hat).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled, shadows_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float width_m = 4.0;
uniform vec2 anchor = vec2(0.5, 0.75);
uniform vec3 cam_right;
uniform vec3 cam_up;
uniform float flip = 1.0;
uniform vec3 tint = vec3(0.85);
uniform float sat = 0.8;
uniform float blur_m = 1.0;         // Rand weich: Bildmaske so weit verwischt (m; die Bilder haben keine Mipmaps)
uniform float fray = 0.5;           // Rand ausgefranst (Rauschen)
uniform float fade_r = 2.0;         // so breit verschwimmt der gemalte Boden ab dem Modell-Umriss (m) …
uniform vec3 ground_col = vec3(0.12, 0.088, 0.052);   // … und nimmt dabei die mittlere Farbe der Foto-Erde an (linear)
uniform float blend_dim = 0.9;      // gemalter Boden dunkler/gedeckter, passend zur Foto-Erde
uniform vec2 foot_c;                // Grundfläche des Modells (Mitte, halbe Größe, lokal) …
uniform vec2 foot_h = vec2(2.0);
uniform float ao = 0.45;            // … und Kontaktschatten daran
uniform float ao_r = 1.0;           // so weit reicht er (m)

varying vec3 rel;
varying vec3 loc;

void vertex() {
	rel = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - NODE_POSITION_WORLD;
	loc = VERTEX;   // Viereck liegt mittig im Gebäude-Knoten: lokal = Modell-Koordinaten (auch gespiegelt)
}

void fragment() {
	vec3 wp = rel + NODE_POSITION_WORLD;
	float n = texture(noise_tex, wp.xz / 3.0).r;
	vec2 uv = vec2(flip * dot(rel, cam_right) / width_m, -dot(rel, cam_up) / width_m) + anchor;
	vec4 c = texture(tex, uv);
	float m = 0.0;                                            // weiche Bildmaske: 16 Proben auf einer Spirale
	for (int i = 0; i < 16; i++) {
		float t = float(i) + 0.5;
		vec2 o = vec2(cos(t * 2.39996), sin(t * 2.39996)) * sqrt(t / 16.0) * blur_m / width_m;
		m += texture(tex, uv + o).a;
	}
	m /= 16.0;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) { c.a = 0.0; m = 0.0; }
	vec3 col = mix(vec3(dot(c.rgb, vec3(0.3, 0.59, 0.11))), c.rgb, sat) * tint * blend_dim;
	// Abstand zum Rechteck der Grundfläche (außen > 0)
	vec2 q = abs(loc.xz - foot_c) - foot_h;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) + (n - 0.5) * fray;
	float fade = 1.0 - smoothstep(-0.3, fade_r, d);
	float a = smoothstep(0.25, 0.9, m) * step(0.5, c.a) * fade;
	// zum Rand hin Farbe der Foto-Erde, Helligkeit (Struktur) der Zeichnung
	float lg = dot(ground_col, vec3(0.3, 0.59, 0.11));
	float r = clamp(dot(col, vec3(0.3, 0.59, 0.11)) / lg, 0.4, 1.6);
	col = mix(ground_col * mix(1.0, r, fade), col, fade * fade);
	float sh = (1.0 - smoothstep(-0.3, ao_r, d)) * ao * (1.0 - a * 0.6);   // Kontaktschatten, auf dem gemalten Boden schwächer
	// Ergebnis = (Boden · (1 − a) + Bild · a) · (1 − Schatten)
	float A = a + sh - a * sh;
	ALBEDO = col * a * (1.0 - sh) / max(A, 0.001);
	ALPHA = A;
	ROUGHNESS = 1.0;
}
