// Asche als echte 3D-Teilchen (20. Chat, Wunsch Max: „Asche wirkt nicht wirklich 3D“). Ersetzt die gemalte Asche im
// Dunkelheits-Shader. Ein Netz aus vielen kleinen Vierecken (scripts/ash_fall.gd), jedes ist eine Flocke. Wo sie ist,
// rechnet dieser Shader allein aus der Zeit und ihrer Nummer aus (kein Zustand, keine Teilchen-Physik – läuft so auch
// auf schwachen Handys und im Browser):
// - sie trudelt langsam herab wie Schnee (dreht sich, pendelt, blitzt auf, wenn sie flach zum Licht steht),
// - landet am Boden und verglimmt dort, dann fängt sie oben an einer neuen Stelle an,
// - liegt wirklich in der Welt: Dächer, Bäume, Mauern verdecken sie (Tiefentest), nahe Flocken sind größer,
// - wird außerhalb des scharfen Tilt-Shift-Streifens und weit vor/hinter dem Helden zur weichen, großen Scheibe,
// - ist nur im Licht sichtbar (gleiche Lichtliste wie die Dunkelheit) und glüht nahe an Flammen auf.
// Additiv über die Dunkelheit gezeichnet (render_priority höher als darkness.gd): leuchtet nur, wo Licht sie trifft.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec4 lights[12];          // die nächsten Lichter: x, z, Radius, Art (wie im Dunkelheits-Shader)
uniform int light_count = 0;
uniform vec2 lamp_pos = vec2(0.0);// Laterne des Helden
uniform float lamp_r = 0.0;
uniform float night = 1.0;
uniform vec3 hero = vec3(0.0);
uniform vec2 view_dir = vec2(0.0, 1.0);
uniform float view_cos = 0.0;
uniform float view_back = 1.2;
uniform float view_offset = 0.0;
uniform float hero_lit = 0.0;
uniform float lamp_all = 1.0;
uniform float village_sight = 1.0;
uniform float wall_z = -12.0;
// Kasten um den Helden, in dem die Flocken liegen (an der Kamera ausgerichtet, damit er genau das Bild abdeckt)
uniform vec2 axis_r = vec2(0.7071, -0.7071);   // Bildschirm-rechts am Boden
uniform vec2 axis_f = vec2(-0.7071, -0.7071);  // Bildschirm-oben am Boden
uniform vec2 box = vec2(20.0, 50.0);           // Breite, Tiefe (m)
uniform vec2 box_shift = vec2(0.0, 3.0);       // Mitte des Kastens gegenüber dem Helden (m, rechts/oben)
uniform float top = 5.5;          // m – hier oben beginnen die Flocken
uniform float fall = 0.45;        // m/s – so schnell sinken sie (wie Schnee)
uniform float lie = 3.5;          // s – so lange liegen sie am Boden und verglimmen
uniform float flake = 0.075;      // m – Größe einer Flocke
uniform float px_world = 0.02;    // m – so groß ist ein Bildpunkt in der Welt (Flocken nie kleiner, sonst flimmern sie)
uniform float bright = 1.0;       // Helligkeit gesamt
uniform float ember_share = 0.14; // so viele Flocken sind Glut
uniform float tilt_on = 1.0;
uniform float tilt_inner = 0.1;
uniform float tilt_soft = 0.3;
uniform int count = 700;

varying vec3 v_col;
varying float v_blur;

float h1(float n) {
	return fract(sin(n * 12.9898 + 4.1414) * 43758.5453);
}

// Farben je Lichtart (wie light_mid im Dunkelheits-Shader)
vec3 light_mid(int k) {
	if (k == 1) { return vec3(1.0, 0.42, 0.09); }
	if (k == 2) { return vec3(0.95, 0.32, 0.06); }
	if (k == 3) { return vec3(1.0, 0.68, 0.28); }
	if (k == 4) { return vec3(1.0, 0.55, 0.16); }
	return vec3(1.0, 0.5, 0.14);
}

