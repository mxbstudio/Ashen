// Festwinkel-Impostor (22.12., Video „Octahedral Impostor“): flacher Umriss zur festen Spielkamera statt eines Modells.
// Bilder aus dem Atlas (tools/impostor/bake.gd): je Baumart ein Atlas: `views` Drehungen, darunter dieselben
// Bäume kahl; letzte Spalte: entastete Stämme als Streifen. Normale -> Laternen/Mond beleuchten mit Relief; Tiefe -> Figuren verschwinden richtig hinter Stamm und
// Ästen. Funktioniert, weil die Kamera nie dreht (camera_rig.gd, orthogonal).
// 23.12.: Bäume kippen beim Fällen um (forest.gd). Das Bild wird dabei entlang der gekippten Baumachse gelegt.
// INSTANCE_CUSTOM Baum:   x Kippwinkel (> 0,04 = gefällt), y Fallrichtung; stehend z Fallkerb, w Fällschnitt (0…1);
//                         fallend (w < 0) z Biegung der Krone, w -1…-9 Krone wieder dicht;
//                         liegend z entastet (0…1), w so viele Stücke Stamm liegen noch (Bruchteil = Kerbe am nächsten)
shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, depth_draw_opaque;

uniform sampler2D col_tex : source_color, filter_linear_mipmap;
uniform sampler2D nrm_tex : filter_linear_mipmap;
uniform sampler2D dep_tex : filter_nearest;  // R Tiefe zur Baumachse in Stufen, B Rest dazwischen
uniform bool stump = false;
const float views = 3.0;           // Drehungen; darunter dieselben kahl
const vec2 grid = vec2(4.0, 2.0);
uniform vec4 rect = vec4(0.0);     // Zelle im Kamera-Raum: Mitte u, v, Breite, Höhe (Meter)
uniform float cut = 0.8;           // m Schnitthöhe
uniform float top = 12.0;          // m Stammhöhe
uniform float pieces = 7.0;
uniform vec2 spine[27];           // Stammlinie je Zelle, 9 Punkte von cut bis top: Mitte, Halbmesser
uniform float strips[3];          // linker Rand des Stamm-Streifens in der Zelle
uniform float depth_range = 5.0;   // wie tree.gdshader
uniform vec3 hero = vec3(0.0);     // Fuß des Helden (forest.gd)
uniform vec2 clear_r = vec2(5.5, 8.5);   // forest.gd CLEAR
uniform float wind = 0.007;        // Meter Ausschlag je Meter Höhe

const float UP = 0.81650;          // Kamera-Neigung 35,264°: Höhe -> Bild
const float TOWARDS = 0.57735;     // Höhe -> zur Kamera hin

varying flat vec3 hero_v;           // Brust des Helden im Kamera-Raum
varying flat float cell;            // Zelle im Atlas (belaubt)
varying flat vec2 cut_i;
varying flat vec4 state;
varying flat vec3 axis;             // Baumachse im Kamera-Raum
varying flat float down;             // 0…1 gefällt: Krone auch am Helden dicht
varying flat float scale_s;
varying flat vec3 kerf;              // Kerbe im liegenden Stamm: Höhe, Mitte, Halbmesser
varying flat float strip;
varying flat float fall_side;       // zu welcher Bildseite er fällt
varying vec2 local;                 // Meter im aufrechten Bild (vor der Skalierung), Fuß = 0

