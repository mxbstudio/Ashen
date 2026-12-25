// Festwinkel-Impostor (22.12., Video „Octahedral Impostor“): flacher Umriss zur festen Spielkamera statt eines Modells.
// Bilder aus dem Atlas (tools/impostor/bake.gd): je Wuchsart (kind) `views` Drehungen, in der zweiten Hälfte dieselben
// Bäume kahl; letzte Spalte: entastete Stämme als Streifen. Normale -> Laternen/Mond beleuchten mit Relief; Tiefe -> Figuren verschwinden richtig hinter Stamm und
// Ästen. Funktioniert, weil die Kamera nie dreht (camera_rig.gd, orthogonal).
// 23.12.: Bäume kippen beim Fällen um (forest.gd). Das Bild wird dabei entlang der gekippten Baumachse gelegt.
// INSTANCE_CUSTOM Baum:   x Kippwinkel (> 0,04 = gefällt), y Fallrichtung; stehend z Fallkerb, w Fällschnitt (0…1);
//                         liegend z entastet (0…1), w so viele Stücke Stamm liegen noch (Bruchteil = Kerbe am nächsten)
// INSTANCE_CUSTOM Stumpf: x Wuchsart
shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, depth_draw_opaque;

uniform sampler2D col_tex : source_color, filter_linear_mipmap;
uniform sampler2D nrm_tex : filter_linear_mipmap;
uniform sampler2D dep_tex : filter_nearest;  // R Tiefe zur Baumachse in Stufen, B Rest dazwischen, G Glut
#ifdef TUSCHE
uniform sampler2D striche_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D rinde_tex : repeat_enable, filter_linear_mipmap;   // aus Max' Vorbild (tools/look/bild_teile.py)
#endif
uniform bool stump = false;
uniform float kind = 0.0;
uniform float kinds = 4.0;
uniform float views = 3.0;
uniform vec2 grid = vec2(7.0, 4.0);
uniform vec4 rect = vec4(0.0);     // Zelle im Kamera-Raum: Mitte u, v, Breite, Höhe (Meter)
uniform vec2 cuts[12];             // Stamm am Schnitt: Mitte, Halbmesser
uniform float cut = 0.8;           // m Schnitthöhe
uniform float top = 12.0;          // m Stammhöhe
uniform float pieces = 7.0;
uniform vec2 spine[108];           // Stammlinie je Zelle, 9 Punkte von cut bis top: Mitte, Halbmesser
uniform float strips[12];          // linker Rand des Stamm-Streifens in der Zelle
uniform float depth_range = 4.0;   // wie tree.gdshader
uniform vec3 hero = vec3(0.0);     // Fuß des Helden (forest.gd)
uniform vec2 clear_r = vec2(4.5, 7.5);   // m um den Helden im Bild: innen kahl, außen volle Kronen
uniform float wind = 0.007;        // Meter Ausschlag je Meter Höhe

const float UP = 0.81650;          // Kamera-Neigung 35,264°: Höhe -> Bild
const float TOWARDS = 0.57735;     // Höhe -> zur Kamera hin

varying flat vec3 hero_v;           // Brust des Helden im Kamera-Raum
varying flat float cell;            // Zelle im Atlas (belaubt)
varying flat vec2 cut_i;
varying flat vec4 state;
varying flat vec3 axis;             // Baumachse im Kamera-Raum
varying flat float scale_s;
varying flat vec3 kerf;              // Kerbe im liegenden Stamm: Höhe, Mitte, Halbmesser
varying flat float strip;
varying flat float fall_side;       // zu welcher Bildseite er fällt
varying vec2 local;                 // Meter im aufrechten Bild (vor der Skalierung), Fuß = 0

