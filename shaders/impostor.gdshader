// Festwinkel-Impostor (22.12., Video „Octahedral Impostor“): flacher Umriss zur festen Spielkamera statt eines Modells.
// Bilder aus dem Atlas (tools/impostor/bake.gd): je Wuchsart (kind) `views` Drehungen, in der zweiten Hälfte dieselben
// Bäume kahl. Normale -> Laternen/Mond beleuchten mit Relief; Tiefe -> Figuren verschwinden richtig hinter Stamm und
// Ästen. Funktioniert, weil die Kamera nie dreht (camera_rig.gd, orthogonal).
// 23.12.: Bäume kippen beim Fällen um (forest.gd). Das Bild wird dabei entlang der gekippten Baumachse gelegt.
// INSTANCE_CUSTOM Baum:   x Kippwinkel (> 0,04 = gefällt), y Fallrichtung, z so viel Stamm liegt noch (0…1), w Nadeln (0…1)
// INSTANCE_CUSTOM Stumpf: x Wuchsart
shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, depth_draw_opaque;

uniform sampler2D col_tex : source_color, filter_linear_mipmap;
uniform sampler2D nrm_tex : filter_linear_mipmap;
uniform sampler2D dep_tex : filter_linear;   // R Tiefe zur Baumachse, G Glut
uniform bool stump = false;
uniform float kind = 0.0;
uniform float kinds = 4.0;
uniform float views = 3.0;
uniform vec2 grid = vec2(6.0, 4.0);
uniform vec4 rect = vec4(0.0);     // Zelle im Kamera-Raum: Mitte u, v, Breite, Höhe (Meter)
uniform vec2 cuts[12];             // Stamm am Schnitt: Mitte, Halbmesser
uniform float cut = 0.8;           // m Schnitthöhe
uniform float depth_range = 4.0;   // wie tree.gdshader
uniform vec3 hero = vec3(0.0);     // Fuß des Helden (forest.gd)
uniform vec2 clear_r = vec2(4.5, 7.5);   // m um den Helden im Bild: innen kahl, außen volle Kronen
uniform float wind = 0.007;        // Meter Ausschlag je Meter Höhe

const float UP = 0.81650;          // Kamera-Neigung 35,264°: Höhe -> Bild
const float TOWARDS = 0.57735;     // Höhe -> zur Kamera hin

varying flat vec3 hero_v;           // Brust des Helden im Kamera-Raum
varying flat float in_front;        // Baum steht näher an der Kamera als der Held
varying flat float cell;            // Zelle im Atlas (belaubt)
varying flat vec2 cut_i;
varying flat vec4 state;
varying flat vec3 axis;             // Baumachse im Kamera-Raum
varying flat float scale_s;
varying vec2 local;                 // Meter im aufrechten Bild (vor der Skalierung), Fuß = 0

void vertex() {
	vec3 xa = MODEL_MATRIX[0].xyz;
	vec3 w = MODEL_MATRIX[3].xyz;
	scale_s = length(xa);
	float k = stump ? INSTANCE_CUSTOM.x : kind;
	state = stump ? vec4(0.0, 0.0, 1.0, 1.0) : INSTANCE_CUSTOM;
	cell = k * views + mod(round(atan(-xa.z, xa.x) / (6.2831853 / views)), views);
	cut_i = cuts[int(cell + 0.5)];
	local = rect.xy + vec2(UV.x - 0.5, 0.5 - UV.y) * rect.zw;
	// Baumachse: aufrecht, beim Fällen in Fallrichtung gekippt; Drehpunkt ist der Schnitt
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 to = (VIEW_MATRIX * vec4(sin(state.y), 0.0, cos(state.y), 0.0)).xyz;
	axis = up * cos(state.x) + to * sin(state.x);
	float hinge = state.x > 0.04 ? cut : 0.0;
	// Böen wandern über den Wald; der Fuß bleibt stehen
	float gust = sin(TIME * 0.7 + w.x * 0.11 + w.z * 0.07) + 0.4 * sin(TIME * 1.9 + w.x * 0.5 - w.z * 0.4);
	float u = local.x + max(local.y, 0.0) * wind * gust * max(cos(state.x), 0.0);
	vec2 side = normalize(vec2(axis.y, -axis.x));
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz
			+ (up * hinge + axis * (local.y / UP - hinge) + vec3(side * u, 0.0)) * scale_s;
	hero_v = (VIEW_MATRIX * vec4(hero + vec3(0.0, 1.0, 0.0), 1.0)).xyz;
	in_front = step((VIEW_MATRIX * vec4(hero, 1.0)).z, (VIEW_MATRIX * vec4(w, 1.0)).z);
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
	if (lying) {
		if (h < cut + jag) discard;
		if (h > mix(cut + 0.6, 12.6, state.z) + jag * 2.0) discard;
	}

	// Kronen rund um den Helden sind kahl: Man sieht ihn, die Gegner und den Boden (Max, 23.12.: Bäume so groß wie echt)
	// Beim Umkippen rauschen die Nadeln ins Bild; vom liegenden Stamm fallen sie büschelweise ab.
	float tuft = fract(sin(dot(floor(local * 5.0), vec2(127.1, 311.7))) * 43758.5453);
	float down = smoothstep(0.15, 0.9, state.x);
	float leaves = mix(smoothstep(clear_r.x, clear_r.y, near), state.w, down);
	bool bare = mix(grain, tuft, step(0.5, down)) >= leaves;
	// Was direkt vor ihm steht, wird gerastert durchsichtig (der Fuß bleibt, er hält auf)
	if (in_front > 0.5 && !stump) {
		float keep = mix(0.1, 1.0, smoothstep(1.0, 1.9, near));
		if (grain > (lying ? keep : mix(1.0, keep, smoothstep(0.8, 2.2, h)))) discard;
	}

	float c = cell + (bare ? kinds * views : 0.0);
	vec2 uv = (vec2(mod(c, grid.x), floor(c / grid.x)) + UV) / grid;
	vec2 gx = dFdx(UV) / grid;
	vec2 gy = dFdy(UV) / grid;
	vec4 col = textureGrad(col_tex, uv, gx, gy);
	vec3 n = textureGrad(nrm_tex, uv, gx, gy).rgb * 2.0 - 1.0;
	vec2 dg = textureLod(dep_tex, uv, 0.0).rg;
	float res = (dg.r * 2.0 - 1.0) * depth_range;
	ALBEDO = col.rgb;
	ALPHA = col.a;
	if (disc) {   // Jahresringe, zum Rand Rinde
		float q = length(vec2(x, dy)) / r;
		float ring = 0.5 + 0.5 * sin(q * 34.0 + sin(atan(dy, x) * 3.0) * 1.2);
		ALBEDO = mix(vec3(0.27, 0.215, 0.165), vec3(0.15, 0.115, 0.085), ring * 0.6) * (1.0 - 0.5 * smoothstep(0.8, 0.95, q));
		ALPHA = 1.0;
		n = vec3(0.0, UP, TOWARDS);
		res = -dy * UP - (local.y - cut * UP) * TOWARDS / UP;
	} else if (lying && h < cut + jag + 0.12) {
		ALBEDO = vec3(0.25, 0.195, 0.145);     // frisches Holz am Bruch
	}
	ALPHA_SCISSOR_THRESHOLD = 0.5;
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
