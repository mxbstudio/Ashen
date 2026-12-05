// Dunkelheits-Maske (Wunsch Max, dreizehnter Chat): Außerhalb der Lichtkreise wird es fast schwarz.
// Ein bildschirmfüllendes Rechteck liest für jeden Bildpunkt die Tiefe, rechnet daraus die Stelle in der Welt aus und
// misst den Abstand (am Boden, x/z) zur nächsten Lichtquelle (Laterne, Fackel, Feuer …). Der Rand des Lichts ist
// rauchig und wabert (Rauschen), Fackeln flackern, und am inneren Rand glimmt ein warmer Saum.
// Wird als erstes durchsichtiges Objekt gezeichnet (render_priority ganz unten): Schrift, Flammen und die Augen
// der Gegner (durchsichtiges Material) liegen danach darüber und werden nicht verdunkelt.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_premul_alpha, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 lights[48];          // x, z, Radius, Art (0 Feuer, 1 Fackel, 2 Torfeuer, 3 Laterne, 4 Leuchtfeuer)
uniform int light_count = 0;
uniform float night = 1.0;        // 0 = Tag, 1 = Nacht
uniform vec3 hero = vec3(0.0);
uniform float day_sight = 11.0;   // m – am Tag sieht man so weit um den Helden
uniform vec2 view_dir = vec2(0.0, 1.0);  // Blickrichtung des Helden (x, z)
uniform float view_cos = 0.0;     // cos(halber Sichtwinkel): 0 = 180°, -1 = rundum
uniform float view_back = 1.2;    // m – so weit sieht er auch nach hinten
uniform float lamp_behind = 0.5;  // Laterne hinter dem Helden: so hell (Lichtkreis bleibt sichtbar)
uniform float view_only = 0.0;    // Test (Max, 15. Chat): außerhalb des Blickfelds alles schwarz, auch Licht
uniform float lamp_all = 1.0;     // eigener Laternenkreis rundum sichtbar (1) oder nur im Blickfeld (0)
uniform float view_offset = 0.0;  // m – das Blickfeld beginnt so weit hinter dem Helden (breiter, kein harter Halbkreis)
uniform float lamp_r = 0.0;       // Lichtkreis der Laterne des Helden (leuchtet nur ins Blickfeld)
uniform float night_dark = 0.96;  // so dunkel wird es nachts außerhalb des Lichts
uniform float day_dark = 0.8;     // so dunkel wird es am Tag hinter der Sichtweite
uniform float village_dark = 0.55;// höchstens so dunkel im Dorf hinter der Mauer
uniform float wall_z = -12.0;
uniform float village_sight = 1.0;   // 16. Chat: 1 = im Dorf gelten Sicht und Dunkelheit wie draußen
uniform float edge_noise = 1.0;   // wie stark der Rand wabert
// Dunkelheits-Look (19. Chat, Wunsch Max: rauchig-braun-schwarz, nur Optik): lebende Schwaden, Ranken am Lichtrand,
// Lichtfarben je Lichtart, Asche in der Luft. Die Sicht-Regeln im Spiel bleiben unverändert (Lights.can_see …).
uniform vec3 dark_color = vec3(0.016, 0.010, 0.006);   // Ruß-Schwarz
uniform vec3 smoke_color = vec3(0.11, 0.078, 0.052);  // brauner Rauch in der Finsternis
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;   // R/G weiches Rauschen, B Kamm-Rauschen (Ranken)
uniform float look_smoke = 1.0;   // Baustein 1a: lebende Schwaden in der Dunkelheit (0 = aus)
uniform float look_tendrils = 1.0;// Baustein 1b: Ranken greifen ins Licht
uniform float look_colors = 1.0;  // Baustein 2: Lichtfarben (Kern gold, Mitte orange, Rand tiefrot)
uniform float look_ash = 1.0;     // Baustein 3: Asche und Glut in der Luft
uniform float madness = 0.0;      // 0 … 1: Wahnsinn des Helden – die Ranken werden gieriger
// Teil 2 (19. Chat): Bausteine 4–7, ebenfalls nur Bild
uniform float look_halo = 1.0;    // Baustein 4: Lichtschein um Flammen (Bodennebel auf Wunsch Max wieder entfernt)
uniform float look_react = 1.0;   // Baustein 5: Nacht reagiert (Belagerung dichter/pulsierend, Boss-Nacht rötlich)
uniform float look_moon = 1.0;    // Baustein 6: Mondflecken ziehen übers Land
uniform float look_day = 1.0;     // Baustein 7: aschiger Tag mit Morgennebel
uniform float siege = 0.0;        // 0 … 1: Belagerung läuft (gleitet weich)
uniform float boss_night = 0.0;   // 0 … 1: Boss oder Rottenführer in dieser Belagerung
uniform int halo_count = 0;       // Lichtschein nur für die nächsten Lichter (Leistung)
// Asche passt sich der Tilt-Shift-Optik an: außerhalb des scharfen Streifens werden Flocken zu weichen, großen Scheiben
uniform float hero_lit = 0.0;     // 19. Chat: Held steht selbst im Licht (Feuer, Fackel, Tag) -> Blickfeld gilt nicht
uniform float tilt_on = 1.0;
uniform float ash_fall = 0.45;    // m/s – so schnell sinkt die Asche
uniform float tilt_inner = 0.1;
uniform float tilt_soft = 0.3;
// Schatten „Weg 2“ (16. Chat): Schattenwerfer (Bäume, Felsen, Gebäude) als Kreise x, z, Halbmesser – je Licht ein Abschnitt
// (Anfang, Anzahl) in occ. Hinter einem Werfer ist es so dunkel wie ohne dieses Licht (gleiche Rechnung wie Lights.in_shadow).
const int MAX_OCC_PER_LIGHT = 16;
uniform vec4 occ[96];
uniform vec2 light_occ[48];       // je Licht: Anfang, Anzahl in occ (0 = keine Schatten)
uniform vec2 lamp_occ = vec2(0.0);// dasselbe für die Laterne des Helden
uniform vec2 lamp_pos = vec2(0.0);// Stelle der Laterne (x, z)
uniform float shadow_soft = 0.5;  // wie weich der Schattenrand ist (wird nach hinten weicher)

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// Farben je Lichtart: Mitte (orange) – Kern und Rand werden daraus gemischt
vec3 light_mid(int k) {
	if (k == 1) { return vec3(1.0, 0.42, 0.09); }    // Fackel: orange
	if (k == 2) { return vec3(0.95, 0.32, 0.06); }   // Torfeuer: kräftig rot-gold
	if (k == 3) { return vec3(1.0, 0.68, 0.28); }    // Laterne: gelblich
	if (k == 4) { return vec3(1.0, 0.55, 0.16); }    // Leuchtfeuer
	return vec3(1.0, 0.5, 0.14);                     // Feuer
}

