// Boden im neuen Look (36. Chat Probe-Szene, 38. Chat im Spiel; 40. Chat im Spiel Foto-Erde mit Relief): Gras entsättigt, zwei gedrehte Lagen
// gegen das Kachelmuster; abgetretene Erde um eine Stelle (Lagerfeuer); dunkler Schotter am Fuß der Klippe (beide
// Seiten, auch im Tordurchgang); draußen (nördlich der Klippe) dunkler und karger. Wege malt paths.gdshader darüber.
shader_type spatial;

uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
// 40. Chat (Diablo-Look): Relief der Foto-Texturen (CC0, Poly Haven/ambientCG); ohne Bild flach wie bisher
uniform sampler2D grass_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float nrm_depth = 1.0;
uniform float dirt_sat = 0.45;
uniform float dirt_dim = 0.65;
uniform float tile_m = 4.0;   // 39. Chat (Max): feiner, passend zu den gemalten Häusern (vorher 7)
#include "res://shaders/striche.gdshaderinc"
uniform float grass_sat = 0.65;   // 38. Chat (Max nach mehreren Versuchen): das Grün der Gras-Textur, etwas entkräftet …
uniform vec3 grass_tint : source_color = vec3(1.25, 1.15, 0.92);   // … etwas heller und wärmer (blaugrün war zu nah am Basalt)
uniform vec3 wall_dirt : source_color = vec3(0.16, 0.14, 0.13);
uniform float wall_z = -7.0;      // Mitte der Klippe
uniform float wall_half = 0.0;    // halbe Dicke der Klippe (Schotter beginnt an beiden Seiten)
uniform vec2 worn_pos;            // abgetretene Erde um diese Stelle …
uniform float worn_r = 0.0;       // … in diesem Halbmesser (0 = keine)
uniform float out_dim = 1.0;      // draußen: so hell wie drinnen (1) oder dunkler
uniform float wetness = 0.0;          // 17.12. (Max, Midjourney-Bild): nasser Boden – Pfützen und feuchte Erde glänzen (0 = trocken, matt)
// 16.12. (Max: Spielfeld zu flach): Höhenkarte (world.gd _make_height, 0 eben … 1 Bachsohle) senkt den Boden ab;
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform vec4 height_rect;         // x0, z0, Breite, Tiefe in m
uniform float bed_depth = 0.55;
// 22.12.: Pfade zu den Wegmarken (outland.gd): die nächsten Stücke (x0, z0, x1, z1), dort ist die Erde ausgetreten
uniform vec4 trail[12];
uniform int trail_count = 0;

varying vec3 wpos;

float bed(vec2 p) {
	return texture(height_tex, (p - height_rect.xy) / height_rect.zw).r;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y -= bed(wpos.xz) * bed_depth;
}

