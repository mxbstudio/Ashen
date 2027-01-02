// Aschewelt (24.12., Max): warmes Feuerlicht läuft weich in kaltes Mondlicht aus, der Boden ist dicke, weiche Asche. Ein bildfüllendes
// Rechteck (darkness.gd) liest das fertige Bild und die Tiefe, rechnet daraus die Stelle in der Welt aus und beleuchtet
// sie neu: Asche als Höhenfeld mit Verwehungen und Spuren (ash_map.gd), Feuer von der Seite, kaltes Mond-/Taglicht.
// Kalter Dunst (1.1., Max): graugrüne Mitteltöne statt Schwarz, totes Gras, heller Nebel, in dem die Ferne verschwindet.
// Orange gehört der Glut (31.12.): Feuer leuchtet orange, Laternen und Fenster fahl wie Talg, am Tag nur weiß; Stoffe sind fast
// farblos. Die Laterne des Helden wird erst orange, wenn Glut in sie strömt (flare).
// Nasser Boden (2.1., Max): Pflaster ums Dorffeuer, auf dem Dorfweg und vor dem Tor, Pfützen dazwischen. Mit „#define MIRROR“
// (Config.reflections) läuft für jeden nassen Bildpunkt ein Strahl durch das Tiefenbild; ohne spiegeln sich nur Feuer und Umrisse.
// Alles, was vor dem Rechteck durchsichtig gezeichnet wird, fehlt im Bild: Wege, Bach und Acker sind deshalb „scissor“,
// Blut und Nadeln werden danach multipliziert. SPAR („#define SPAR“, Battery Saver) lässt Feinheiten weg.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
#ifdef SPAR
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
const int FIRES = 7;
uniform sampler2D ash_tex : repeat_enable, filter_linear_mipmap;               // R Verwehung, G Windrippen, B Korn, A Risse
#else
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
const int FIRES = 16;
uniform sampler2D ash_tex : repeat_enable, filter_linear_mipmap_anisotropic;
#endif
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D light_map : filter_linear;    // light_map.gdshader
uniform vec2 map_center;
uniform vec2 map_right;
uniform vec2 map_fwd;
uniform vec2 map_size;
uniform sampler2D ground_map : filter_linear;   // ash_map.gd: R Spur/freie Erde, G Verwehung an Wänden, B Hausschatten
uniform vec2 ground_center;
uniform vec2 ground_size;
uniform vec4 lights[48];          // x, z, Radius, Art (3 Laterne/Fenster, 3.4 Laterne an der Straße, 5 Held, 6 Glut im Haus, +10 = erlöschend); [0] = Laterne des Helden
uniform float flare = 0.0;        // Laterne des Helden lodert von Glut auf (lantern.gd)
uniform int light_count = 0;
uniform vec4 cold[8];             // kaltes Licht: x, z, Radius, Stärke
uniform vec4 cold_col[8];
uniform int cold_count = 0;
uniform float night = 1.0;
uniform float moon = 1.0;         // Helligkeit außerhalb des Lichts (Regler Brightness, Darkness at night)
uniform float haze = 1.0;         // Regler „Cold mist“
uniform float flood = 0.0;        // 1 = alles steht unter Wasser (Monsterwelt der Drowned Nave)
uniform float madness = 0.0;
uniform float siege = 0.0;
uniform float boss_night = 0.0;
uniform float dawn = 0.0;         // Moment „erster Sonnenstrahl“: 0 = aus, bis 1 zieht die Lichtkante über das Bild

const vec3 SKY = vec3(-0.697, 0.486, 0.528);    // zum Mond / zur Sonne

// Die Welt verschwindet (zones/unmaking.gd): Meter hinter dem Rand der Welt, R = jetzt, G = nach dem nächsten Fall
uniform sampler2D unmake_map : filter_linear, repeat_disable;   // sonst läge der Nordrand der Karte über dem Dorf
uniform vec4 unmake_area;         // Ecke (x, z) und Größe
uniform float unmake_t = 0.0;     // so weit ist der Rand heute Nacht schon
uniform float unmake_near = 0.0;  // 1 = heute Nacht fällt ein Ort: dort reißt der Boden schon

#include "res://shaders/nebel.gdshaderinc"   // voller Pfad: die SPAR-Fassung entsteht erst im Spiel und hat keinen eigenen Ort

uniform sampler2D road_map : filter_linear, repeat_disable;     // die Laternenstraße (zones/lantern_road.gd): Abstand zur Mitte, 1 = 16 m
uniform vec4 road_area;
uniform sampler2D pave_tex : repeat_enable, filter_linear_mipmap;   // Material Maker: RG Neigung, B Höhe, A Helligkeit

// Flamme eines Feuers im Spiegel: h Meter über dem Boden, x Meter daneben; weich = verwaschen auf rauem Stein
float flame_at(float x, float h, float tall, float soft) {
	float y = h / tall;
	x += (texture(noise_tex, vec2(x * 0.10, h * 0.16 - TIME * 0.35)).r - 0.5) * 0.9 * clamp(y, 0.0, 1.0);
	float wide = tall * 0.24 * mix(1.0, 0.12, clamp(y, 0.0, 1.0));
	return smoothstep(wide + soft, wide * 0.25 - soft * 0.5, abs(x)) * smoothstep(1.05 + soft * 0.5, 0.45, y) * smoothstep(-0.05 - soft, 0.12, y);
}