void vertex() {
	vec3 xa = MODEL_MATRIX[0].xyz;
	vec3 w = MODEL_MATRIX[3].xyz;
	scale_s = length(xa);
	state = stump ? vec4(0.0, 0.0, 1.0, 1.0) : INSTANCE_CUSTOM;
	down = step(0.04, state.x);
	float bend = 0.0;
	if (state.w < 0.0) {
		bend = state.z;
		down = clamp((-state.w - 1.0) / 8.0, 0.0, 1.0);
		state.zw = vec2(0.0, pieces);
	}
	cell = mod(round(atan(-xa.z, xa.x) / (6.2831853 / views)), views);
	cut_i = spine[int(cell + 0.5) * 9] * vec2(1.0, 1.08);   // die Rinde steht etwas über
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
	float high = max(local.y / UP - hinge, 0.0);
	vec3 whip = (to * cos(state.x) - up * sin(state.x)) * bend * high * high / top;   // die Krone hängt nach
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz
			+ (up * hinge + axis * (local.y / UP - hinge) + whip + vec3(side * u, 0.0)) * scale_s;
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
	float jag = 0.22 * fract(sin(floor(x * 24.0) * 12.9898) * 43758.5) + 0.05 * abs(fract(x * 24.0) - 0.5);   // gerissene Fasern

	// Rund um den Helden sind Stämme abgebrochen (1.1.): nichts verdeckt ihn und die Gegner. Wird der Baum gefällt, steht er ganz da.
	float broken = mix(1.3, 15.0, max(pow(smoothstep(clear_r.x, clear_r.y + 2.0, near), 1.6), smoothstep(0.0, 0.05, state.z)));
	if (!lying && !stump && (h > broken + jag * 2.0 + 0.5 * fract(sin(floor(local.x * 7.0) * 78.2) * 437.5)
			|| broken < 2.0 + 7.0 * grain && abs(x) > cut_i.y * 1.1 && h > cut * (1.9 - 0.65 * abs(x) / cut_i.y))) discard;   // am Stumpf hängen keine Zweige mehr, nur Wurzeln

	// Schnittfläche des Stumpfs: helle Scheibe von schräg oben
	float r = cut_i.y;
	float dy = (local.y - cut * UP) / TOWARDS;
	bool disc = stump && x * x + dy * dy < r * r;
	if (stump && !disc && h > cut - sqrt(max(r * r - x * x, 0.0)) * TOWARDS / UP) discard;
	bool stem = stump;                      // entastet
	vec3 wood = vec3(0.0);                  // frisches Holz: Farbe, 0 = keins
	if (lying) {
		float end = mix(cut, top, ceil(state.w - 0.001) / pieces);
		if (h < cut + jag) discard;
		if (state.w < pieces && h > end) discard;
		if ((h < cut + jag + 0.12 && abs(x) < cut_i.y) || (state.w < pieces && h > end - 0.07)) wood = vec3(0.3, 0.235, 0.17) * (0.7 + 0.6 * fract(floor(x * 24.0) * 0.37));
		// entasten: vom Fuß zur Spitze; Äste wachsen schräg nach oben, darum folgt die Grenze ihnen
		stem = h - 0.6 * abs(x) - 0.35 * fract(x * 5.3) < mix(0.05, 1.1, state.z) * (rect.y + rect.w * 0.5) / UP || state.z >= 1.0;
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
	// Fällt der Baum, ist seine Krone gleich wieder dicht.
	bool bare = grain >= mix(smoothstep(clear_r.x, clear_r.y, near), 1.0, down);
	vec2 uv = (vec2(cell, bare ? 1.0 : 0.0) + UV) / grid;
	if (stem) {
		float u = UV.x - strip;
		if (u < 0.002 || u > 0.498) discard;
		uv = vec2(views + mod(cell, 2.0) * 0.5 + u, floor(cell / 2.0) + UV.y) / grid;
	}
	vec2 gx = dFdx(UV) / grid;
	vec2 gy = dFdy(UV) / grid;
	vec4 col = textureGrad(col_tex, uv, gx, gy);
	if (col.a < 0.5 && !disc) discard;      // zwischen den Zweigen: der Rest der Rechnung entfällt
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
	// Normale mit der Achse drehen
	vec2 t = normalize(axis.xy);
	NORMAL = normalize(vec3(vec2(t.y, -t.x) * n.x + t * n.y, n.z));
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	LIGHT_VERTEX = VERTEX + vec3(0.0, 0.0, res * scale_s);   // Licht und Schatten treffen den Baum, nicht das Viereck
	vec4 p = PROJECTION_MATRIX * vec4(LIGHT_VERTEX, 1.0);
	DEPTH = p.z / p.w * 0.5 + 0.5;   // Compatibility: Tiefe 0…1
}
