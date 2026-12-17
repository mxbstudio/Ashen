// Dunkelheits-Maske (Wunsch Max, dreizehnter Chat): Außerhalb der Lichtkreise wird es fast schwarz.
// Ein bildschirmfüllendes Rechteck liest für jeden Bildpunkt die Tiefe, rechnet daraus die Stelle in der Welt aus und
// liest dort aus der Lichtkarte (shaders/light_map.gdshader), wie hell es ist. Dazu Rauch, Lichtfarben und Saum.
// Wird als erstes durchsichtiges Objekt gezeichnet (render_priority ganz unten): Schrift, Flammen und die Augen
// der Gegner (durchsichtiges Material) liegen danach darüber und werden nicht verdunkelt.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_premul_alpha, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 lights[48];          // x, z, Radius, Art (0 Feuer, 1 Fackel, 2 Torfeuer, 3 Laterne, 4 Leuchtfeuer)
uniform float night = 1.0;        // 0 = Tag, 1 = Nacht
uniform float night_dark = 0.96;  // so dunkel wird es nachts außerhalb des Lichts
uniform float day_dark = 0.8;     // so dunkel wird es am Tag hinter der Sichtweite
uniform float village_dark = 0.55;// höchstens so dunkel im Dorf hinter der Mauer
uniform float brightness = 0.0;   // 33. Chat: hellt die Dunkelheit überall auf (0 = wie vorher, 1 = ganz weg)
uniform float wall_z = -12.0;
uniform float village_sight = 1.0;   // 16. Chat: 1 = im Dorf gelten Sicht und Dunkelheit wie draußen
// Dunkelheits-Look (19. Chat, Wunsch Max: rauchig-braun-schwarz, nur Optik): lebende Schwaden, Ranken am Lichtrand,
// Lichtfarben je Lichtart. Die Asche ist seit dem 20. Chat eigenes 3D (shaders/ash.gdshader). Die Sicht-Regeln im Spiel bleiben unverändert (Lights.can_see …).
uniform vec3 dark_color = vec3(0.016, 0.010, 0.006);   // Ruß-Schwarz
uniform vec3 smoke_color = vec3(0.11, 0.078, 0.052);  // brauner Rauch in der Finsternis
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;   // R/G weiches Rauschen, B Kamm-Rauschen (Ranken)
uniform float look_smoke = 1.0;   // Baustein 1a: lebende Schwaden in der Dunkelheit (0 = aus)
uniform float look_colors = 1.0;  // Baustein 2: Lichtfarben (Kern gold, Mitte orange, Rand tiefrot)
// Teil 2 (19. Chat): Bausteine 4–7, ebenfalls nur Bild
uniform float look_halo = 1.0;    // Baustein 4: Lichtschein um Flammen (Bodennebel auf Wunsch Max wieder entfernt)
uniform float look_react = 1.0;   // Baustein 5: Nacht reagiert (Belagerung dichter/pulsierend, Boss-Nacht rötlich)
uniform float look_moon = 1.0;    // Baustein 6: Mondflecken ziehen übers Land
uniform float moonlight = 0.0;  // 17.12. (Max, Midjourney-Bild): Mondnacht – Finsternis kalt-blau und durchscheinend, Umrisse lesbar
uniform float look_day = 1.0;     // Baustein 7: aschiger Tag mit Morgennebel
uniform float siege = 0.0;        // 0 … 1: Belagerung läuft (gleitet weich)
uniform float boss_night = 0.0;   // 0 … 1: Boss oder Rottenführer in dieser Belagerung
uniform int halo_count = 0;       // Lichtschein nur für die nächsten Lichter (Leistung)
// Lichtkarte (15.12., FPS): Lichtkreise, Schatten und Ranken kommen fertig aus shaders/light_map.gdshader
uniform sampler2D light_map : filter_linear;
uniform vec2 map_center;
uniform vec2 map_right;
uniform vec2 map_fwd;
uniform vec2 map_size;
// Kaltes Licht (20. Chat, nur Bild): Kirche, Runensteine, Runen am Boden, Schreine, Segen. x, z, Radius, Stärke + Farbe
uniform float engrave = 1.0;      // 15.12. (Max): Kupferstich-Striche am Rand des Lichts (0 = aus)
uniform float fade = 1.0;         // 16.12. (Max): Striche laufen lang aus und werden dabei dünner (0 = kurz wie bis #423)
uniform vec4 cold[8];
uniform vec4 cold_col[8];
uniform int cold_count = 0;
// Wahnsinns-Sicht (16.12., Max): je wahnsinniger, desto klarer sieht man im Dunkeln lila Umrisse aller Dinge
uniform float madness = 0.0;      // 0 … 1 (gleitet weich)
uniform vec3 mad_color : source_color = vec3(0.62, 0.28, 1.0);  // wie weich der Schattenrand ist (wird nach hinten weicher)