void fragment() {
	vec2 p = wpos.xz;
	vec4 st = stroke(p);
	vec2 ps = p + st.xy;   // Flecken, Pfade und Pfützen bekommen gemalte Ränder
	float n = texture(noise_tex, ps / 9.0).r;
	float n2 = texture(noise_tex, ps / 23.0 + 0.5).r;
	mat2 rg = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	mat2 re = mat2(vec2(0.6, -0.8), vec2(0.8, 0.6));
	vec2 ga = p / tile_m;
	vec2 gb = rg * p / (tile_m * 1.37);
	float gk = smoothstep(0.35, 0.65, n);
	vec3 g = mix(texture(grass_tex, ga).rgb, texture(grass_tex, gb).rgb, gk);   // zwei gedrehte Lagen gegen das Kachel-Muster
	// Relief: gedrehte Lagen zurückdrehen, damit das Licht von derselben Seite kommt
	vec2 ng = mix(texture(grass_nrm, ga).xy * 2.0 - 1.0, transpose(rg) * (texture(grass_nrm, gb).xy * 2.0 - 1.0), gk);

	g = mix(vec3(dot(g, vec3(0.3, 0.5, 0.2))), g, grass_sat) * grass_tint * (0.85 + 0.3 * n2);
	vec2 ea = p / (tile_m * 0.6) + 0.37;
	vec2 eb = re * p / (tile_m * 0.8);
	vec3 e = mix(texture(dirt_tex, ea).rgb, texture(dirt_tex, eb).rgb, 0.5);   // Erde: kleiner und zwei Lagen, damit die Steine nicht als Muster auffallen
	vec2 ne = 0.5 * (texture(dirt_nrm, ea).xy * 2.0 - 1.0 + transpose(re) * (texture(dirt_nrm, eb).xy * 2.0 - 1.0));
	e = mix(vec3(dot(e, vec3(0.33))), e, dirt_sat) * dirt_dim;          // dunkles Braungrau (hebt sich vom Ocker-Gras ab)
	float worn = worn_r > 0.0 ? 1.0 - smoothstep(worn_r * 0.45, worn_r, length(ps - worn_pos) + (n - 0.5) * worn_r * 0.5) : 0.0;
	worn = max(worn, smoothstep(0.62, 0.8, n2) * 0.6);          // dazu kahle Stellen im Gras
	float td = 99.0;
	for (int i = 0; i < trail_count; i++) {
		vec2 ab = trail[i].zw - trail[i].xy;
		td = min(td, length(ps - trail[i].xy - ab * clamp(dot(ps - trail[i].xy, ab) / dot(ab, ab), 0.0, 1.0)));
	}
	float path = 1.0 - smoothstep(0.4, 2.0, td + (n - 0.5) * 1.6);
	worn = max(worn, path);
	vec3 c = mix(g, e, worn) * (1.0 + 0.2 * path);
	float out_k = smoothstep(wall_z + wall_half, wall_z - wall_half, p.y);
	c *= mix(1.0, out_dim, out_k) * (0.91 + 0.18 * st.z);
	float d = abs(p.y - wall_z) - wall_half;
	float base = 1.0 - smoothstep(0.0, 3.5, d + (n - 0.5) * 2.5);
	c = mix(c, wall_dirt * (0.7 + n * 0.6), base * 0.8);
	// Bachbett: Böschung aus nasser Erde, zum Wasser hin dunkler; Licht aus der echten Neigung
	float bk = bed(p);
	float e0 = 0.4;
	float hx = (bed(p + vec2(e0, 0.0)) - bed(p - vec2(e0, 0.0))) * bed_depth / (2.0 * e0);
	float hz = (bed(p + vec2(0.0, e0)) - bed(p - vec2(0.0, e0))) * bed_depth / (2.0 * e0);
	vec3 wet = e * vec3(0.55, 0.5, 0.45);
	c = mix(c, wet * (0.6 + 0.4 * n), smoothstep(0.05, 0.5, bk));
	c *= 1.0 - smoothstep(0.6, 1.0, bk) * 0.5;
	vec3 wn = normalize(vec3(-hx, 1.0, -hz));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	vec2 nn = mix(ng, ne, max(worn, step(0.05, bk))) * nrm_depth * (1.0 - base * 0.8);
	// 17.12. Nässe: feuchte Erde ist dunkler und glänzt matt, in Senken und auf abgetretenen Wegen stehen Pfützen,
	// in denen sich Feuer und Mond spiegeln (echtes Glanzlicht der Lichter, kein Spiegelbild)
	float pn = texture(noise_tex, ps / 11.0 + vec2(0.31, 0.17)).r * 0.6 + n * 0.4;
	float puddle = wetness * smoothstep(0.68, 0.76, pn + worn * 0.06 + bk * 0.3) * (1.0 - base);
	float damp = wetness * (0.55 + 0.45 * smoothstep(0.35, 0.7, n2));
	c *= mix(1.0, 0.85, damp);
	// Pfütze (22.12.: vorher ein schwarzes Loch): spiegelt fahl den grauen Himmel, zum Rand hin ein hellerer nasser Saum
	float pedge = wetness * smoothstep(0.64, 0.7, pn + worn * 0.06 + bk * 0.3) * (1.0 - puddle) * (1.0 - base);
	c = mix(c, c * 0.55, pedge * 0.6);
	float ripple = texture(noise_tex, p * 0.9 + vec2(TIME * 0.02, 0.0)).g;
	c = mix(c, c * 0.35 + vec3(0.11, 0.125, 0.15) * (0.85 + 0.3 * ripple), puddle * 0.9);
	nn *= 1.0 - puddle * 0.9;
	NORMAL_MAP = vec3(nn * 0.5 + 0.5, 1.0);
	ALBEDO = c;
	ROUGHNESS = mix(1.0, mix(0.6, 0.08, puddle), max(damp * 0.6, puddle));
	SPECULAR = mix(0.0, 0.6, max(damp * 0.4, puddle));
}
