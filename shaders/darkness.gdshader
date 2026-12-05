// Dunkelheits-Maske (Wunsch Max, dreizehnter Chat): Außerhalb der Lichtkreise wird es fast schwarz.
// Ein bildschirmfüllendes Rechteck liest für jeden Bildpunkt die Tiefe, rechnet daraus die Stelle in der Welt aus und
// misst den Abstand (am Boden, x/z) zur nächsten Lichtquelle (Laterne, Fackel, Feuer …). Der Rand des Lichts ist
// rauchig und wabert (Rauschen), Fackeln flackern, und am inneren Rand glimmt ein warmer Saum.
// Wird als erstes durchsichtiges Objekt gezeichnet (render_priority ganz unten): Schrift, Flammen und die Augen
// der Gegner (durchsichtiges Material) liegen danach darüber und werden nicht verdunkelt.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 lights[48];          // x, z, Radius, Flackern (0 = ruhig, 1 = Fackel)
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
uniform vec3 dark_color = vec3(0.004, 0.005, 0.012);
uniform vec3 rim_color = vec3(0.3, 0.13, 0.04);
uniform vec3 smoke_color = vec3(0.07, 0.07, 0.09);
// Schatten „Weg 2“ (16. Chat): Schattenwerfer (Bäume, Felsen, Gebäude) als Kreise x, z, Halbmesser – je Licht ein Abschnitt
// (Anfang, Anzahl) in occ. Hinter einem Werfer ist es so dunkel wie ohne dieses Licht (gleiche Rechnung wie Lights.in_shadow).
const int MAX_OCC_PER_LIGHT = 16;
uniform vec4 occ[96];
uniform vec2 light_occ[48];       // je Licht: Anfang, Anzahl in occ (0 = keine Schatten)
uniform vec2 lamp_occ = vec2(0.0);// dasselbe für die Laterne des Helden
uniform vec2 lamp_pos = vec2(0.0);// Stelle der Laterne (x, z)
uniform float shadow_soft = 0.5;  // wie weich der Schattenrand ist (wird nach hinten weicher)

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return v;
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

	// wabernder Rauch: verschiebt den Rand und macht die Dunkelheit fleckig
	float t = TIME;
	float n1 = fbm(p * 0.22 + vec2(t * 0.035, -t * 0.022));
	float n2 = fbm(p * 0.45 - vec2(t * 0.018, t * 0.04));
	float smoke = n1 * 0.65 + n2 * 0.35;

	// Blickfeld des Helden (vierzehnter Chat): von der Mitte aus immer sanfter, bei ±90° (= 180° Sichtfeld) schwarz.
	// Gilt für alles Licht – auch Feuer und Fackeln sieht man nur im Blickfeld; hinten nur ganz nah um den Helden.
	vec2 to_p = p - hero.xz;
	float dist_h = length(to_p);
	vec2 to_v = to_p + normalize(view_dir) * view_offset;   // Blickfeld von etwas hinter dem Helden aus
	float facing_dot = dot(to_v / max(length(to_v), 0.001), normalize(view_dir));
	float in_view = smoothstep(view_cos, 1.0, facing_dot + (smoke - 0.5) * 0.1);
	float back = 1.0 - smoothstep(view_back * 0.3, view_back * 2.0, dist_h);

	float lit = 0.0;
	for (int i = 0; i < 48; i++) {
		if (i >= light_count) {
			break;
		}
		vec4 l = lights[i];
		float flick = 1.0 + l.w * (0.02 * sin(t * 2.3 + float(i) * 1.7) + 0.01 * sin(t * 4.1 + float(i) * 3.1));
		float r = l.z * flick;
		float d = length(p - l.xy) + (smoke - 0.5) * edge_noise * min(r * 0.3, 1.8);
		float c = 1.0 - smoothstep(r * 0.65, r * 1.06, d);
		if (c > lit && light_occ[i].y > 0.5) {
			c *= shade(p, l.xy, light_occ[i]);   // nur rechnen, wenn dieses Licht hier überhaupt zählt
		}
		lit = max(lit, c);
	}
	// Die Laterne ist eine ganz normale, runde Lichtquelle am Helden (fünfzehnter Chat, Wunsch Max: kein Scheinwerfer).
	float lamp_lit = 0.0;
	if (lamp_r > 0.0) {
		float dl = dist_h + (smoke - 0.5) * edge_noise * min(lamp_r * 0.3, 1.8);
		lamp_lit = 1.0 - smoothstep(lamp_r * 0.5, lamp_r * 1.1, dl);
		if (lamp_lit > 0.0 && lamp_occ.y > 0.5) {
			lamp_lit *= shade(p, lamp_pos, lamp_occ);
		}
		lit = max(lit, lamp_lit);
	}
	float light = lit;   // nur echte Lichtquellen (Feuer, Fackeln, Laternen, eigene Laterne)
	// Grund-Dunkelheit der Welt: am Tag gedämpft, nachts fast schwarz – überall gleich, nicht um den Helden herum.
	float strength = mix(day_dark, night_dark, night);
	// im Dorf hinter der Mauer bleibt es etwas heller (dort wird gebaut und verwaltet)
	float in_village = smoothstep(wall_z - 1.0, wall_z + 2.0, world.z) * (1.0 - village_sight);
	strength = mix(strength, min(strength, village_dark), in_village);
	if (depth >= 0.99999) {
		strength = max(strength, 0.6);   // Hintergrund
	}
	float world_a = strength * (1.0 - light);   // so hell ist es dort wirklich
	// Sichtfeld (fünfzehnter Chat, Wunsch Max): zeigt nur, wie hell es dort wirklich ist – es hellt nichts auf.
	// Außerhalb des Blickfelds (außer ganz nah und im eigenen Lichtkreis) sieht man fremdes Licht nicht: dort bleibt
	// es so dunkel wie die Welt ohne Licht. Unbeleuchtete Stellen sind überall gleich dunkel – das Blickfeld hat dort
	// keinen sichtbaren Rand und macht nichts heller.
	float vis = max(max(in_view, back), max(lamp_lit * lamp_all, in_village));
	float a = mix(strength, world_a, vis);
	a *= mix(0.8, 1.0, smoke);   // Rauchschwaden: mal etwas dichter, mal etwas lichter
	// Test „nur Blickfeld“: was nicht im Blickfeld liegt (außer ganz nah am Helden und im Dorf), ist schwarz
	float strict = max(max(in_view, back), in_village);
	a = mix(a, mix(0.985, a, strict), view_only);

	// Schwaden am Rand des Lichts: kalter, grauer Rauch, der hineinkriecht
	// (am Rand des Lichts selbst, nicht am Rand des Sichtfelds – sonst sähe das Blickfeld wie ein Lichtkegel aus)
	float edge = smoothstep(0.0, 0.25, light) * (1.0 - smoothstep(0.25, 0.9, light)) * vis * night;
	float wisp = smoothstep(0.45, 0.8, n2);
	// schwaches Glimmen ganz innen am Rand (warm), kaum sichtbar
	float rim = smoothstep(0.55, 0.75, light) * (1.0 - smoothstep(0.75, 0.98, light)) * vis * night;
	vec3 col = mix(dark_color, smoke_color, edge * wisp);
	col = mix(col, rim_color, rim * 0.6);
	ALBEDO = col;
	ALPHA = clamp(a + edge * wisp * 0.25 + rim * 0.06, 0.0, 1.0);
}
