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
uniform float day_glow = 1.0;     // 30. Chat: am Tag ist es bis day_sight um den Helden hell (nur im Blickfeld sichtbar)
uniform vec2 view_dir = vec2(0.0, 1.0);  // Blickrichtung des Helden (x, z)
uniform float view_cos = 0.0;     // cos(halber Sichtwinkel): 0 = 180°, -1 = rundum
uniform float view_back = 1.2;    // m – so weit sieht er auch nach hinten
uniform float lamp_behind = 0.5;  // Laterne hinter dem Helden: so hell (Lichtkreis bleibt sichtbar)
uniform float view_only = 1.0;    // 27. Chat: so dunkel außerhalb des Blickfelds (1 = schwarz, auch Licht; 0 = wie vorn)
uniform float lamp_all = 1.0;     // eigener Laternenkreis rundum sichtbar (1) oder nur im Blickfeld (0)
uniform float view_offset = 0.0;  // m – das Blickfeld beginnt so weit hinter dem Helden (breiter, kein harter Halbkreis)
uniform float lamp_r = 0.0;       // Lichtkreis der Laterne des Helden (leuchtet nur ins Blickfeld)
uniform float night_dark = 0.96;  // so dunkel wird es nachts außerhalb des Lichts
uniform float day_dark = 0.8;     // so dunkel wird es am Tag hinter der Sichtweite
uniform float village_dark = 0.55;// höchstens so dunkel im Dorf hinter der Mauer
uniform float brightness = 0.0;   // 33. Chat: hellt die Dunkelheit überall auf (0 = wie vorher, 1 = ganz weg)
uniform float wall_z = -12.0;
uniform float village_sight = 1.0;   // 16. Chat: 1 = im Dorf gelten Sicht und Dunkelheit wie draußen
uniform float edge_noise = 1.0;   // wie stark der Rand wabert
// Dunkelheits-Look (19. Chat, Wunsch Max: rauchig-braun-schwarz, nur Optik): lebende Schwaden, Ranken am Lichtrand,
// Lichtfarben je Lichtart. Die Asche ist seit dem 20. Chat eigenes 3D (shaders/ash.gdshader). Die Sicht-Regeln im Spiel bleiben unverändert (Lights.can_see …).
uniform vec3 dark_color = vec3(0.016, 0.010, 0.006);   // Ruß-Schwarz
uniform vec3 smoke_color = vec3(0.11, 0.078, 0.052);  // brauner Rauch in der Finsternis
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;   // R/G weiches Rauschen, B Kamm-Rauschen (Ranken)
uniform float look_smoke = 1.0;   // Baustein 1a: lebende Schwaden in der Dunkelheit (0 = aus)
uniform float look_tendrils = 1.0;// Baustein 1b: Ranken greifen ins Licht
uniform float look_colors = 1.0;  // Baustein 2: Lichtfarben (Kern gold, Mitte orange, Rand tiefrot)
uniform float madness = 0.0;      // 0 … 1: Wahnsinn des Helden – die Ranken werden gieriger
// Teil 2 (19. Chat): Bausteine 4–7, ebenfalls nur Bild
uniform float look_halo = 1.0;    // Baustein 4: Lichtschein um Flammen (Bodennebel auf Wunsch Max wieder entfernt)
uniform float look_react = 1.0;   // Baustein 5: Nacht reagiert (Belagerung dichter/pulsierend, Boss-Nacht rötlich)
uniform float look_moon = 1.0;    // Baustein 6: Mondflecken ziehen übers Land
uniform float look_day = 1.0;     // Baustein 7: aschiger Tag mit Morgennebel
uniform float siege = 0.0;        // 0 … 1: Belagerung läuft (gleitet weich)
uniform float boss_night = 0.0;   // 0 … 1: Boss oder Rottenführer in dieser Belagerung
uniform int halo_count = 0;       // Lichtschein nur für die nächsten Lichter (Leistung)
uniform float hero_lit = 0.0;     // 19. Chat: Held steht selbst im Licht (Feuer, Fackel, Tag) -> Blickfeld gilt nicht
// Schatten „Weg 2“ (16. Chat): Schattenwerfer (Bäume, Felsen, Gebäude) als Kreise x, z, Halbmesser – je Licht ein Abschnitt
// (Anfang, Anzahl) in occ. Hinter einem Werfer ist es so dunkel wie ohne dieses Licht (gleiche Rechnung wie Lights.in_shadow).
const int MAX_OCC_PER_LIGHT = 16;
uniform vec4 occ[96];
uniform vec2 light_occ[48];       // je Licht: Anfang, Anzahl in occ (0 = keine Schatten)
uniform vec2 lamp_occ = vec2(0.0);// dasselbe für die Laterne des Helden
uniform vec2 lamp_pos = vec2(0.0);// Stelle der Laterne (x, z)
uniform float shadow_soft = 0.5;
// Kaltes Licht (20. Chat, nur Bild): Kirche, Runensteine, Runen am Boden, Schreine, Segen. x, z, Radius, Stärke + Farbe
uniform vec4 cold[8];
uniform vec4 cold_col[8];
uniform int cold_count = 0;  // wie weich der Schattenrand ist (wird nach hinten weicher)

