// Funken über Feuern (20. Chat, Dunkelheits-Look abrunden): aus jeder nahen Flamme steigen glühende Funken auf,
// werden langsamer, taumeln im Wind und verlöschen. Wie die Asche ohne Zustand: jeder Funke ist ein kleines Viereck,
// das dieser Shader aus Zeit und Nummer bewegt (scripts/ash_fall.gd baut das Netz). Additiv, mit Tiefentest
// (hinter Dächern verdeckt), nur im Blickfeld des Helden (wie Flammen).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec4 src[8];              // Flammen: x, y, z, Art (0 Feuer, 1 Fackel, 2 Torfeuer, 4 Leuchtfeuer)
uniform int src_count = 0;
uniform int per_src = 16;         // Funken je Flamme
uniform vec3 hero = vec3(0.0);
uniform vec2 view_dir = vec2(0.0, 1.0);
uniform float view_cos = 0.0;
uniform float view_back = 1.2;
uniform float view_offset = 0.0;
uniform float hero_lit = 0.0;
uniform float night = 1.0;
uniform float px_world = 0.02;
uniform float tilt_on = 1.0;
uniform float tilt_inner = 0.1;
uniform float tilt_soft = 0.3;

varying vec3 v_col;
varying float v_blur;

float h1(float n) {
	return fract(sin(n * 12.9898 + 1.618) * 43758.5453);
}

void vertex() {
	float id = UV2.x;
	int si = int(mod(id, 8.0));
	float m = floor(id / 8.0);           // Nummer des Funkens an dieser Flamme
	v_col = vec3(0.0);
	v_blur = 0.0;
	vec4 s = src[si];
	int kind = int(s.w + 0.5);
	float want = float(per_src) * (kind == 1 ? 0.35 : (kind == 2 ? 0.5 : 1.0));   // Fackeln funken weniger
	if (si >= src_count || m >= want) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		float a = h1(id * 1.7);
		float b = h1(id * 2.9 + 0.3);
		float c = h1(id * 4.3 + 0.6);
		float life = 1.0 + 1.6 * a;
		float ph = TIME / life + b;
		float cyc = floor(ph);
		float tl = (ph - cyc) * life;                   // Sekunden seit dem Aufsteigen
		float k = tl / life;                            // 0 … 1
		float r1 = h1(id * 5.3 + cyc * 1.37);
		float r2 = h1(id * 6.1 + cyc * 2.11 + 0.4);
		float ang = r1 * 6.2832;
		vec2 off = vec2(cos(ang), sin(ang)) * (0.08 + 0.25 * r2) * (kind == 0 ? 1.0 : 0.5);
		float up = 1.3 + 1.6 * r2;                      // Anfangstempo nach oben (m/s)
		float y = s.y + up * tl - 0.35 * up * tl * tl / life;   // wird oben langsamer
		vec2 drift = off * (1.0 + 1.5 * tl) + vec2(0.12, 0.2) * tl * tl
				+ 0.18 * vec2(sin(tl * (4.0 + 3.0 * c) + id), cos(tl * (3.0 + 2.0 * a) + id)) * tl;
		vec3 wp = vec3(s.x + drift.x, y, s.z + drift.y);
		// Blickfeld (wie bei Flammen und Asche)
		vec2 to_p = wp.xz - hero.xz;
		float dist_h = length(to_p);
		vec2 to_v = to_p + normalize(view_dir) * view_offset;
		float in_view = smoothstep(view_cos, 1.0, dot(to_v / max(length(to_v), 0.001), normalize(view_dir)));
		float back = 1.0 - smoothstep(view_back * 0.3, view_back * 2.0, dist_h);
		float vis = max(max(in_view, back), hero_lit);
		// heiß (gelb) -> orange -> dunkelrot, flackert, verlöscht
		float heat = 1.0 - k;
		vec3 col = mix(vec3(0.55, 0.08, 0.01), vec3(1.0, 0.45, 0.08), smoothstep(0.2, 0.7, heat));
		col = mix(col, vec3(1.0, 0.85, 0.45), smoothstep(0.8, 1.0, heat));
		float flick = 0.7 + 0.3 * sin(TIME * (9.0 + 7.0 * c) + id * 3.0);
		float fade = smoothstep(0.0, 0.06, k) * (1.0 - smoothstep(0.55, 1.0, k));
		col *= fade * flick * vis * mix(0.45, 1.0, night) * 2.4;
		// Unschärfe wie der Tilt-Shift
		vec4 vp = VIEW_MATRIX * vec4(wp, 1.0);
		vec4 clip = PROJECTION_MATRIX * vp;
		float sy = 0.5 - 0.5 * clip.y / clip.w;
		float blur = tilt_on * smoothstep(tilt_inner, tilt_inner + tilt_soft, abs(sy - 0.45));
		float size = (0.035 + 0.03 * c) * (1.0 + 0.4 * heat);
		float grow = 1.0 + 2.4 * blur;
		float sz = max(size * grow, px_world * 2.0);
		col *= pow(size / sz, 1.1) * mix(1.0, grow * 0.9, blur);
		v_col = col;
		v_blur = blur;
		vec3 right = INV_VIEW_MATRIX[0].xyz;
		vec3 upv = INV_VIEW_MATRIX[1].xyz;
		// leicht in Flugrichtung gestreckt (Funkenschweif)
		vec2 cr = VERTEX.xy * vec2(1.0, mix(1.0, 1.8, heat * (1.0 - blur)));
		vec3 world = wp + (right * cr.x + upv * cr.y) * sz;
		if (dot(col, vec3(1.0)) < 0.002) {
			POSITION = vec4(2.0, 2.0, 2.0, 1.0);
		} else {
			POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));
		}
	}
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r2 = dot(d, d);
	float m = mix(exp(-r2 * 3.5), (1.0 - smoothstep(0.5, 1.0, sqrt(r2))) * 0.55, v_blur);
	if (m < 0.004) {
		discard;
	}
	ALBEDO = v_col;
	ALPHA = m;
}