varying flat vec3 v_dir;

vec2 hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));   // ohne sin(), das flackert am Handy
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

float lost_at(vec2 p) {
	vec2 e = textureLod(unmake_map, (p - unmake_area.xy) / unmake_area.zw + 0.5 / vec2(textureSize(unmake_map, 0)), 0.0).rg;
	return max(mix(e.r, e.g, unmake_t), mix(-120.0, min(e.g * 0.25 - 14.0, -8.0), unmake_near));
}

// Scholle bei p: x > 0 = sie fehlt, y = Abstand zur Fuge
vec2 plate(vec2 p) {
	p += (textureLod(noise_tex, p * 0.09, 0.0).rg - 0.5) * 2.2;
	vec2 g = p / 2.6;
	vec2 c = floor(g);
	vec2 f = g - c;
	float d1 = 9.0;
	float d2 = 9.0;
	vec2 id = c;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 r = o + hash2(c + o) * 0.9 - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = c + o;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec2(lost_at((id + 0.5) * 2.6) + (hash2(id + 7.3).x - 0.5) * 7.0, sqrt(d2) - sqrt(d1));
}

vec3 world_at(vec2 uv, mat4 ip, mat4 iv) {
	vec4 v = ip * vec4(vec3(uv, textureLod(depth_tex, uv, 0.0).r) * 2.0 - 1.0, 1.0);
	return (iv * vec4(v.xyz / v.w, 1.0)).xyz;
}

vec3 linear_screen(vec2 uv) {
	return pow(texture(screen_tex, uv).rgb, vec3(2.2));
}

float light_at(vec2 p) {
	vec2 d = p - map_center;
	return textureLod(light_map, vec2(dot(d, map_right) / map_size.x + 0.5, 0.5 - dot(d, map_fwd) / map_size.y), 0.0).r;
}

vec3 ground_at(vec2 p) {
	vec2 d = p - ground_center;
	return textureLod(ground_map, vec2(dot(d, map_right) / ground_size.x + 0.5, 0.5 - dot(d, map_fwd) / ground_size.y), 0.0).rgb;
}

float height(vec2 p) {
	vec3 g = ground_at(p);
	float h = texture(ash_tex, p / 21.0).r * 0.34 + texture(ash_tex, p / 9.0).g * 0.011 + g.g * 0.55 - g.r * 0.16;
#ifndef SPAR
	h += texture(ash_tex, p / 4.0).b * 0.006;
#endif
	return h;
}

float grain_at(vec2 p) {
	return texture(ash_tex, p / 3.1).b;
}

// Totes Gras als gemalte Striche (b = Meter nach rechts, Meter in die Tiefe): 0 dunkler Fuß … 1 helle Spitze, ohne Wiederholung
float blades(vec2 b, float wide, float tall) {
	float best = 0.0;
	for (int k = -1; k <= 1; k++) {
		float c = floor(b.x / wide) + float(k);
		float lean = (hash2(vec2(c, 3.0)).x - 0.5) * 0.5;
		float y = (b.y + hash2(vec2(c, 1.0)).y * 7.0) / tall;
		vec2 h = hash2(vec2(c, floor(y)));
		float t = fract(y);
		float x = abs(b.x / wide - c - 0.5 - (h.x - 0.5) * 0.9 - lean * t * t) / (1.0 - t * 0.85);
		best = max(best, smoothstep(0.62, 0.25, x) * step(h.y, 0.85) * (0.25 + 0.75 * t) * (0.6 + 0.4 * h.x));
	}
	return best;
}

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
	v_dir = -INV_VIEW_MATRIX[2].xyz;
}