void vertex() {
	vec3 xa = MODEL_MATRIX[0].xyz;
	vec3 w = MODEL_MATRIX[3].xyz;
	scale_s = length(xa);
	float k = stump ? INSTANCE_CUSTOM.x : kind;
	state = stump ? vec4(0.0, 0.0, 1.0, 1.0) : INSTANCE_CUSTOM;
	cell = k * views + mod(round(atan(-xa.z, xa.x) / (6.2831853 / views)), views);
	cut_i = cuts[int(cell + 0.5)];
	strip = strips[int(cell + 0.5)];
	float left = ceil(state.w - 0.001);   // so viele Stücke hängen noch zusammen
	float at = clamp((left - 1.0) / pieces, 0.0, 0.999) * 8.0;
	int j = int(cell + 0.5) * 9 + int(at);
	kerf = vec3(mix(cut, top, at / 8.0), mix(spine[j], spine[j + 1], fract(at)));
	local = rect.xy + vec2(UV.x - 0.5, 0.5 - UV.y) * rect.zw;
	// Baumachse: aufrecht, beim Fällen in Fallrichtung gekippt; Drehpunkt ist der Schnitt
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 to = (VIEW_MATRIX * vec4(sin(state.y), 0.0, cos(state.y), 0.0)).xyz;
	axis = up * cos(state.x) + to * sin(state.x);
	fall_side = sign(to.x);
	float hinge = state.x > 0.04 ? cut : 0.0;
	// Böen wandern über den Wald; der Fuß bleibt stehen
	float gust = sin(TIME * 0.7 + w.x * 0.11 + w.z * 0.07) + 0.4 * sin(TIME * 1.9 + w.x * 0.5 - w.z * 0.4);
	float u = local.x + max(local.y, 0.0) * wind * gust * max(cos(state.x), 0.0);
	vec2 side = normalize(vec2(axis.y, -axis.x));
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz
			+ (up * hinge + axis * (local.y / UP - hinge) + vec3(side * u, 0.0)) * scale_s;
	hero_v = (VIEW_MATRIX * vec4(hero + vec3(0.0, 1.0, 0.0), 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	bool lying = state.x > 0.04;
	float h = local.y / UP;                 // Meter am Stamm entlang
	float near = length(VERTEX.xy - hero_v.xy);
	float x = local.x - cut_i.x;
	float jag = 0.10 * abs(fract(x * 7.0) * 2.0 - 1.0) + 0.05 * fract(x * 17.0);   // zackige Bruchkante

	// Schnittfläche des Stumpfs: helle Scheibe von schräg oben
	float r = cut_i.y;
	float dy = (local.y - cut * UP) / TOWARDS;
	bool disc = stump && x * x + dy * dy < r * r;
	if (stump && !disc && h > cut - sqrt(max(r * r - x * x, 0.0)) * TOWARDS / UP) discard;
	bool stem = false;                      // entastet
	vec3 wood = vec3(0.0);                  // frisches Holz: Farbe, 0 = keins
	if (lying) {
		float end = mix(cut, top, ceil(state.w - 0.001) / pieces);
		if (h < cut + jag) discard;
		if (state.w < pieces && h > end) discard;
		if (h < cut + jag + 0.12 || (state.w < pieces && h > end - 0.07)) wood = vec3(0.4, 0.31, 0.22);
		// entasten: vom Fuß zur Spitze; Äste wachsen schräg nach oben, darum folgt die Grenze ihnen
		stem = h - 0.6 * abs(x) - 0.35 * fract(x * 5.3) < mix(0.25, 1.1, state.z) * top || state.z >= 1.0;
		stem = stem && state.z > 0.0;
		// Kerbe von oben, bis das Stück durch ist
		float deep = ceil(state.w - 0.001) - state.w;
		float d = (kerf.z + (local.x - kerf.y) * fall_side) / (2.0 * kerf.z);   // 0 = Oberseite, 1 = unten
		float open = 0.22 * (deep + 0.12 - d) - abs(h - kerf.x);
		if (state.z >= 1.0 && deep > 0.02 && open > 0.0) {
			wood = vec3(0.46, 0.36, 0.26) * mix(0.35, 1.0, smoothstep(0.09, 0.0, open));
			if (d < deep * 0.35 && open > 0.03) discard;
		}
	} else if (!stump && state.z > 0.0) {
		// Fallkerb auf der Fallseite, etwas höher der Fällschnitt von der anderen
		float e = (cut_i.y - x * fall_side) / (2.0 * cut_i.y);   // 0 = Rand der Fallseite, 1 = gegenüber
		float a = 0.75 * (state.z * 0.5 + 0.06 - e) - abs(h - cut + 0.02 - 0.12 * (0.5 - e)) * (h > cut ? 0.9 : 1.8);
		float b = 0.55 * (state.w * 0.42 + 0.06 - (1.0 - e)) - abs(h - cut - 0.1) * 1.2;
		float in_a = a;
		if (state.w > 0.0 && b > a) in_a = b;
		if (in_a > 0.0 && abs(h - cut) < 0.6) {
			wood = vec3(0.5, 0.39, 0.28) * mix(0.4, 1.0, smoothstep(0.22, 0.02, in_a)) * (0.85 + 0.3 * fract(h * 23.0 + x * 3.0));
			if (min(e, 1.0 - e) < 0.12 && in_a > 0.1) discard;
		}
	}

	// Kronen rund um den Helden sind kahl: Man sieht ihn, die Gegner und den Boden (Max, 23.12.: Bäume so groß wie echt).
	// Beim Umkippen rauschen die Nadeln ins Bild.
#ifdef TUSCHE
	bool bare = true;   // V2: toter Wald wie im Vorbild: hohe nackte Stämme, Äste erst oben und nie vor dem Helden
	if (!stump) {
		vec2 sp = spine[int(cell + 0.5) * 9 + int(clamp((h - cut) / (top - cut), 0.0, 0.99) * 8.0)];
		float low = mix(0.50, 1.3, smoothstep(clear_r.y, clear_r.x, near + 0.8 * fract(x * 3.1))) * top;
		if (h > cut && abs(local.x - sp.x) > sp.y * 1.15 && h - 0.6 * abs(x) < low && (!lying || state.z <= 0.0)) discard;
	}
#else
	float down = smoothstep(0.15, 0.9, state.x);
	bool bare = grain >= mix(smoothstep(clear_r.x, clear_r.y, near), 1.0, down);
#endif
	float cols = grid.x - 1.0;
	float c = cell + (bare ? kinds * views : 0.0);
	vec2 uv = (vec2(mod(c, cols), floor(c / cols)) + UV) / grid;
	if (stem) {
		float u = UV.x - strip;
		if (u < 0.002 || u > 1.0 / views - 0.002) discard;
		uv = vec2(cols + u + mod(cell, views) / views, floor(cell / views) + UV.y) / grid;
	}
	vec2 gx = dFdx(UV) / grid;
	vec2 gy = dFdy(UV) / grid;
	vec4 col = textureGrad(col_tex, uv, gx, gy);
	vec3 n = textureGrad(nrm_tex, uv, gx, gy).rgb * 2.0 - 1.0;
	// Von Hand gefiltert: Die Grafikkarte mittelt nur in 8 Bit, das gäbe wieder Stufen auf der Rinde
	vec2 tx = uv * vec2(textureSize(dep_tex, 0)) - 0.5;
	ivec2 at = ivec2(floor(tx));
	vec2 f = fract(tx);
	vec3 dg = mix(mix(texelFetch(dep_tex, at, 0).rgb, texelFetch(dep_tex, at + ivec2(1, 0), 0).rgb, f.x),
			mix(texelFetch(dep_tex, at + ivec2(0, 1), 0).rgb, texelFetch(dep_tex, at + ivec2(1, 1), 0).rgb, f.x), f.y);
	float res = ((dg.r * 255.0 + dg.b) / 254.0 * 2.0 - 1.0) * depth_range;
	ALBEDO = col.rgb;
	ALPHA = col.a;
	if (disc) {   // Jahresringe, zum Rand Rinde
		float q = length(vec2(x, dy)) / r;
		float ring = 0.5 + 0.5 * sin(q * 34.0 + sin(atan(dy, x) * 3.0) * 1.2);
		ALBEDO = mix(vec3(0.27, 0.215, 0.165), vec3(0.15, 0.115, 0.085), ring * 0.6) * (1.0 - 0.5 * smoothstep(0.8, 0.95, q));
		ALPHA = 1.0;
		n = vec3(0.0, UP, TOWARDS);
		res = -dy * UP - (local.y - cut * UP) * TOWARDS / UP;
	} else if (wood.r > 0.0) {
		ALBEDO = wood;
	}
	ALPHA_SCISSOR_THRESHOLD = 0.5;
#ifdef TUSCHE
	if (wood.r <= 0.0 && !disc) {   // Rinde aus dem Bild
		vec2 s = mix(spine[int(cell + 0.5) * 9 + int(clamp((h - cut) / (top - cut), 0.0, 0.99) * 8.0)], cut_i, step(h, cut));
		float q = clamp((local.x - s.x) / max(s.y, 0.02), -1.0, 1.0);   // quer über den Stamm, −1 … 1
		vec3 bark = textureGrad(rinde_tex, vec2((2.5 + 0.34 * q) / 4.0, -h * 0.30 + cell * 0.23), vec2(dFdx(local.x), 0.0), vec2(0.0, dFdy(local.y) * 0.3)).rgb;
		float tone = dot(col.rgb, vec3(0.33));
		ALBEDO = pow(bark * 1.15 * (0.8 + 0.45 * smoothstep(0.01, 0.10, tone)), vec3(2.2)) * 1.9;
	}
#endif
	EMISSION = vec3(1.0, 0.36, 0.08) * dg.g * (0.55 + 0.3 * sin(TIME * 1.3 + cell)) * (disc ? 0.0 : 1.0);
	// Normale mit der Achse drehen
	vec2 t = normalize(axis.xy);
	NORMAL = normalize(vec3(vec2(t.y, -t.x) * n.x + t * n.y, n.z));
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	LIGHT_VERTEX = VERTEX + vec3(0.0, 0.0, res * scale_s);   // Licht und Schatten treffen den Baum, nicht das Viereck
	vec4 p = PROJECTION_MATRIX * vec4(LIGHT_VERTEX, 1.0);
	DEPTH = p.z / p.w * 0.5 + 0.5;   // Compatibility: Tiefe 0…1
}