// Asche: eine Lage treibender Flocken. g = Zellkoordinaten, fw = Zellbreite eines Bildpunkts, blur = Unschärfe 0 … 1
// (Tilt-Shift). Flocken sind weiche Scheiben, nie kleiner als gut ein Bildpunkt (kein Flimmern); unscharf werden sie
// größer und blasser – wie Lichtpunkte außerhalb der Schärfe. Gibt (Flocke, Glut-Anteil) zurück.
vec2 ash_layer(vec2 g, float fw, float t, float seed, float blur) {
	vec2 cell = floor(g);
	vec2 h = hash2(cell + seed);
	if (h.x > 0.11) {
		return vec2(0.0);   // nur in manchen Zellen eine Flocke
	}
	vec2 c = 0.3 + 0.4 * h.yx + 0.14 * vec2(sin(t * (0.35 + 0.3 * h.y) + h.x * 40.0), cos(t * (0.4 + 0.3 * h.x) + h.y * 31.0));
	vec2 dv = fract(g) - c;
	float size = 0.035 + 0.035 * h.y;
	float s2 = max(size * (1.0 + 2.6 * blur), fw * 1.3);
	float flake = exp(-dot(dv, dv) / (s2 * s2)) * pow(size / s2, 0.8) * (0.45 + 0.55 * fract(h.y * 7.31));
	float ember = step(0.095, h.x) * (0.65 + 0.35 * sin(t * (1.2 + h.y * 1.5) + h.x * 50.0));   // wenige glühen, ruhig
	return vec2(flake, ember);
}

