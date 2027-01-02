// Finsternis der Gruft (über Tage malt aschewelt.gdshader): außerhalb der Lichtkreise fast schwarz, mit quellendem Rauch.
// Ein bildschirmfüllendes Rechteck liest für jeden Bildpunkt die Tiefe, rechnet daraus die Stelle in der Welt aus und
// liest dort aus der Lichtkarte (shaders/light_map.gdshader), wie hell es ist. Schrift, Flammen und Augen liegen danach darüber.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_premul_alpha, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 lights[48];          // x, z, Radius, Art (0 Feuer, 1 Fackel, 2 Torfeuer, 3 Laterne, 4 Leuchtfeuer)
uniform float brightness = 0.0;   // hellt die Dunkelheit überall auf (1 = ganz weg)
uniform vec3 dark_color;           // Finsternis und kalter Dunst darin, je Dungeon anders (Dungeons „air“)
uniform vec3 smoke_color;
uniform float flood = 0.0;         // 1 = schwarzes Wasser: Der Nebel gibt die Fläche frei
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;   // R/G weiches Rauschen, B Kamm-Rauschen (Ranken)
uniform int halo_count = 0;       // Lichtschein nur für die nächsten Lichter (Leistung)
#include "res://shaders/nebel.gdshaderinc"
// Lichtkarte (15.12., FPS): Lichtkreise, Schatten und Ranken kommen fertig aus shaders/light_map.gdshader
uniform sampler2D light_map : filter_linear;
uniform vec2 map_center;
uniform vec2 map_right;
uniform vec2 map_fwd;
uniform vec2 map_size;
// Kaltes Licht (20. Chat, nur Bild): Kirche, Runensteine, Runen am Boden, Schreine, Segen. x, z, Radius, Stärke + Farbe
uniform vec4 cold[8];
uniform vec4 cold_col[8];
uniform int cold_count = 0;
// Wahnsinns-Sicht (16.12., Max): je wahnsinniger, desto klarer sieht man im Dunkeln lila Umrisse aller Dinge
uniform float madness = 0.0;      // 0 … 1 (gleitet weich)
uniform vec3 mad_color : source_color = vec3(0.62, 0.28, 1.0);

// Farben je Lichtart: Mitte (orange) – Kern und Rand werden daraus gemischt
vec3 light_mid(int k) {
	if (k == 1) { return vec3(1.0, 0.42, 0.09); }    // Fackel: orange
	if (k == 2) { return vec3(0.95, 0.32, 0.06); }   // Torfeuer: kräftig rot-gold
	if (k == 3) { return vec3(0.96, 0.78, 0.56); }    // Laterne: fahl wie Knochen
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

	float a = (1.0 - light) * mix(0.86, 1.0, smoke);

	// Farbe der Finsternis: Ruß-Schwarz mit braunen Schwaden, die quellen (19. Chat). Bleibt so dunkel wie vorher –
	// nur die Farbe der Dunkelheit selbst bewegt sich, darunter wird nichts sichtbar.
	float swirl = smoothstep(0.38, 0.8, smoke);
	float puff = smoothstep(0.55, 0.85, n2);   // hellere Rauchballen, die durchziehen
	vec3 dcol = mix(dark_color, smoke_color, swirl * 0.75 + puff * 0.35);
	// Schwaden am Rand des Lichts: Rauch, der hineinkriecht
	float edge = smoothstep(0.0, 0.25, light) * (1.0 - smoothstep(0.25, 0.9, light));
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
		float k = cv;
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
	if (has_light) {
		vec3 mid = mix(light_mid(int(kind_f)), light_mid(int(kind_f) + 1), fract(kind_f));
		bool lamp = abs(kind_f - 3.0) < 0.6;
		vec3 edge_c = lamp ? smoke_color * 4.0 : mix(vec3(0.45, 0.12, 0.04), mid * 0.5, 0.3);   // Laterne verliert sich im Dunst, Feuer tiefrot
		vec3 core_c = mix(mid, vec3(1.0, 0.93, 0.75), 0.65);
		tint = mix(edge_c, mid, smoothstep(0.12, 0.55, light));
		tint = mix(tint, core_c, smoothstep(0.6, 0.97, light));
		float amount = smoothstep(0.0, 0.2, light) * (0.3 - 0.15 * smoothstep(0.55, 1.0, light));
		tint_k = amount;
		// Saum: ganz außen glimmt es tiefrot
		float rim = smoothstep(0.02, 0.18, light) * (1.0 - smoothstep(0.18, 0.4, light));
		add += (lamp ? smoke_color * 0.14 : vec3(0.02, 0.004, 0.001)) * rim;
		// Ranken-Saum: die Finger glimmen an den Kanten
		add += vec3(0.12, 0.03, 0.01) * tend * (1.0 - tend) * 4.0 * light;
	}

	if (halo_count > 0) {
		// Lichtschein um Flammen: weicher Glanz in Bildschirm-Nähe der Flamme (die nächsten Lichter)
		float aspect = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
		vec3 halo = vec3(0.0);
		for (int i = 0; i < 12; i++) {
			if (i >= halo_count) {
				break;
			}
			vec4 l = lights[i];
			vec4 at = VIEW_MATRIX * vec4(l.x, 1.4, l.y, 1.0);
			vec4 c = PROJECTION_MATRIX * at;
			if (c.w <= 0.1) {
				continue;
			}
			vec2 suv = c.xy / c.w * 0.5 + 0.5;
			float size = 1.6 * PROJECTION_MATRIX[1][1] / c.w * (0.4 + 0.05 * l.z);
			vec2 dv = (SCREEN_UV - suv) * vec2(aspect, 1.0);
			float h = exp(-dot(dv, dv) / max(size * size, 0.00001));
			int k = int(l.w + 0.5);
			k = k >= 10 ? k - 10 : k;
			halo += light_mid(k) * h * smoothstep(2.2, 0.9, view.z - at.z);   // nicht vor einer Wand, die die Flamme verdeckt
		}
		glow = halo * 0.16;
	}

	// zusammensetzen (vormultipliziertes Alpha): Dunkelheit deckt a ab, der Rest wird eingefärbt, dazu Licht-Zugaben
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
	// Nebel kriecht über die Platten, der Schein der Kerzen färbt ihn
	float gap = 0.0;
	for (int i = 0; i < figure_count; i++) {
		gap = max(gap, fog_gap(i, length(p - figures[i].xy)));
	}
	vec2 fog = fog_at(world, normalize(ray));
	float k = mix(0.80, 0.34, flood) * (1.0 - exp(-1.8 * fog.x)) * (1.0 - 0.8 * gap) * smoothstep(1.6, 0.2, world.y);
	vec3 mist = (smoke_color * 0.58 + mix(vec3(0.16, 0.16, 0.17), tint, 0.40) * light * 0.55) * mix(0.55, 1.2, fog.y);
	ALBEDO = mix(col, mist, k);
	ALPHA = mix(alpha, 1.0, k);
}