// Farben je Lichtart: Mitte (orange) – Kern und Rand werden daraus gemischt
vec3 light_mid(int k) {
	if (k == 1) { return vec3(1.0, 0.42, 0.09); }    // Fackel: orange
	if (k == 2) { return vec3(0.95, 0.32, 0.06); }   // Torfeuer: kräftig rot-gold
	if (k == 3) { return vec3(1.0, 0.68, 0.28); }    // Laterne: gelblich
	if (k == 4) { return vec3(1.0, 0.55, 0.16); }    // Leuchtfeuer
	return vec3(1.0, 0.5, 0.14);                     // Feuer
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
		if (lamp_lit > lit) {
			lit = lamp_lit;
			best = 48;
		}
	}
	// 30. Chat (Max): am Tag ist das Sichtfeld hell wie beim „Morgengrauen“ – ein weicher Kreis um den Helden,
	// hinter ihm bleibt es dunkel (Blickfeld wie bei der Laterne). Färbt nicht (best bleibt).
	if (day_glow > 0.0 && night < 0.999) {
		float dd = dist_h + (smoke - 0.5) * edge_noise * 1.8;
		lit = max(lit, (1.0 - smoothstep(day_sight * 0.6, day_sight * 1.05, dd)) * (1.0 - night) * day_glow);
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
	// 27. Chat (Max): Dunkelheit hinter dem Helden stufenlos – 0 = dort sieht man alles wie vorn, 1 = schwarz.
	// Unter 1 bleibt der eigene Laternenkreis (lamp_all) hinten immer sichtbar.
	float vis = max(max(in_view, back), max(lamp_lit * lamp_all, in_village));
	float smoke_k = mix(mix(0.8, 1.0, smoke), mix(0.86, 1.0, smoke), look_smoke);
	float a_open = world_a * smoke_k;                        // hinten wie vorn
	float a_black = mix(strength, world_a, vis) * smoke_k;   // hinten schwarz (wie bisher „Nur Blickfeld“)
	float strict = max(max(in_view, back), in_village);
	a_black = mix(a_black, mix(0.985, a_black, strict), 1.0 - hero_lit);
	float a = mix(a_open, a_black, view_only);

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

	// Kaltes Licht (20. Chat): bläulich-fahler Schein, der die Finsternis nur halb aufhellt und kalt einfärbt –
	// wie Mondlicht aus einem Stein. Rand wabert mit dem Rauch. Ändert nichts an der Sicht im Spiel.
	vec3 cold_add = vec3(0.0);
	if (cold_count > 0) {
		float cv = 0.0;
		vec3 cc = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			if (i >= cold_count) {
				break;
			}
			vec4 c = cold[i];
			float d = length(p - c.xy) + (smoke - 0.5) * min(c.z * 0.35, 1.2);
			float v = (1.0 - smoothstep(c.z * 0.1, c.z, d)) * c.w;
			v *= v * (3.0 - 2.0 * v);
			cc += cold_col[i].rgb * v;
			cv = max(cv, v);
		}
		cc /= max(cv, 0.001) * 1.0 + 0.0001;
		cc = min(cc, vec3(1.0));
		float k = cv * vis * mix(0.3, 1.0, night);
		float lift = k * 0.75 * a;                              // nur im Dunkeln spürbar
		a -= lift;
		dcol = mix(dcol, cc * 0.07, k * 0.6);
		cold_add = cc * (lift * 0.4 + k * 0.05);
	}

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
	a *= 1.0 - brightness;
	float rest = 1.0 - a;
	vec3 col = dcol * a + rest * tint_k * tint * 0.35 + add * rest + glow + cold_add;
	float alpha = clamp(a + rest * tint_k, 0.0, 1.0);
	ALBEDO = col;
	ALPHA = alpha;
}