// Wie viel vom Licht an l kommt bei p an? 1 = frei, 0 = ganz im Schatten.
float shade(vec2 p, vec2 l, vec2 range) {
	int start = int(range.x + 0.5);
	int cnt = int(range.y + 0.5);
	vec2 dv = p - l;
	float dd = max(dot(dv, dv), 0.0001);
	float s = 1.0;
	for (int j = 0; j < MAX_OCC_PER_LIGHT; j++) {
		if (j >= cnt) {
			break;
		}
		vec4 c = occ[start + j];
		float dpc = length(p - c.xy);
		if (dpc < c.z) {
			continue;   // im Werfer selbst (Stamm, Dach): nicht im eigenen Schatten
		}
		float t = clamp(dot(c.xy - l, dv) / dd, 0.0, 1.0);
		float perp = length(l + dv * t - c.xy);
		float w = shadow_soft * (0.2 * c.z + 0.07 * dpc) + 0.02;   // Halbschatten, nach hinten breiter
		s = min(s, smoothstep(c.z - w, c.z + w, perp));
	}
	return s;
}

// Wie hell ist es in der Luft an Stelle q in Höhe h? (für die Asche: Flocken leuchten auf, wenn sie durch das Licht
// einer Fackel treiben – auch wenn der Boden darunter dunkel ist). Nur die 8 nächsten Lichter, ohne Schatten.
float air_light(vec2 q, float h) {
	float best = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= light_count) {
			break;
		}
		vec4 l = lights[i];
		float d = length(vec3(q.x - l.x, h - 1.4, q.y - l.y));
		best = max(best, 1.0 - smoothstep(l.z * 0.45, l.z * 1.0, d));
	}
	if (lamp_r > 0.0) {
		float d = length(vec3(q.x - lamp_pos.x, h - 1.2, q.y - lamp_pos.y));
		best = max(best, 1.0 - smoothstep(lamp_r * 0.45, lamp_r * 1.05, d));
	}
	return best;
}

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);   // QuadMesh 1×1 -> ganzer Bildschirm
}