void fragment() {
	mat4 ip = INV_PROJECTION_MATRIX;
	mat4 iv = INV_VIEW_MATRIX;
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 w = world_at(SCREEN_UV, ip, iv);
	vec2 p = w.xz;
	vec3 src = linear_screen(SCREEN_UV);
	float ls = dot(src, vec3(0.3, 0.59, 0.11));
	float ground = (1.0 - smoothstep(0.04, 0.16, w.y)) * smoothstep(-0.28, -0.08, w.y);   // Bach und Böschung sind keine Asche
	float wet = smoothstep(-0.10, -0.25, w.y);   // Bach: dunkel, spiegelt nur
	float pond = flood * (1.0 - smoothstep(0.05, 0.10, w.y));
	wet = max(wet, pond);
	ground *= 1.0 - pond;
	vec3 gm = ground_at(p);

	// ---- Morgen: die Lichtkante kommt von der Sonne her, Höheres wird zuerst getroffen; dahinter klingt der Strahl ab
	float nt = night;
	float beam = 0.0;
	if (dawn > 0.0) {
		vec2 sun = normalize(SKY.xz);
		float q = dot(p - map_center, vec2(-sun.y, sun.x));
		float gap = dot(p - map_center, sun) + w.y * 1.6 + (texture(noise_tex, vec2(q * 0.02, 0.3)).r - 0.5) * 9.0 - mix(26.0, -34.0, dawn);
		float hit = smoothstep(-2.0, 5.0, gap);
		nt = 1.0 - hit;
		beam = hit * exp(-max(gap, 0.0) / 15.0) * (0.35 + 0.65 * smoothstep(0.35, 0.65, texture(noise_tex, vec2(q * 0.045, dawn * 0.05)).g)) * smoothstep(1.0, 0.8, dawn);
	}

	// ---- Fläche: Richtung aus der Tiefe, am Boden aus dem Höhenfeld der Asche
	vec3 N;
	float leaves = 0.0;
	if (ground < 0.99) {
		vec3 r = world_at(SCREEN_UV + vec2(5.0 * px.x, 0.0), ip, iv) - w;
		vec3 l = w - world_at(SCREEN_UV - vec2(5.0 * px.x, 0.0), ip, iv);
		vec3 u = world_at(SCREEN_UV + vec2(0.0, 5.0 * px.y), ip, iv) - w;
		vec3 d = w - world_at(SCREEN_UV - vec2(0.0, 5.0 * px.y), ip, iv);
		N = normalize(cross(dot(r, r) < dot(l, l) ? r : l, dot(u, u) < dot(d, d) ? u : d));
		N *= dot(N, v_dir) > 0.0 ? -1.0 : 1.0;
#ifdef SPAR
		leaves = smoothstep(0.04, 0.16, min(length(r - l), length(u - d)));   // Nadeln: zerklüftet in beiden Richtungen
#else
		for (int i = 0; i < 8; i++) {   // Nadeln: viele Tiefensprünge ringsum
			float a = float(i) * 2.4;
			vec2 o = vec2(cos(a), sin(a)) * (2.0 + float(i)) * px;
			leaves += step(0.16, length(world_at(SCREEN_UV + o, ip, iv) - world_at(SCREEN_UV + o + 1.5 * px, ip, iv))) * 0.125;
		}
		leaves = smoothstep(0.02, 0.14, leaves);
#endif
		N = normalize(mix(N, vec3(0.3, 0.7, 0.55), leaves * 0.75));   // ruhige Fläche, die Form kommt aus dem gebackenen Licht
	}
	vec3 ground_n = vec3(0.0, 1.0, 0.0);
	if (ground > 0.01) {
		float h = height(p);
		ground_n = normalize(vec3(h - height(p + vec2(0.05, 0.0)), 0.0575, h - height(p + vec2(0.0, 0.05))));
	}

	// ---- Pflaster auf dem Platz ums Feuer, am Tor, auf dem Dorfweg (Lanes.STREETS) und der Laternenstraße; am Rand bricht es Platte für Platte ab
	float pave = 0.0;
	float pool = 0.0;
	float damp = 0.0;
	vec4 slab = vec4(0.5);
	vec3 mir = vec3(0.0, 1.0, 0.0);   // spiegelnde Fläche: Stein rau, Wasser glatt
	float lane = abs(p.x);
	float road = texture(road_map, (p - road_area.xy) / road_area.zw).r * 16.0;
	float village = max(smoothstep(19.0, 12.0, length(p)), smoothstep(7.0, 3.0, lane) * smoothstep(-32.0, -24.0, p.y) * smoothstep(42.0, 36.0, p.y));
	village = max(village, smoothstep(7.0, 3.5, road));
	if (ground > 0.01 && village > 0.0) {
		slab = texture(pave_tex, p / 3.9);
		vec2 nz = texture(noise_tex, p * 0.047 + 0.3).rg;
		float low = texture(noise_tex, p * 0.043 + 0.7).b * 0.55 + texture(noise_tex, p * 0.095 + 0.1).g * 0.45;
		float yard = max(smoothstep(12.5, 8.0, length(p - vec2(0.0, 1.0))), smoothstep(7.0, 3.5, abs(p.x)) * smoothstep(6.0, 0.0, p.y) * smoothstep(-30.0, -20.0, p.y));
		yard = max(yard, smoothstep(2.6, 1.3, lane) * smoothstep(-2.0, 2.0, p.y) * smoothstep(39.0, 35.0, p.y));
		yard = max(yard, smoothstep(4.4, 1.8, road));
		pave = smoothstep(0.40, 0.56, yard + (nz.r - 0.5) * 0.9 + (slab.b - 0.5) * 0.35);
		float high = mix(0.40 + grain_at(p) * 0.25, slab.b, pave);
		pool = village * smoothstep(0.02, 0.16, smoothstep(0.43, 0.66, low) * mix(0.62, 0.86, pave) - high * 0.72);
		damp = max(pool, pave * 0.85);
		vec3 stone = normalize(vec3((slab.r - 0.5) * 2.0, 0.9, (slab.g - 0.5) * 2.0));
		ground_n = normalize(mix(ground_n, stone, pave * 0.85));
		vec2 rip = (texture(noise_tex, p * 0.35 + TIME * vec2(0.010, 0.006)).rg - 0.5) * 0.035;
		mir = normalize(mix(mix(ground_n, stone, 0.35), vec3(rip.x, 1.0, rip.y), pool * 0.97));
		ground_n = normalize(mix(ground_n, vec3(0.0, 1.0, 0.0), pool * 0.9));
	}
	vec3 gloss = vec3(0.0);           // Glanz der Lichter
	vec3 ray = reflect(v_dir, mir);
	ray = normalize(vec3(ray.x, max(ray.y, 0.08), ray.z));

	// ---- Wo liegt Asche?
	float drift = texture(ash_tex, p / 21.0).r;
	float grain = texture(ash_tex, p / 2.3).b;
	float bare = gm.r * mix(0.55, 1.2, smoothstep(0.3, 0.7, texture(noise_tex, p * 0.13).g));   // Wege: Asche unregelmäßig weggetreten
	float cover = 0.0;   // Asche auf Dächern, Fels und Böschung
	float cap = 0.0;    // Ascheschicht auf den Dächern (Kennfarbe Blau, aschenhaus.gdshader)
	float fig = 0.0;    // Figur: keine Asche, dunkler als der Boden, damit sie sich abhebt
	float foot = 0.0;   // an Wänden hochgewehte Asche
	float who = 0.0;    // Art der nächsten Figur
	float gap = 0.0;    // so weit öffnet sich der Nebel
	float next = 9.0;
	for (int i = 0; i < figure_count; i++) {
		float d = length(p - figures[i].xy);
		gap = max(gap, fog_gap(i, d));
		float wide = 0.95 + max(figures[i].z - 2.4, 0.0) * 0.6;   // Endbosse sind breiter
		if (d < wide && w.y < figures[i].z && ground < 0.99) {
			fig = max(fig, smoothstep(wide, wide - 0.2, d));
			if (d < next) {
				next = d;
				who = figures[i].w;
			}
		}
	}
	fig *= 1.0 - pond;
	if (ground < 0.99) {
		float rough = texture(ash_tex, (p + w.y) / 2.6).b - 0.5;
		float at_house = step(0.05, gm.g);
		cap = smoothstep(0.10, 0.30, src.b - max(src.r, src.g));
		foot = smoothstep(gm.g * 0.9 + 0.12, gm.g * 0.9 - 0.12, w.y + rough * 0.16) * at_house * (1.0 - ground) * (1.0 - fig);
		float up = smoothstep(mix(0.72, 0.12, at_house), mix(0.98, 0.60, at_house), N.y + rough * 0.35) * (1.0 - leaves) * max(at_house, 1.0 - smoothstep(0.9, 1.4, w.y));
		// (draußen nur, wo es flach ist: Wurzeln in Bodenfarbe sahen durchsichtig aus)
		up *= mix(0.30, 0.95, smoothstep(0.42, 0.60, texture(noise_tex, (p + w.y * 0.6) * 0.14).b));   // auf Dächern in Flecken
		up = max(max(up, foot) * (1.0 - fig), cap);
		up = mix(up, 1.0 - wet, step(w.y, 0.0));   // Böschung
		leaves *= 1.0 - fig;
		cover = up * 0.96 * (1.0 - ground);
		vec3 n = normalize(N + (texture(ash_tex, (p + w.y) / 2.2).rgb - 0.5) * 0.12 * cover);
		n = normalize(mix(n, normalize(N * vec3(1.0, 0.4, 1.0) + vec3(0.0, 0.95, 0.0)), max(foot, cap * 0.35)));
		N = normalize(mix(n, ground_n, ground));
	} else {
		N = ground_n;
	}

	// ---- Licht
	float L = light_at(p);
	vec3 fire = vec3(0.0);
	for (int i = 0; i < FIRES; i++) {
		if (i >= light_count) {
			break;
		}
		vec4 q = lights[i];
		vec2 dv = q.xy - p;
		float dd = length(dv);
		float R = q.z * 1.35;
		if (dd > R) {
			continue;
		}
		float kind = q.w > 9.5 ? q.w - 10.0 : q.w;
		float att = 1.0 - dd / R;
		att = att * att / (1.0 + dd * dd * 0.035);
		float nl = max(dot(N, normalize(vec3(dv.x, 1.15 + 0.12 * dd - min(w.y, 1.0) * 0.6, dv.y))) * 0.68 + 0.32, 0.0);
		vec3 c = mix(vec3(1.0, 0.36, 0.15), vec3(1.0, 0.50, 0.24), smoothstep(0.05, 0.55, att));
		c = mix(c, vec3(1.0, 0.68, 0.42), smoothstep(0.55, 1.0, att));
		float pale = kind > 4.5 && kind < 5.5 ? 1.0 - flare : (kind > 2.5 && kind < 3.5 ? 1.0 : 0.0);
		c = mix(c, mix(vec3(0.60, 0.60, 0.60), vec3(0.78, 0.655, 0.52), nt) * mix(0.8, 1.0, att), pale);
		c = mix(vec3(0.36, 0.46, 0.62), c, smoothstep(0.0, 0.42, att));   // zum Rand hin verliert das Feuer seine Farbe
		if (damp > 0.01) {
			vec2 away = normalize(map_fwd);
			float soft = mix(0.55, 0.05, pool);
			if (kind < 2.5) {   // Feuer: Die Flamme selbst steht kopf im Wasser
				float go = dot(dv, away) / max(dot(ray.xz, away), 0.05);
				float tall = kind < 0.5 ? 2.3 : 1.3;
				if (go > 0.0) {
					gloss += vec3(1.0, 0.40, 0.10) * flame_at(dot(dv - ray.xz * go, map_right), ray.y * go - (kind < 0.5 ? 0.5 : 1.0), tall, soft) * mix(0.35, 1.5, pool);
				}
			}
			vec3 hv = normalize(normalize(vec3(dv.x, kind > 2.5 && kind < 3.5 ? 2.1 : 1.1, dv.y)) - v_dir);   // Lichtkegel, an Steinkanten als Funkeln
			float hn = max(dot(mir, hv), 0.0);
			gloss += c * att * (pow(hn, mix(22.0, 260.0, pool)) * mix(0.55, 1.6, pool) + pow(hn, 9.0) * 0.10);
		}
		fire += c * att * nl * nl * (kind > 3.3 && kind < 3.5 ? 4.2 : (kind > 5.5 || (kind > 2.5 && kind < 3.5) ? 0.85 : 1.9));
	}
	fire *= smoothstep(0.0, 0.60, L);
	vec3 hue = (fire + 0.02) / (max(fire.r, max(fire.g, fire.b)) + 0.02);   // Farbe des Lichts hier: färbt Rauch und Dunst
	float sky = pow(max(dot(N, SKY) * 0.72 + 0.28, 0.0), 1.4) * (1.0 - 0.78 * gm.b * ground);
	vec3 amb = mix(vec3(0.16, 0.19, 0.235) + vec3(0.54, 0.55, 0.55) * sky,
			(vec3(0.034, 0.050, 0.080) + vec3(0.085, 0.130, 0.205) * sky) * moon, nt);
	amb += mix(vec3(0.15, 0.17, 0.195), vec3(0.020, 0.032, 0.055) * moon, nt) * max(N.y, 0.0) * (1.0 - ground * 0.65);
	vec3 chill = vec3(0.0);
	for (int i = 0; i < cold_count; i++) {   // Altar, Runen, Wegmarken, Segen
		chill += cold_col[i].rgb * cold[i].w * pow(1.0 - smoothstep(0.0, cold[i].z, length(p - cold[i].xy)), 2.0) * mix(0.15, 0.55, nt);
	}
	float contact = 1.0 - 0.68 * smoothstep(0.08, 0.95, gm.g);    // dunkel am Fuß der Wände
	fire *= mix(1.0, contact, 0.45);
	amb *= mix(1.0, contact, 0.75 * max(ground, foot));

	// ---- Stoffe
#ifdef SPAR
	vec3 around = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		around += linear_screen(SCREEN_UV + vec2(i < 2 ? 18.0 : -18.0, (i & 1) == 0 ? 18.0 : -18.0) * px) * 0.25;
	}
	float wide = max(dot(around, vec3(0.3, 0.59, 0.11)), 0.0005);
	float near = mix(wide, 0.025, 0.65);   // nur vier Proben ringsum: allein daran gemessen würden Dächer und Nadeln fleckig