// Farben je Lichtart: Mitte (orange) – Kern und Rand werden daraus gemischt
vec3 light_mid(int k) {
	if (k == 1) { return vec3(1.0, 0.42, 0.09); }    // Fackel: orange
	if (k == 2) { return vec3(0.95, 0.32, 0.06); }   // Torfeuer: kräftig rot-gold
	if (k == 3) { return vec3(1.0, 0.68, 0.28); }    // Laterne: gelblich
	if (k == 4) { return vec3(1.0, 0.55, 0.16); }    // Leuchtfeuer
	return vec3(1.0, 0.5, 0.14);                     // Feuer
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

	vec2 dm = p - map_center;
	vec4 lm = textureLod(light_map, vec2(dot(dm, map_right) / map_size.x + 0.5, 0.5 - dot(dm, map_fwd) / map_size.y), 0.0);
	float light = lm.r;
	float tend = lm.g;
	float kind_f = lm.b * 4.0;
	bool has_light = lm.a > 0.5;

	float strength = mix(day_dark, night_dark, night);
	// Baustein 5: bei einer Belagerung wird die Finsternis dichter und atmet langsam
	float pulse = 0.5 + 0.5 * sin(t * 1.1 + smoke * 3.0);
	strength = min(1.0, strength + siege * look_react * night * (0.012 + 0.018 * pulse));
	float in_village = smoothstep(wall_z - 1.0, wall_z + 2.0, world.z) * (1.0 - village_sight);
	strength = mix(strength, min(strength, village_dark), in_village);
	if (depth >= 0.99999) {
		strength = max(strength, 0.6);   // Hintergrund
	}
	float a = strength * (1.0 - light) * mix(mix(0.8, 1.0, smoke), mix(0.86, 1.0, smoke), look_smoke);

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
	// 17.12. Mondnacht: kaltes Mondlicht überall – Dächer, Wege, Klippen bleiben als blaugraue Umrisse lesbar.
	// Gegner verstecken sich trotzdem (enemy_sight blendet sie aus), es ist nur Bild.
	float mn = moonlight * smoothstep(0.3, 0.8, night) * (1.0 - red * 0.6);
	a = mix(a, min(a, 0.55), mn);
	dcol = mix(dcol, vec3(0.03, 0.045, 0.075), mn * 0.9);
	// Baustein 7: aschiger Tag – statt Braun-Schwarz liegt ein gelbgrauer Ascheschleier über dem Land
	dcol = mix(dcol, vec3(0.13, 0.115, 0.09), (1.0 - night) * 0.55 * look_day);
	// Schwaden am Rand des Lichts: Rauch, der hineinkriecht
	float edge = smoothstep(0.0, 0.25, light) * (1.0 - smoothstep(0.25, 0.9, light)) * night;
	float wisp = smoothstep(0.45, 0.8, n2);
	dcol = mix(dcol, smoke_color * 1.3, edge * wisp * 0.6);
	// Ranken sind tiefschwarz mit einem glimmenden Saum
	dcol = mix(dcol, dark_color * 0.5, tend);
	a = clamp(a + edge * wisp * 0.22 + tend * 0.25, 0.0, 1.0);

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
		float k = cv * mix(0.3, 1.0, night);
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
	if (look_colors > 0.0 && has_light) {
		vec3 mid = mix(light_mid(int(kind_f)), light_mid(int(kind_f) + 1), fract(kind_f));
		vec3 edge_c = mix(vec3(0.45, 0.12, 0.04), mid * 0.5, 0.3);   // tiefrot, nicht blutig
		vec3 core_c = mix(mid, vec3(1.0, 0.93, 0.75), 0.65);
		tint = mix(edge_c, mid, smoothstep(0.12, 0.55, light));
		tint = mix(tint, core_c, smoothstep(0.6, 0.97, light));
		float amount = smoothstep(0.0, 0.2, light) * (0.3 - 0.15 * smoothstep(0.55, 1.0, light));
		tint_k = amount * mix(0.25, 1.0, night) * look_colors;
		// Saum: ganz außen glimmt es tiefrot
		float rim = smoothstep(0.02, 0.18, light) * (1.0 - smoothstep(0.18, 0.4, light)) * night;
		add += vec3(0.06, 0.012, 0.004) * rim * look_colors;
		// Ranken-Saum: die Finger glimmen an den Kanten
		add += vec3(0.12, 0.03, 0.01) * tend * (1.0 - tend) * 4.0 * look_colors * light;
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
		glow = halo * 0.16 * mix(0.2, 1.0, night) * look_halo;
	}

	// zusammensetzen (vormultipliziertes Alpha): Dunkelheit deckt a ab, der Rest wird eingefärbt, dazu Licht-Zugaben
	// Kupferstich (15.12., Max): statt gleichmäßig grau wird der Übergang zur Finsternis zu Schraffur wie in alten
	// Chroniken – je dunkler, desto breiter die Striche, ab Halbdunkel kreuzen sie sich.
	if (engrave > 0.0) {
		// Striche im Bild (feste Strichstärke wie auf Papier), leicht verbogen vom Rauch; je dunkler, desto breiter.
		// Nur im Übergang zwischen Licht und Finsternis – ganz dunkel bleibt schwarz, ganz hell bleibt frei.
		vec2 fc = FRAGCOORD.xy / VIEWPORT_SIZE.y * 1080.0;   // gleich dicht bei jeder Auflösung
		float bend = (smoke - 0.5) * 2.2;
		float l1 = abs(fract(dot(fc, vec2(0.83, 0.56)) / 7.0 + bend) - 0.5) * 2.0;
		float l2 = abs(fract(dot(fc, vec2(-0.56, 0.83)) / 7.0 - bend) - 0.5) * 2.0;
		float swell = texture(noise_tex, p * vec2(0.8, 0.3)).b;
		float zone = smoothstep(0.06, 0.3, a) * (1.0 - smoothstep(0.8, 0.95, a));
		// 16.12. (Max): Striche nur am Rand eines Lichts und von dort lang in die Finsternis auslaufend (vorher lagen sie
		// am Tag über allem jenseits der Sichtweite). Zu beiden Enden werden sie haarfein, statt abzubrechen.
		zone = mix(zone, smoothstep(0.0, 0.45, light) * (1.0 - smoothstep(0.4, 0.85, light)) * smoothstep(0.04, 0.3, a), fade);
		float taper = mix(1.0, sqrt(zone), fade);
		float w1 = mix(0.25, 1.0, smoothstep(0.1, 0.85, a)) * mix(0.6, 1.1, swell) * taper;
		float w2 = smoothstep(0.5, 0.9, a) * 0.8 * taper;
		float ink = max(1.0 - smoothstep(w1 - 0.15, w1 + 0.15, l1), 1.0 - smoothstep(w2 - 0.15, w2 + 0.15, l2)) * zone;
		float gap = zone * (1.0 - ink);
		a = mix(a, clamp(a + ink * 0.45 - gap * a * 0.55, 0.0, 1.0), engrave);
		dcol = mix(dcol, vec3(0.012, 0.008, 0.005), ink * engrave);
	}
	// Wahnsinns-Sicht: Tiefensprünge zu den Nachbarpunkten = Umriss (Figur, Gebäude, Baum vor dem Boden).
	// Nur im Dunkeln (im Licht sieht man ja), erst ab Wahnsinn ~20, bei 100 kräftig und breiter.
	float mk = smoothstep(0.15, 0.75, madness);
	if (mk > 0.0 && depth < 0.99999 && a > 0.15 && world.y > 0.2) {   // nur, was über dem Boden steht
		vec2 px = (2.0 + 1.5 * mk) * VIEWPORT_SIZE.y / 1080.0 / VIEWPORT_SIZE;
		float zc = view.z;
		float dz = 0.0;
		for (int i = 0; i < 4; i++) {
			vec2 o = vec2(i == 0 ? 1.0 : (i == 1 ? -1.0 : 0.0), i == 2 ? 1.0 : (i == 3 ? -1.0 : 0.0)) * px;
			vec2 uv = SCREEN_UV + o;
			float d = textureLod(depth_tex, uv, 0.0).r;
			vec4 v = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, d * 2.0 - 1.0, 1.0);
			dz = max(dz, zc - v.z / v.w);   // nur die äußere Seite (Nachbar weiter weg) -> Linie liegt auf dem Ding
		}
		float vis = mk * smoothstep(0.15, 0.6, a);
		float line = smoothstep(0.12, 0.4, dz) * vis;
		line *= 0.85 + 0.15 * sin(t * 2.3 + smoke * 6.0);   // leises Pulsieren
		float fill = 0.06 * vis * smoothstep(0.2, 0.6, world.y);   // ein Hauch Lila im Innern: Formen lesbar
		dcol = mix(dcol, mad_color * 1.3, max(line, fill));
		a = max(a, line);
	}
	a *= 1.0 - brightness;
	float rest = 1.0 - a;
	vec3 col = dcol * a + rest * tint_k * tint * 0.35 + add * rest + glow + cold_add;
	float alpha = clamp(a + rest * tint_k, 0.0, 1.0);
	ALBEDO = col;
	ALPHA = alpha;
}