void vertex() {
	float id = UV2.x;
	v_col = vec3(0.0);
	v_blur = 0.0;
	if (id >= float(count)) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);   // nicht gebraucht: außerhalb des Bildes
	} else {
		float a = h1(id * 1.31);
		float b = h1(id * 2.17 + 0.5);
		float c = h1(id * 3.73 + 0.25);
		float e = h1(id * 5.11 + 0.75);
		float t = TIME;
		float speed = fall * (0.65 + 0.7 * a);                 // manche sinken schneller
		float start = top * (0.8 + 0.4 * b);
		float fall_t = start / max(speed, 0.01);
		float period = fall_t + lie * (0.6 + 0.8 * c);
		float ph = t / period + e;
		float cyc = floor(ph);
		float tc = (ph - cyc) * period;                       // Sekunden in dieser Runde
		float tf = min(tc, fall_t);                           // so lange fällt sie schon
		float landed = step(fall_t, tc);
		// jede Runde eine neue Stelle (Welt-fest: die Flocken bleiben liegen, wenn der Held läuft)
		float s1 = h1(id * 7.7 + cyc * 3.31);
		float s2 = h1(id * 9.1 + cyc * 5.77 + 0.3);
		float t0 = t - tc;                                    // Beginn dieser Runde
		// leichter Wind + Pendeln/Trudeln
		vec2 wind = vec2(0.06, 0.1);
		float w1 = 0.6 + 0.9 * c;
		float w2 = 0.5 + 0.8 * a;
		vec2 sway = vec2(sin(tf * w1 + id), cos(tf * w2 + id * 1.7)) * (0.18 + 0.2 * b);
		vec2 wpos = vec2(s1 * box.x, s2 * box.y);             // im Kasten-Raster (rechts, oben)
		vec2 drift = wind * (t0 + tf) + sway;
		// Kasten folgt dem Helden: Flocken, die hinten herausfallen, kommen vorne wieder herein (außerhalb des Bildes)
		vec2 hk = vec2(dot(hero.xz, axis_r), dot(hero.xz, axis_f)) + box_shift;
		vec2 k = wpos + vec2(dot(drift, axis_r), dot(drift, axis_f));
		k = hk + (fract((k - hk) / box + 0.5) - 0.5) * box;
		vec2 q = axis_r * k.x + axis_f * k.y;                 // zurück in die Welt (x, z)
		float y = mix(start - speed * tf + 0.06 * sin(tf * 2.3 + id), 0.03, landed);
		vec3 wp = vec3(q.x, y, q.y);

		// Licht an der Flocke (in ihrer Höhe – sie leuchtet auf, wenn sie durch den Fackelschein fällt)
		float al = 0.0;
		int kind = 0;
		float near_flame = 0.0;
		for (int i = 0; i < 12; i++) {
			if (i >= light_count) {
				break;
			}
			vec4 l = lights[i];
			float d = length(vec3(q.x - l.x, y - 1.4, q.y - l.y));
			float v = 1.0 - smoothstep(l.z * 0.4, l.z * 1.0, d);
			if (v > al) {
				al = v;
				int kk = int(l.w + 0.5);
				kind = kk >= 10 ? kk - 10 : kk;
			}
			near_flame = max(near_flame, 1.0 - smoothstep(0.5, 3.5, d));
		}
		if (lamp_r > 0.0) {
			float d = length(vec3(q.x - lamp_pos.x, y - 1.2, q.y - lamp_pos.y));
			float v = (1.0 - smoothstep(lamp_r * 0.4, lamp_r * 1.05, d)) * mix(0.35, 1.0, night);
			if (v > al) {
				al = v;
				kind = 3;
			}
		}
		// Blickfeld des Helden (wie im Dunkelheits-Shader): hinter ihm sieht man die Flocken nicht
		vec2 to_p = q - hero.xz;
		float dist_h = length(to_p);
		vec2 to_v = to_p + normalize(view_dir) * view_offset;
		float in_view = smoothstep(view_cos, 1.0, dot(to_v / max(length(to_v), 0.001), normalize(view_dir)));
		float back = 1.0 - smoothstep(view_back * 0.3, view_back * 2.0, dist_h);
		float vis = max(max(in_view, back), hero_lit);
		vis = max(vis, smoothstep(wall_z - 1.0, wall_z + 2.0, q.y) * (1.0 - village_sight));
		if (dist_h < lamp_r * 1.05) {
			vis = max(vis, lamp_all);
		}
		float seen = max(al, (1.0 - night) * 0.22) * vis;

		// Trudeln: die Flocke dreht sich – von der Kante gesehen schmal, flach zum Licht blitzt sie kurz auf
		float spin = tf * (1.2 + 2.2 * e) + id * 2.0;
		float face = abs(cos(spin));
		float glint = pow(face, 10.0) * (1.0 - landed);
		float is_ember = step(1.0 - ember_share, c);
		float hot = smoothstep(0.45, 0.85, al) * night;

		// Helligkeit und Farbe
		float fade_in = smoothstep(0.0, 1.5, tc);
		float lie_t = max(tc - fall_t, 0.0) / max(period - fall_t, 0.01);   // 0 … 1 am Boden
		float on_ground = mix(1.0, (1.0 - lie_t) * 0.6, landed);
		vec3 ash_c = mix(vec3(0.62, 0.6, 0.57), mix(vec3(0.95, 0.85, 0.72), light_mid(kind), 0.25), smoothstep(0.0, 1.0, al) * night * 0.8);
		vec3 col = ash_c * seen * (0.7 + 0.3 * face + 1.2 * glint) * on_ground;
		// Glut: glimmt im Licht nahe der Flamme auf, am Boden verglimmt sie langsam (pulsierend)
		float glow = is_ember * max(hot, near_flame * night) * vis;
		float smoulder = mix(0.75 + 0.25 * sin(t * (3.0 + 4.0 * a) + id), (1.0 - lie_t) * (1.0 - lie_t) * (0.6 + 0.4 * sin(t * 5.0 + id)), landed);
		col += vec3(1.0, 0.38, 0.07) * glow * smoulder * 1.6;
		// Glut nahe am Feuer, die nicht im Hauptlicht steht (Funken), bleibt trotzdem sichtbar
		col *= fade_in * bright;

		// Lage im Bild: Größe, Tiefe, Unschärfe
		vec4 vp = VIEW_MATRIX * vec4(wp, 1.0);
		vec4 vh = VIEW_MATRIX * vec4(hero.x, 0.8, hero.z, 1.0);
		float dz = vp.z - vh.z;                               // > 0: näher an der Kamera als der Held
		float persp = clamp(1.0 + dz * 0.035, 0.7, 1.9);      // nahe Flocken größer (Kamera ist orthografisch)
		vec4 clip = PROJECTION_MATRIX * vp;
		float sy = 0.5 - 0.5 * clip.y / clip.w;               // 0 oben … 1 unten (wie der Tilt-Shift)
		float tb = tilt_on * smoothstep(tilt_inner, tilt_inner + tilt_soft, abs(sy - 0.45));
		float db = smoothstep(4.0, 14.0, abs(dz)) * 0.6;
		float blur = max(tb, db);
		float size = flake * (0.6 + 0.8 * b) * persp;
		size = mix(size, size * 0.6, landed);
		float grow = 1.0 + 2.6 * blur;                        // unscharf: große, weiche Scheibe …
		float sz = max(size * grow, px_world * 2.2);
		col *= pow(size / max(sz, 0.0001), 1.2) * mix(1.0, grow * 0.9, blur);   // … und blasser (gleiche Lichtmenge)
		v_col = col;
		v_blur = blur;
		// Viereck zur Kamera drehen; beim Trudeln wird es schmal
		vec3 right = INV_VIEW_MATRIX[0].xyz;
		vec3 up = INV_VIEW_MATRIX[1].xyz;
		float squash = mix(mix(0.3, 1.0, face), 1.0, max(blur, landed));
		float ca = cos(spin * 0.5 + id);
		float sa = sin(spin * 0.5 + id);
		vec2 cr = VERTEX.xy;
		cr = vec2(cr.x * squash, cr.y);
		cr = vec2(cr.x * ca - cr.y * sa, cr.x * sa + cr.y * ca);
		vec3 world = wp + (right * cr.x + up * cr.y) * sz;
		if (dot(col, vec3(1.0)) < 0.002) {
			POSITION = vec4(2.0, 2.0, 2.0, 1.0);   // unsichtbar: gar nicht erst zeichnen
		} else {
			POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));
		}
	}
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r2 = dot(d, d);
	// scharf: weicher Punkt; unscharf: fast flache Scheibe mit weichem Rand (wie ein Lichtpunkt außer Fokus)
	float sharp = exp(-r2 * 3.0);
	float disc = 1.0 - smoothstep(0.55, 1.0, sqrt(r2));
	float m = mix(sharp, disc * 0.55, v_blur);
	if (m < 0.004) {
		discard;
	}
	ALBEDO = v_col;
	ALPHA = m;
}