#else
	vec3 around = pow(textureLod(screen_tex, SCREEN_UV, 5.5).rgb, vec3(2.2));
	float wide = max(dot(around, vec3(0.3, 0.59, 0.11)), 0.0005);
	float near = max(dot(pow(textureLod(screen_tex, SCREEN_UV, 3.5).rgb, vec3(2.2)), vec3(0.3, 0.59, 0.11)), 0.0004);
#endif
	float shade = mix(0.55, 1.0, smoothstep(0.12, 0.8, ls / wide));   // echte Schatten (Bäume, Figuren) auf der Asche
	float ember = smoothstep(0.80, 0.93, (src.r - src.b) / max(src.r, 0.001)) * smoothstep(0.25, 0.6, src.r);   // Glut, nicht angeleuchtetes Holz
	float cold_glow = smoothstep(0.75, 0.9, (src.g - src.r) / max(src.g, 0.001)) * smoothstep(0.2, 0.5, src.g);   // Pilze, Kräuter, Maskenaugen leuchten kalt
	vec2 b = vec2(dot(p, map_right), dot(p, map_fwd));
	vec3 floor_c = vec3(0.0);
	if (ground > 0.0) {   // totes Gras, in den Mulden flache Asche, dazwischen getretene Wege
		float blade = blades(b, 0.075, 0.62);
#ifndef SPAR
		blade = max(blade, blades(b + 31.7, 0.11, 0.95) * 0.9);
#endif
		float patches = texture(noise_tex, p * 0.017).r * 0.65 + texture(noise_tex, p * 0.052 + 0.2).g * 0.35;
		floor_c = mix(vec3(0.074, 0.084, 0.068), vec3(0.152, 0.156, 0.126), smoothstep(0.34, 0.66, patches));
		floor_c *= 0.80 + mix(0.10, 0.62, smoothstep(0.38, 0.62, texture(noise_tex, p * 0.083 + 0.6).b)) * (blade - 0.38);
		floor_c = mix(floor_c, vec3(0.185, 0.190, 0.180) * (0.9 + 0.2 * grain), smoothstep(0.50, 0.72, drift * 0.6 + patches * 0.5) * 0.7);
		floor_c = mix(floor_c, vec3(0.128, 0.104, 0.086) * (0.75 + 0.5 * grain), smoothstep(0.25, 0.75, bare));
		vec3 rock = vec3(0.115, 0.122, 0.124) * (0.25 + 1.5 * slab.a) * mix(0.35, 1.0, smoothstep(0.06, 0.34, slab.b));
		floor_c = mix(floor_c, rock, pave);
		floor_c *= mix(1.0, 0.62, damp) * mix(1.0, 0.45, pool);
		floor_c *= mix(0.50, 1.0, shade) * mix(0.45, 1.0, contact);
	}
	float relief = clamp(ls / near, 0.12, 2.4);
	vec3 tone = clamp(src / max(ls, 0.002), vec3(0.6), vec3(1.5, 1.3, 1.05));
	vec3 thing = mix(vec3(0.098, 0.102, 0.098) * mix(vec3(1.0), tone, 0.30) * (0.30 + 0.70 * relief),
			vec3(0.026, 0.037, 0.033) * (0.5 + 0.9 * relief), leaves);
	thing = mix(thing, vec3(0.118, 0.125, 0.118) * (0.7 + 0.6 * grain) * (0.25 + 0.75 * relief), cover * (1.0 - leaves) * 0.85);

	// ---- Licht darauf: trüber Tag, nachts mattes Mondlicht; kräftig leuchtet nur das Feuer
	vec2 pa = p + v_dir.xz * ((1.4 - w.y) / min(v_dir.y, -0.01));   // Rauch hängt auf 1,4 m
	vec2 wr = texture(noise_tex, pa * 0.012 + vec2(TIME * 0.0012, -TIME * 0.0008)).rg - 0.5;
	float smoke = texture(noise_tex, pa * 0.022 + wr * 0.35 + vec2(TIME * 0.0022, TIME * 0.0012)).b * 0.7
			+ texture(noise_tex, pa * 0.06 + wr * 0.6 - vec2(TIME * 0.004, 0.0)).b * 0.3;
	smoke = smoothstep(0.30, 0.85, smoke);
	float La = light_at(pa);
	float inside = smoothstep(0.0, 0.60, L);
	vec3 mood = mix(vec3(1.0), vec3(1.35, 0.80, 0.72), boss_night * nt) * (1.0 - siege * nt * (0.07 + 0.05 * sin(TIME * 1.1 + smoke * 3.0)));
	vec3 dim = mix(vec3(1.02, 1.08, 1.05), vec3(0.56, 0.66, 0.69) * mix(0.82, 1.0, inside) * moon, nt) * mood;
	vec3 glow = fire * mix(0.35, 1.0, nt);
	vec3 col = mix(thing, floor_c, ground) * (dim * (0.55 + 0.62 * sky) * mix(1.16, 1.28, inside) + glow * 1.75 + chill * 3.0);

	if (damp > 0.01) {
		float fres = 0.05 + 0.95 * pow(1.0 - max(dot(-v_dir, mir), 0.0), 5.0);
		vec2 up = (p + ray.xz * 14.0) * 0.016;
		float sky_c = texture(noise_tex, up + TIME * 0.0012).b * 0.65 + texture(noise_tex, up * 3.1 - TIME * 0.0018).g * 0.35;
		vec3 air = mix(vec3(0.215, 0.250, 0.245), vec3(0.085, 0.112, 0.128) * moon + hue * 0.10 * L * L, nt) * mood * mix(0.45, 1.45, smoothstep(0.30, 0.68, sky_c));   // der helle Dunst darüber
		float open = mix(0.35, 1.0, contact) * (1.0 - 0.55 * gm.b);
		vec3 back = air * open;
#ifndef MIRROR
		for (int i = 0; i < figure_count; i++) {   // nachgeahmt: Jede Figur steht als dunkler Umriss im Wasser
			vec2 df = figures[i].xy - p;
			float go = dot(df, map_fwd) / max(dot(ray.xz, map_fwd), 0.05);
			if (go > 0.0 && go < 5.0 && abs(figures[i].w - 2.9) > 0.05) {
				float y = ray.y * go / (figures[i].z * 0.78);
				float x = abs(dot(df - ray.xz * go, map_right));
				float wide = 0.30 * smoothstep(-0.5, 0.45, y) * (1.0 - 0.55 * smoothstep(0.60, 1.0, y));
				back *= 1.0 - 0.62 * smoothstep(wide + 0.14, wide - 0.12, x) * smoothstep(1.05, 0.9, y);
			}
		}
#endif
#ifdef MIRROR
		mat4 pv = PROJECTION_MATRIX * VIEW_MATRIX;
		vec3 at = (pv * vec4(w + vec3(0.0, 0.03, 0.0), 1.0)).xyz;   // gerade Kamera: Der Strahl ist auch im Bild eine Gerade
		vec3 by = (pv * vec4(ray, 0.0)).xyz;
		float per_m = (pv * vec4(v_dir, 0.0)).z;
#ifdef SPAR
		const int STEPS_R = 16;
#else
		const int STEPS_R = 28;
#endif
		float far = 0.0;
		float last = 0.0;
		float jit = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		float hit = 0.0;
		for (int i = 0; i < STEPS_R; i++) {
			far = 0.06 + 11.0 * pow((float(i) + jit) / float(STEPS_R), 1.6);
			vec3 q = at + by * far;
			vec2 uv = q.xy * 0.5 + 0.5;
			if (uv.y > 1.0 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0) break;
			float gone = (q.z - (textureLod(depth_tex, uv, 0.0).r * 2.0 - 1.0)) / per_m;   // Meter hinter dem, was dort zu sehen ist
			if (gone > 0.0 && gone < 0.35 + (far - last) * 1.3) {
				hit = 1.0;
				break;
			}
			last = far;
		}
		if (hit > 0.5) {
			float lo = last;
			float past = 0.0;
			for (int i = 0; i < 5; i++) {
				float mid = (lo + far) * 0.5;
				vec3 q = at + by * mid;
				float gone = (q.z - (textureLod(depth_tex, q.xy * 0.5 + 0.5, 0.0).r * 2.0 - 1.0)) / per_m;
				if (gone > 0.0) { far = mid; past = gone; } else lo = mid;
			}
			vec2 uv = (at + by * far).xy * 0.5 + 0.5;
#ifdef SPAR
			vec3 s = linear_screen(uv);
#else
			vec3 s = pow(textureLod(screen_tex, uv, mix(2.5, 0.6, pool)).rgb, vec3(2.2));
#endif
			vec3 wh = w + ray * far;
			float ls2 = dot(s, vec3(0.3, 0.59, 0.11));
			float heat = smoothstep(0.80, 0.93, (s.r - s.b) / max(s.r, 0.001)) * smoothstep(0.25, 0.6, s.r);
			vec3 seen = vec3(0.060, 0.064, 0.064) * (0.25 + 0.75 * clamp(ls2 / near, 0.1, 2.4)) * (dim + glow * 1.6 + hue * light_at(wh.xz) * nt * 0.5);
			seen = mix(seen, s * vec3(2.6, 1.45, 0.8), heat);
			vec2 rim = smoothstep(vec2(0.0), vec2(0.06), uv) * smoothstep(vec2(1.0), vec2(0.92), uv);
			back = mix(back, seen, rim.x * rim.y * smoothstep(11.0, 7.0, far) * smoothstep(0.45, 0.15, past) * smoothstep(0.15, 0.4, ray.y) * mix(0.3, 1.0, pool * pool));   // past: an Kanten geht der Strahl dahinter vorbei und trifft nichts
		}
#endif
		float mirror = mix(0.16, 0.74, pool) * damp + fres * damp * 0.5;
		col = mix(col, back, clamp(mirror, 0.0, 0.85) * ground);
		col += gloss * damp * ground * mix(0.30, 1.0, nt);
	}

	float body = smoothstep(0.1, 0.5, fig) * (1.0 - ground);
	bool foe = who > 1.5 && who < 2.95;
	if (body > 0.01) {
		vec3 f;
		if (who > 0.5 && who < 1.5) {   // der Held behält sein eigenes Licht
			f = mix(vec3(ls), src, 0.62) + vec3(0.150, 0.138, 0.135) * mix(1.0, clamp(relief, 0.25, 2.2), 0.7) * (amb + chill + fire * mix(0.6, 1.0, nt)) + src * fire * 0.3;
			f *= 1.0 - 0.5 * smoothstep(0.05, 0.6, max(fire.r, 1.0 - nt));
			f = mix(f, (f * vec3(1.36, 1.72, 2.2) + vec3(0.016, 0.024, 0.042)) * mood, nt * (1.0 - inside));
			f += (vec3(0.012, 0.016, 0.024) + hue * 0.035 * La * (0.4 + 0.6 * smoke) + vec3(0.060, 0.088, 0.135) * smoothstep(0.0, 0.50, L) * (1.0 - smoothstep(0.25, 0.90, L)) * (0.25 + 0.75 * sky)) * nt;   // Schein der Laterne in der Luft, Mondsaum
		} else {   // Gegner und Bewohner stehen dunkel vor dem hellen Grund
			f = (foe ? vec3(0.062, 0.066, 0.072) : vec3(0.105, 0.098, 0.088)) * mix(vec3(1.0), tone, 0.30) * (0.25 + 0.75 * clamp(sqrt(ls) * 2.6, 0.0, 1.5));
			f *= dim * (0.5 + 0.8 * sky) * mix(1.0, 1.5, nt) + glow * 1.1 + chill * 2.0;
			if (foe) {
				float heat = smoothstep(0.50, 0.85, (src.r - src.b) / max(src.r, 0.001)) * smoothstep(0.15, 0.60, src.r);
				f += vec3(0.150, 0.016, 0.008) * heat * heat;
			}
		}
		col = mix(col, f, body);
	}
	col = mix(col, vec3(0.105, 0.130, 0.132) * mix(1.0, 0.45, nt) * (0.7 + 0.9 * texture(noise_tex, b * vec2(0.05, 0.30) + vec2(TIME * 0.006, 0.0)).g), wet);
	ember *= (1.0 - ground) * (foe ? 1.0 - body : 1.0);
	col = mix(col, src * vec3(2.6, 1.45, 0.8), ember);
	col = mix(col, src * 0.75, cold_glow);

	// ---- Nebel: zieht in Schichten, öffnet sich um Figuren. Fernes verschwindet darin, Bäume und Mauern bleiben als Schattenriss;
	// nachts verbirgt er statt Schwarz, was das Licht nicht erreicht
	float ahead = dot(p - map_center, map_fwd);
	if (haze > 0.0) {
		float solid = (1.0 - ground) * (1.0 - body) * (1.0 - wet);
		vec2 fog = fog_at(w, v_dir);
		float deep = smoothstep(3.0, 21.0, ahead);
		float k = fog.x * 0.85 * mix(0.55, 1.5, smoothstep(-8.0, 14.0, ahead)) * (1.0 - 0.70 * gap);
		k += deep * deep * 2.4 * mix(1.0, 0.72, smoothstep(0.0, 7.0, w.y)) * (1.0 - 0.55 * solid);
		k += solid * exp(-max(w.y, 0.0) / 1.8) * 0.30 + (1.0 - inside) * nt * 0.55;
		vec3 mist = mix(vec3(0.190, 0.222, 0.212), vec3(0.112, 0.138, 0.144) * moon + hue * 0.12 * La * La, nt) * mix(0.80, 1.15, fog.y) * mood;
		col = mix(col, mist, (1.0 - exp(-k * haze)) * (1.0 - 0.96 * body) * (1.0 - ember) * (1.0 - 0.5 * wet));
		col += hue * La * La * smoke * 0.05 * nt * (1.0 - body);
	}

	col *= 1.0 - 0.94 * smoothstep(0.08, 0.20, min(src.r, src.b) - src.g * 2.0);   // Kennfarbe Purpur: Schlund eines Dungeons (gruft_bau.gd „void“)

	if (beam > 0.001) {   // fahles Gold, flach über die Asche gestreift: Orange bleibt der Glut
		float rake = max(dot(N, normalize(vec3(SKY.x, 0.22, SKY.z))) * 0.85 + 0.15, 0.0);
		col += vec3(1.05, 0.84, 0.56) * beam * (rake * rake * mix(0.22 + 0.2 * relief, 0.9, ground) + smoke * 0.16);
	}

	// Wahnsinns-Sicht (16.12., Max): im Dunkeln lila Umrisse von allem, was über dem Boden steht
	float mk = smoothstep(0.15, 0.75, madness) * mix(0.3, 1.0 - inside, nt);
	if (mk > 0.02 && w.y > 0.2) {
		vec2 o = (2.0 + 1.5 * mk) * VIEWPORT_SIZE.y / 1080.0 * px;
		float dz = 0.0;
		for (int i = 0; i < 4; i++) {
			vec2 k = i < 2 ? vec2(i == 0 ? o.x : -o.x, 0.0) : vec2(0.0, i == 2 ? o.y : -o.y);
			dz = max(dz, dot(world_at(SCREEN_UV + k, ip, iv) - w, v_dir));   // Nachbar weiter weg: äußere Kante
		}
		float line = smoothstep(0.12, 0.4, dz) * mk * (0.85 + 0.15 * sin(TIME * 2.3 + smoke * 6.0));
		col = mix(col, vec3(0.44, 0.09, 1.3), max(line, 0.06 * mk * smoothstep(0.2, 0.6, w.y)));
	}
	float edge = lost_at(p);
	if (edge > -26.0 && w.y > -6.0) {   // Rand der Welt: Der Boden zerfällt in Schollen, dahinter ist nichts (w.y: nicht, wo das Lager im Süden endet)
		vec2 fw = normalize(v_dir.xz);
		if (ground > 0.5) {
			vec2 q = plate(p);
			float k = smoothstep(-22.0, 0.0, edge);
			col *= 1.0 - 0.75 * k * (1.0 - smoothstep(0.02, 0.05 + 0.16 * k, q.y));
			col += vec3(0.035, 0.050, 0.078) * k * nt * smoothstep(0.0, 0.3, q.y);   // nachts fangen die Schollen Mondlicht
			col *= mix(1.0, 0.72 + 0.5 * hash2(floor(vec2(q.x * 9.0))).x, k * 0.6);
			if (q.x > 0.0) {
				vec3 side = vec3(0.0);
#ifdef SPAR
				const int STEPS = 6;
#else
				const int STEPS = 12;
#endif
				for (int i = 1; i <= STEPS; i++) {   // Bruchkante der Scholle dahinter
					float h = float(i) * 1.92 / float(STEPS);
					if (plate(p + fw * h).x <= 0.0) {
						float tex = texture(ash_tex, vec2(dot(p, vec2(-fw.y, fw.x)) * 0.35, h * 0.25)).b;
						side = mix(vec3(0.050, 0.066, 0.098), vec3(0.105, 0.112, 0.125), 1.0 - nt) * (0.35 + 1.3 * tex) * pow(1.0 - h / 1.95, 1.6);
						break;
					}
				}
				col = side;
			}
		} else {   // was darauf steht, verliert von oben her seine Form
			float n = texture(noise_tex, vec2(dot(p, vec2(-fw.y, fw.x)) * 0.11, w.y * 0.13 - TIME * 0.02)).g;
			float gone = smoothstep(-0.12, 0.12, edge * 0.085 + 0.55 + w.y * 0.07 - n * 1.5);
			col = mix(col, vec3(0.0), max(max(smoothstep(-16.0, 2.0, edge) * 0.72, gone), smoothstep(2.0, 9.0, edge)));
		}
		col = mix(col, vec3(0.0), smoothstep(-1.0, 26.0, edge) * 0.9);
	}
	col *= 1.12;
	ALBEDO = clamp((col * (2.51 * col + 0.03)) / (col * (2.43 * col + 0.59) + 0.14), 0.0, 1.0);   // Filmkurve
}
