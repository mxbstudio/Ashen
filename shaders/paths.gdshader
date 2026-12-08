// Wege (17. Chat). Eine Fläche über dem ganzen Baugebiet.
// Vor der Mauer eine kleine Textur: rot = gebauter Weg (0/1), blau = Pflaster statt Kies (23. Chat). Die weiche
// Abtastung + Schwelle rundet die Ecken der Rasterfelder ab, sodass verbundene Felder wie ein Weg aussehen.
// Im Dorf (34. Chat, hex_r > 0): Kies auf allen Kanten der belegten Waben (hexmap: 1 Pixel je Wabe, weiß = belegt).
// Beleuchtet wie der Boden (Dunkelheit wirkt).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_disabled;

uniform sampler2D map : filter_linear, repeat_disable;
uniform vec2 origin;
uniform vec2 extent;
uniform float highlight = 0.0;   // beim Bauen: Wege leuchten (über der Dunkelheit gezeichnet)
uniform float hex_r = 0.0;       // Dorf: Wabengröße (0 = aus)
uniform float road_w = 1.2;
uniform float hex_z0 = -10.5;    // Innenseite der Mauer (Mitten der Randwaben)
uniform sampler2D hexmap : filter_nearest, repeat_disable;
uniform float hex_q0 = 0.0;      // Spalte des ersten Pixels
uniform vec2 hex_grid = vec2(1.0);

varying vec3 wpos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Mitte der Wabe um p (gleiches Raster wie Hex.center im Spiel)
vec2 hex_center(vec2 p) {
	float q = (2.0 / 3.0 * p.x) / hex_r;
	float r = (-p.x / 3.0 + 0.57735027 * (p.y - hex_z0)) / hex_r;
	vec3 c = vec3(q, r, -q - r);
	vec3 rc = round(c);
	vec3 d = abs(rc - c);
	if (d.x > d.y && d.x > d.z) rc.x = -rc.y - rc.z;
	else if (d.y > d.z) rc.y = -rc.x - rc.z;
	return vec2(1.5 * hex_r * rc.x, hex_z0 + hex_r * 1.7320508 * (rc.y + rc.x / 2.0));
}

float hex_occ(vec2 c) {
	float H = hex_r * 1.7320508;
	float q = round(c.x / (1.5 * hex_r));
	float k = round((c.y - hex_z0 - mod(q, 2.0) * H * 0.5) / H);
	vec2 t = vec2(q - hex_q0, k);
	if (t.x < 0.0 || t.y < 0.0 || t.x >= hex_grid.x || t.y >= hex_grid.y) return 0.0;
	return texelFetch(hexmap, ivec2(t), 0).r;
}

// Kies auf den Kanten: jede der sechs Kanten, an der die eigene oder die Nachbarwabe belegt ist
float hex_road(vec2 p, float n) {
	if (p.y < hex_z0) return 0.0;
	float H = hex_r * 1.7320508;
	vec2 c = hex_center(p);
	float own = hex_occ(c);
	float best = 0.0;
	for (int i = 0; i < 6; i++) {
		float a = radians(30.0 + 60.0 * float(i));
		vec2 dir = vec2(cos(a), sin(a));
		float e = H * 0.5 - dot(p - c, dir);
		float on = max(own, hex_occ(c + dir * H));
		best = max(best, on * smoothstep(road_w * 0.5 + 0.08, road_w * 0.5 - 0.08, e + (n - 0.5) * 0.25));
	}
	return best;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = (wpos.xz - origin) / extent;
	vec4 m = texture(map, uv);
	float n = noise(wpos.xz * 1.7);
	float road = smoothstep(0.40, 0.55, m.r + (n - 0.5) * 0.14);
	if (hex_r > 0.0) road = hex_road(wpos.xz, n);
	// Pflaster: unregelmäßige Steine (versetzte Reihen)
	vec2 q = wpos.xz * vec2(1.4, 1.9);
	q.x += floor(q.y) * 0.5;
	vec2 qi = floor(q);
	vec2 qf = fract(q);
	float hs = hash(qi);
	float edge = smoothstep(0.0, 0.14, min(min(qf.x, qf.y), min(1.0 - qf.x, 1.0 - qf.y)));
	vec3 stone = mix(vec3(0.30, 0.29, 0.27), vec3(0.42, 0.40, 0.36), hs) * mix(0.45, 1.0, edge);
	// Kies (23. Chat): feine helle und dunkle Körner auf grauem Grund
	vec2 gp = floor(wpos.xz * 9.0);
	float g1 = hash(gp);
	float g2 = noise(wpos.xz * 3.0);
	vec3 gravel = mix(vec3(0.33, 0.31, 0.27), vec3(0.50, 0.47, 0.42), g1) * (0.8 + 0.3 * g2);
	float paved = smoothstep(0.4, 0.6, m.b);
	stone = mix(gravel, stone, paved);
	vec3 dirt = vec3(0.36, 0.29, 0.20) * (0.85 + 0.3 * n);
	ALBEDO = mix(dirt, stone, road);
	ALPHA = road;
	EMISSION = ALBEDO * road * highlight * 0.9;
}