void fragment() {
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth * 2.0 - 1.0);   // Compatibility: Tiefe 0..1 -> -1..1
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view.xyz /= view.w;
	vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	vec2 p = world.xz;
	float t = TIME;
	// Rauch und Asche hängen in der Luft, nicht an den Dingen: ihre Stelle ist der Punkt, an dem der Blickstrahl eine
	// Ebene über dem Boden schneidet. Sonst würden Wände und Bäume im Dunkeln als Streifen im Rauch sichtbar.
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 ray = world - cam;
	vec2 pa = cam.xz + ray.xz * clamp((1.2 - cam.y) / min(ray.y, -0.001), 0.0, 400.0);

	// Lebende Schwaden (19. Chat): ein großes, langsames Feld verbiegt ein feineres – der Rauch quillt und dreht sich,
	// statt nur zu treiben. Aus einem vorbereiteten Rauschbild (günstiger als selbst gerechnetes Rauschen).
	vec2 warp = texture(noise_tex, pa * 0.03 + vec2(t * 0.004, -t * 0.003)).rg - 0.5;
	vec2 q = pa * 0.045 + warp * 0.8;
	float n1 = texture(noise_tex, q + vec2(t * 0.008, t * 0.005)).r;
	float n2 = texture(noise_tex, q * 1.7 - vec2(t * 0.013, -t * 0.007)).g;
	float smoke = n1 * 0.62 + n2 * 0.38;

	// Blickfeld des Helden (vierzehnter Chat): von der Mitte aus immer sanfter, bei ±90° (= 180° Sichtfeld) schwarz.
	vec2 to_p = p - hero.xz;
	float dist_h = length(to_p);
	vec2 to_v = to_p + normalize(view_dir) * view_offset;
	float facing_dot = dot(to_v / max(length(to_v), 0.001), normalize(view_dir));
	float in_view = smoothstep(view_cos, 1.0, facing_dot + (smoke - 0.5) * 0.1);
	float back = 1.0 - smoothstep(view_back * 0.3, view_back * 2.0, dist_h);
	in_view = mix(in_view, 1.0, hero_lit);   // im Licht: kein schwarzer Schleier hinter dem Helden
	back = max(back, hero_lit);

	float lit = 0.0;
	int best = -1;   // das Licht, das hier am stärksten scheint (für Ranken und Farbe)
	for (int i = 0; i < 48; i++) {
		if (i >= light_count) {
			break;
		}
		vec4 l = lights[i];
		float fl = (l.w > 2.5 && l.w < 3.5) ? 0.3 : 1.0;   // Laternen flackern kaum
		float flick = 1.0 + fl * (0.025 * sin(t * 2.3 + float(i) * 1.7) + 0.012 * sin(t * 4.1 + float(i) * 3.1));
		float r = l.z * flick;
		float d = length(p - l.xy) + (smoke - 0.5) * edge_noise * min(r * 0.3, 1.8);
		float c = 1.0 - smoothstep(r * 0.65, r * 1.06, d);
		if (c > lit && light_occ[i].y > 0.5) {
			c *= shade(p, l.xy, light_occ[i]);
		}
		if (c > lit) {
			lit = c;
			best = i;
		}
	}
	float lamp_lit = 0.0;
	if (lamp_r > 0.0) {
		float dl = dist_h + (smoke - 0.5) * edge_noise * min(lamp_r * 0.3, 1.8);
		lamp_lit = 1.0 - smoothstep(lamp_r * 0.5, lamp_r * 1.1, dl);
		if (lamp_lit > 0.0 && lamp_occ.y > 0.5) {
			lamp_lit *= shade(p, lamp_pos, lamp_occ);
		}
		lamp_lit *= mix(0.25, 1.0, night);   // am Tag hebt sich der Laternenkreis kaum ab (kein Fleck um den Helden)
		if (lamp_lit > lit) {
			lit = lamp_lit;
			best = 48;
		}
	}
	vec2 src = best == 48 ? lamp_pos : (best >= 0 ? lights[max(best, 0)].xy : p);
	float src_r = best == 48 ? lamp_r : (best >= 0 ? lights[max(best, 0)].z : 1.0);
	int kind = best == 48 ? 3 : (best >= 0 ? int(lights[max(best, 0)].w + 0.5) : 0);
	float dying = 0.0;   // Baustein 5: erlöschendes Licht wird von der Dunkelheit verschluckt
	if (kind >= 10) {
		kind -= 10;
		dying = 1.0;
	}

	// Ranken (19. Chat): am äußeren Rand des stärksten Lichts kriechen dunkle Finger nach innen. Sie ziehen sich zurück,
	// wenn das Licht aufflackert, und werden mit dem Wahnsinn gieriger. Nur Bild – die Sicht-Regeln ändern sich nicht.
	float light = lit;
	float tend = 0.0;
	if ((look_tendrils > 0.0 || dying > 0.0) && best >= 0 && lit > 0.0 && lit < 0.98) {
		vec2 rel = p - src;
		float ang = atan(rel.y, rel.x) * 0.159155;          // −0,5 … 0,5 Umdrehungen
		float rad = length(rel) / max(src_r, 0.5);          // 0 Mitte … 1 Rand
		float creep = 0.045 + 0.06 * madness;
		float rn = textureLod(noise_tex, vec2(ang * 3.0, rad * 1.1 + t * creep), 0.0).b;
		float rn2 = textureLod(noise_tex, vec2(ang * 5.0 + 0.37, rad * 1.7 + t * creep * 1.4), 0.0).b;
		float flare = kind == 3 ? 0.0 : max(0.0, sin(t * 1.3 + float(best) * 2.1) * sin(t * 2.9 + float(best)));
		float reach = mix((0.7 + 0.28 * madness) * (1.0 - 0.5 * flare), 1.05, dying);   // wie weit die Finger hineinreichen
		float finger = smoothstep(0.5 - 0.1 * madness - 0.3 * dying, 0.8, max(rn, rn2 * 0.92));
		float band = 1.0 - smoothstep(0.1, reach, lit);   // nur im äußeren Teil des Lichts
		tend = finger * band * max(look_tendrils, dying) * (0.5 + 0.5 * night);
		light = lit * (1.0 - tend * 0.95);
	}

	float strength = mix(day_dark, night_dark, night);
	// Baustein 5: bei einer Belagerung wird die Finsternis dichter und atmet langsam
	float pulse = 0.5 + 0.5 * sin(t * 1.1 + smoke * 3.0);
	strength = min(1.0, strength + siege * look_react * night * (0.012 + 0.018 * pulse));
	float in_village = smoothstep(wall_z - 1.0, wall_z + 2.0, world.z) * (1.0 - village_sight);
	strength = mix(strength, min(strength, village_dark), in_village);
	if (depth >= 0.99999) {
		strength = max(strength, 0.6);   // Hintergrund
	}
	float world_a = strength * (1.0 - light);
	float vis = max(max(in_view, back), max(lamp_lit * lamp_all, in_village));
	float a = mix(strength, world_a, vis);
	a *= mix(mix(0.8, 1.0, smoke), mix(0.86, 1.0, smoke), look_smoke);
	float strict = max(max(in_view, back), in_village);
	a = mix(a, mix(0.985, a, strict), view_only * (1.0 - hero_lit));

	// Farbe der Finsternis: Ruß-Schwarz mit braunen Schwaden, die quellen (19. Chat). Bleibt so dunkel wie vorher –
	// nur die Farbe der Dunkelheit selbst bewegt sich, darunter wird nichts sichtbar.
	float swirl = smoothstep(0.38, 0.8, smoke) * look_smoke * mix(0.4, 1.0, night);   // am Tag nur ein Hauch
	float puff = smoothstep(0.55, 0.85, n2) * look_smoke * mix(0.4, 1.0, night);   // hellere Rauchballen, die durchziehen
	vec3 dark_c = dark_color;
	vec3 smoke_c = smoke_color;
	// Baustein 5: Boss-Nacht – die Finsternis färbt sich rötlich; Belagerung – der Rauch zieht schneller
	float red = boss_night * look_react * night;
	dark_c = mix(dark_c, vec3(0.03, 0.004, 0.003), red);
	smoke_c = mix(smoke_c, vec3(0.16, 0.03, 0.02), red * 0.8);
	vec3 dcol = mix(dark_c, smoke_c, swirl * 0.75 + puff * 0.35);
	// Baustein 6: Mondflecken – durch Lücken in den Wolken fällt kaltes, fahles Licht und wandert langsam übers Land.
	// Man erkennt darin Umrisse von Boden, Bäumen, Mauer – Gegner bleiben trotzdem unsichtbar (Sicht-Regeln unverändert).
	if (look_moon > 0.0 && night > 0.3) {
		float cl = texture(noise_tex, pa * 0.011 + vec2(t * 0.0045, t * 0.0021)).r;
		float moon = smoothstep(0.66, 0.78, cl) * smoothstep(0.3, 0.8, night) * look_moon * (1.0 - siege * 0.5);
		a = mix(a, min(a, 0.84), moon);
		dcol = mix(dcol, vec3(0.05, 0.055, 0.07), moon * 0.7);
	}
	// Baustein 7: aschiger Tag – statt Braun-Schwarz liegt ein gelbgrauer Ascheschleier über dem Land
	dcol = mix(dcol, vec3(0.13, 0.115, 0.09), (1.0 - night) * 0.55 * look_day);
	// Schwaden am Rand des Lichts: Rauch, der hineinkriecht
	float edge = smoothstep(0.0, 0.25, light) * (1.0 - smoothstep(0.25, 0.9, light)) * vis * night;
	float wisp = smoothstep(0.45, 0.8, n2);
	dcol = mix(dcol, smoke_color * 1.3, edge * wisp * 0.6);
	// Ranken sind tiefschwarz mit einem glimmenden Saum
	dcol = mix(dcol, dark_color * 0.5, tend);
	a = clamp(a + edge * wisp * 0.22 + tend * 0.25 * vis, 0.0, 1.0);

	vec3 add = vec3(0.0);
	vec3 glow = vec3(0.0);   // leuchtet auch über die Dunkelheit hinweg (Lichtschein)
	// Lichtfarben (19. Chat): Kern goldweiß, Mitte orange, Rand tiefrot – je nach Lichtart. Wirkt wie ein Farbfilter
	// über dem beleuchteten Boden (dunkelt etwas ab und gibt Farbe dazu).
	float tint_k = 0.0;
	vec3 tint = vec3(0.0);
	if (look_colors > 0.0 && best >= 0) {
		vec3 mid = light_mid(kind);
		vec3 edge_c = mix(vec3(0.45, 0.12, 0.04), mid * 0.5, 0.3);   // tiefrot, nicht blutig
		vec3 core_c = mix(mid, vec3(1.0, 0.93, 0.75), 0.65);
		tint = mix(edge_c, mid, smoothstep(0.12, 0.55, light));
		tint = mix(tint, core_c, smoothstep(0.6, 0.97, light));
		float amount = smoothstep(0.0, 0.2, light) * (0.3 - 0.15 * smoothstep(0.55, 1.0, light));
		tint_k = amount * vis * mix(0.25, 1.0, night) * look_colors;
		// Saum: ganz außen glimmt es tiefrot
		float rim = smoothstep(0.02, 0.18, light) * (1.0 - smoothstep(0.18, 0.4, light)) * vis * night;
		add += vec3(0.06, 0.012, 0.004) * rim * look_colors;
		// Ranken-Saum: die Finger glimmen an den Kanten
		add += vec3(0.12, 0.03, 0.01) * tend * (1.0 - tend) * 4.0 * vis * look_colors * light;
	}

	// Asche in der Luft (19. Chat): Flocken treiben im Wind, man sieht sie nur, wo Licht sie trifft; in Feuernähe glüht
	// manche auf. Am (aschigen) Tag rieseln sie schwach überall.
	// Ascheregen (19. Chat, Wunsch Max: „wie Schnee – langsam von oben nach unten“): sechs Lagen Flocken sinken gemeinsam
	// von 5 m Höhe zu Boden und fangen oben neu an (mit neuen Flocken). Jede Lage liegt wirklich in ihrer Höhe:
	// verdeckt von Wänden, Dächern und Bäumen, wenn sie dahinter liegt, und hell nur, wo das Licht in dieser Höhe
	// hinreicht – Flocken glühen auf, wenn sie durch den Fackelschein fallen. Leichter Wind und sanftes Pendeln.
	vec3 ash_glow = vec3(0.0);
	if (look_ash > 0.0) {
		float day_seen = (1.0 - night) * 0.16;
		float tb = tilt_on * smoothstep(tilt_inner, tilt_inner + tilt_soft, abs(SCREEN_UV.y - 0.45));
		const float TOP = 5.0;
		float fall = ash_fall / TOP;                           // Anteil der Fallhöhe je Sekunde
		vec3 ash_sum = vec3(0.0);
		for (int k = 0; k < 6; k++) {
			float fk = float(k);
			float ph = t * fall + fk / 6.0;
			float cyc = floor(ph);                              // jede Runde neue Flocken
			float fr = ph - cyc;                                // 0 oben … 1 unten
			float h = TOP * (1.0 - fr);
			float fade = smoothstep(0.0, 0.12, fr) * (1.0 - smoothstep(0.92, 1.0, fr));
			float kk = (h - cam.y) / min(ray.y, -0.001);        // Anteil des Blickstrahls bis zur Lage
			float hidden = smoothstep(0.985, 1.0, kk);          // Lage liegt hinter der Oberfläche -> verdeckt
			vec2 q = cam.xz + ray.xz * clamp(kk, 0.0, 400.0);
			float sc = 1.25;
			vec2 drift = vec2(0.05, 0.08) * t + 0.25 * vec2(sin(t * 0.3 + fk * 1.7), cos(t * 0.23 + fk * 2.3));
			vec2 g = (q + drift) * sc + vec2(17.0 * fk + 3.1 * cyc, 9.0 * cyc);
			vec2 fw = fwidth(g);
			vec2 fl = ash_layer(g, max(fw.x, fw.y), t * 0.6, fk + 1.0 + cyc * 13.0, tb);
			if (fl.x > 0.001 && hidden < 1.0) {
				float al = air_light(q, h) * vis;
				float s_here = max(al, day_seen) * (1.0 - hidden) * fade;
				vec3 ash_c = mix(vec3(0.55, 0.5, 0.46), vec3(0.9, 0.72, 0.52), al * night);
				ash_sum += ash_c * fl.x * s_here * 0.7;
				float hot = smoothstep(0.5, 0.9, al) * night * (1.0 - hidden) * fade;   // Glut nur nah an der Flamme
				ash_sum += vec3(1.0, 0.42, 0.08) * fl.x * fl.y * hot * 1.4;
			}
		}
		ash_glow = ash_sum * look_ash;   // liegt über der Dunkelheit (Flocken im Licht über dunklem Boden)
	}

	if (look_halo > 0.0 && halo_count > 0) {
		// Lichtschein um Flammen: weicher Glanz in Bildschirm-Nähe der Flamme (die nächsten Lichter)
		float aspect = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
		vec3 halo = vec3(0.0);
		for (int i = 0; i < 12; i++) {
			if (i >= halo_count) {
				break;
			}
			vec4 l = lights[i];
			vec4 c = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(l.x, 1.4, l.y, 1.0));
			if (c.w <= 0.1) {
				continue;
			}
			vec2 suv = c.xy / c.w * 0.5 + 0.5;
			float size = 1.6 * PROJECTION_MATRIX[1][1] / c.w * (0.4 + 0.05 * l.z);
			vec2 dv = (SCREEN_UV - suv) * vec2(aspect, 1.0);
			float h = exp(-dot(dv, dv) / max(size * size, 0.00001));
			int k = int(l.w + 0.5);
			k = k >= 10 ? k - 10 : k;
			halo += light_mid(k) * h;
		}
		glow = halo * 0.16 * mix(0.2, 1.0, night) * look_halo * vis;
	}

	// zusammensetzen (vormultipliziertes Alpha): Dunkelheit deckt a ab, der Rest wird eingefärbt, dazu Licht-Zugaben
	float rest = 1.0 - a;
	vec3 col = dcol * a + rest * tint_k * tint * 0.35 + add * rest + glow + ash_glow;
	float alpha = clamp(a + rest * tint_k, 0.0, 1.0);
	ALBEDO = col;
	ALPHA = alpha;
}
