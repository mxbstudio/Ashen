// Aschewelt (24.12., Max): warmes Feuerlicht läuft weich in kaltes Mondlicht aus, der Boden ist dicke, weiche Asche. Ein bildfüllendes
// Rechteck (darkness.gd) liest das fertige Bild und die Tiefe, rechnet daraus die Stelle in der Welt aus und beleuchtet
// sie neu: Asche als Höhenfeld mit Verwehungen und Spuren (ash_map.gd), Feuer von der Seite, kaltes Mond-/Taglicht.
// Orange gehört der Glut (31.12.): Feuer leuchtet orange, Laternen und Fenster fahl wie Talg, am Tag nur weiß; Stoffe sind fast
// farblos. Die Laterne des Helden wird erst orange, wenn Glut in sie strömt (flare).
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
uniform vec4 lights[48];          // x, z, Radius, Art (3 Laterne/Fenster, 5 Held, 6 Glut im Haus, +10 = erlöschend); [0] = Laterne des Helden
uniform float flare = 0.0;        // Laterne des Helden lodert von Glut auf (lantern.gd)
uniform int light_count = 0;
uniform vec4 cold[8];             // kaltes Licht: x, z, Radius, Stärke
uniform vec4 cold_col[8];
uniform int cold_count = 0;
uniform float night = 1.0;
uniform float moon = 1.0;         // Helligkeit außerhalb des Lichts (Regler Brightness, Darkness at night)
uniform float haze = 0.3;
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
		leaves = smoothstep(0.12, 0.40, min(length(r - l), length(u - d)));   // Nadeln: zerklüftet in beiden Richtungen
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

	// ---- Wo liegt Asche?
	float drift = texture(ash_tex, p / 21.0).r;
	float grain = texture(ash_tex, p / 2.3).b;
	float bare = gm.r * mix(0.55, 1.2, smoothstep(0.3, 0.7, texture(noise_tex, p * 0.13).g));   // Wege: Asche unregelmäßig weggetreten
	float cover = mix(0.55, 1.0, smoothstep(0.08, 0.42, drift * 0.7 + grain * 0.3)) * (1.0 - bare * 0.92);
	float cap = 0.0;    // Ascheschicht auf den Dächern (Kennfarbe Blau, aschenhaus.gdshader)
	float fig = 0.0;    // Figur: keine Asche, dunkler als der Boden, damit sie sich abhebt
	float foot = 0.0;   // an Wänden hochgewehte Asche
	float who = 0.0;    // Art der nächsten Figur
	float gap = 0.0;    // so weit öffnet sich der Nebel
	float next = 0.95;
	for (int i = 0; i < figure_count; i++) {
		float d = length(p - figures[i].xy);
		gap = max(gap, fog_gap(i, d));
		if (d < 0.95 && w.y < figures[i].z && ground < 0.99) {
			fig = max(fig, smoothstep(0.95, 0.75, d));
			if (d < next) {
				next = d;
				who = figures[i].w;
			}
		}
	}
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
		cover = mix(up * 0.96, cover, ground);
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
		fire += c * att * nl * nl * (kind > 5.5 || (kind > 2.5 && kind < 3.5) ? 0.85 : 1.9);
	}
	fire *= smoothstep(0.0, 0.60, L);
	vec3 hue = (fire + 0.02) / (max(fire.r, max(fire.g, fire.b)) + 0.02);   // Farbe des Lichts hier: färbt Rauch und Dunst
	float sky = pow(max(dot(N, SKY) * 0.72 + 0.28, 0.0), 1.4) * (1.0 - 0.78 * gm.b * ground);
	vec3 amb = mix(vec3(0.16, 0.19, 0.235) + vec3(0.54, 0.55, 0.55) * sky,
			(vec3(0.034, 0.050, 0.080) + vec3(0.085, 0.130, 0.205) * sky) * moon, nt);
	amb += mix(vec3(0.15, 0.17, 0.195), vec3(0.020, 0.032, 0.055) * moon, nt) * max(N.y, 0.0) * (1.0 - ground * 0.65);
	for (int i = 0; i < cold_count; i++) {   // Altar, Runen, Wegmarken, Segen
		amb += cold_col[i].rgb * cold[i].w * pow(1.0 - smoothstep(0.0, cold[i].z, length(p - cold[i].xy)), 2.0) * mix(0.15, 0.55, nt);
	}
	float contact = 1.0 - 0.68 * smoothstep(0.08, 0.95, gm.g);    // dunkel am Fuß der Wände
	fire *= mix(1.0, contact, 0.45);
	amb *= mix(1.0, contact, 0.75 * max(ground, foot));
	vec3 lit = amb + fire * mix(0.6, 1.0, nt);

	// ---- Stoffe
#ifdef SPAR
	vec3 around = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		around += linear_screen(SCREEN_UV + vec2(i < 2 ? 18.0 : -18.0, (i & 1) == 0 ? 18.0 : -18.0) * px) * 0.25;
	}
	float wide = max(dot(around, vec3(0.3, 0.59, 0.11)), 0.0005);
	float near = wide;
#else
	vec3 around = pow(textureLod(screen_tex, SCREEN_UV, 5.5).rgb, vec3(2.2));
	float wide = max(dot(around, vec3(0.3, 0.59, 0.11)), 0.0005);
	float near = max(dot(pow(textureLod(screen_tex, SCREEN_UV, 3.5).rgb, vec3(2.2)), vec3(0.3, 0.59, 0.11)), 0.0004);
#endif
	float shade = mix(0.55, 1.0, smoothstep(0.12, 0.8, ls / wide));   // echte Schatten (Bäume, Figuren) auf der Asche
	vec3 ash = mix(vec3(0.50, 0.485, 0.47), vec3(0.62, 0.61, 0.60), smoothstep(0.3, 0.8, texture(noise_tex, p * 0.03).r));
	ash *= (0.82 + 0.26 * grain) * mix(0.86, 1.04, drift) * (1.0 + 0.35 * cap);
	vec3 earth = mix(vec3(0.055, 0.047, 0.043) * (0.6 + 0.9 * grain), mix(vec3(ls), src, 0.35) / wide * 0.07, smoothstep(0.3, 0.7, bare));   // Weg, Acker
	vec3 floor_c = mix(earth, ash, cover) * lit * mix(1.0, shade, ground);
	float ember = smoothstep(0.80, 0.93, (src.r - src.b) / max(src.r, 0.001)) * smoothstep(0.25, 0.6, src.r);   // Glut, nicht angeleuchtetes Holz
	float cold_glow = smoothstep(0.75, 0.9, (src.g - src.r) / max(src.g, 0.001)) * smoothstep(0.2, 0.5, src.g);   // Pilze, Kräuter, Maskenaugen leuchten kalt
	vec3 thing = mix(vec3(ls), src, mix(0.28, 0.62, fig)) * mix(1.05, 1.0, nt);
	thing = mix(thing, vec3(ls) * vec3(0.75, 0.72, 0.72), leaves * 0.35);
	thing = thing * mix(1.0, 0.9, nt) + vec3(0.150, 0.138, 0.135) * mix(1.0, mix(clamp(ls / near, 0.25, 2.2), clamp(sqrt(ls) * 4.6 + 0.04, 0.1, 1.9), leaves), mix(0.7, 1.0, leaves)) * lit * (1.0 - ember) * (1.0 - 0.8 * wet) + src * fire * 0.3;
	thing += vec3(0.034, 0.050, 0.078) * (0.25 + sky) * clamp(ls / near, 0.35, 1.8) * moon * nt * step(0.05, gm.g) * (1.0 - fig) * (1.0 - ember);   // Mond auf Gebäuden: die Form bleibt lesbar
	thing *= 1.0 - 0.5 * fig * (1.0 - ember) * smoothstep(0.05, 0.6, max(fire.r, 1.0 - nt));
	thing += ash * lit * leaves * smoothstep(0.02, 0.22, ls) * 0.30;
	thing = mix(thing, src * vec3(2.4, 1.7, 1.2), ember);
	thing = mix(thing, src * 1.3, cold_glow);
	// Schwelbrand: verkohlte Stellen, in deren Rissen es nachts noch glimmt
	float smoulder = smoothstep(0.60, 0.78, textureLod(noise_tex, p * 0.037 + 0.41, 3.0).g) * ground * (1.0 - bare);
	float crack = smoulder > 0.0 ? smoothstep(0.60, 0.98, texture(ash_tex, p / 5.2 + 0.3).a) : 0.0;
	floor_c *= 1.0 - smoulder * (0.25 + 0.4 * crack);
	vec3 col = mix(thing, floor_c, mix(cover, 1.0, ground) * (1.0 - ember * (1.0 - ground)));

	// ---- Nacht: draußen kaltes Mondlicht, das Feuer läuft weich darin aus
	vec2 pa = p + v_dir.xz * ((1.4 - w.y) / min(v_dir.y, -0.01));   // Rauch hängt auf 1,4 m
	vec2 wr = texture(noise_tex, pa * 0.012 + vec2(TIME * 0.0012, -TIME * 0.0008)).rg - 0.5;
	float smoke = texture(noise_tex, pa * 0.022 + wr * 0.35 + vec2(TIME * 0.0022, TIME * 0.0012)).b * 0.7
			+ texture(noise_tex, pa * 0.06 + wr * 0.6 - vec2(TIME * 0.004, 0.0)).b * 0.3;
	smoke = smoothstep(0.30, 0.85, smoke);
	float La = light_at(pa);
	float inside = smoothstep(0.0, 0.60, L);
	vec3 mood = mix(vec3(1.0), vec3(1.9, 0.62, 0.45), boss_night);
	float press = 1.0 - siege * (0.12 + 0.10 * sin(TIME * 1.1 + smoke * 3.0));
	if (nt > 0.02) {
		vec3 dark = col * vec3(0.62, 0.78, 1.0) + vec3(0.010, 0.015, 0.026) * (0.35 + smoke * 1.6);
		dark *= mix(0.82, 2.2, fig);   // Figuren bleiben im Dunkeln lesbar
		dark = mix(dark, col, cold_glow);
		dark += vec3(0.05, 0.080, 0.13) * (1.0 - ground) * cover * sky * 0.6;
		dark *= press * mood;
		col = mix(col, mix(dark, col, inside), nt);
		col += vec3(0.060, 0.088, 0.135) * smoothstep(0.0, 0.50, L) * (1.0 - smoothstep(0.25, 0.90, L)) * (0.25 + 0.75 * sky) * mood * nt;   // Mondsaum um das Licht
		col += hue * 0.55 * La * La * smoke * 0.07 * nt;
	}
	float ahead = dot(p - map_center, map_fwd);
	if (nt < 0.98) {   // kalter Aschetag: Bodennebel in Schichten, fern heller
		float fog = clamp(smoothstep(-2.0, 16.0, ahead) * 0.55 + smoke * 0.22 * exp(-max(w.y, 0.0) / 1.6), 0.0, 0.8) * (1.0 - 0.6 * wet);
		col = mix(col, vec3(0.215, 0.235, 0.265), fog * (1.0 - nt));
	}
	col = mix(col, src * vec3(2.6, 1.45, 0.9), ember * (1.0 - ground));
	col += vec3(1.0, 0.24, 0.04) * crack * crack * smoulder
			* (0.55 + 0.45 * sin(TIME * 0.9 + texture(noise_tex, p * 0.09).r * 14.0)) * 0.6 * nt;
	vec3 veil = mix(vec3(0.20, 0.215, 0.24), vec3(0.017, 0.026, 0.045) + hue * 0.075 * La, nt);
	col = mix(col, veil, clamp((0.33 + smoke) * haze * exp(-max(w.y, 0.0) / 2.2) * mix(0.55, 1.0, smoothstep(-3.0, 15.0, ahead)), 0.0, 0.5) * (1.0 - ember));

	// Figuren heben sich ab: Held knochenfahl, Gegner bleich mit dunkelroter Glut; Zustände (Brand, Fessel …) färben weiter
	float body = step(0.3, fig) * (1.0 - ground) * (1.0 - leaves);
	if (body > 0.0 && who < 2.95) {
		float far = mix(1.0, 0.45 + 0.55 * inside, nt);
		if (who < 1.5) {
			float cloth = clamp(pow(ls * mix(9.0, 7.0, nt), 0.8) * 1.25, 0.0, 1.9);
			col = mix(col, vec3(0.80, 0.71, 0.58) * (0.14 + 0.80 * cloth) * mix(0.7, 1.0, far) * mix(0.50, 1.0, nt), body * 0.88 * smoothstep(0.74, 0.56, next) * step(w.y, 2.05));   // eng am Körper: Wurzeln und Zweige neben ihm bleiben Holz
		} else {
#ifdef SPAR
			near = min(near, 0.014);   // nur vier Proben ringsum: im Feuerschein wären die Gegner sonst schwarz
#endif
			float relief = clamp(ls / near, 0.0, 1.25) * (0.25 + 0.75 * max(dot(N, normalize(vec3(-0.75, 0.55, 0.35))) * 0.6 + 0.4, 0.0));
			float heat = smoothstep(0.45, 0.72, (src.r - src.b) / max(src.r, 0.001)) * smoothstep(0.05, 0.35, src.r);
			vec3 bone = mix(vec3(0.50, 0.54, 0.62), vec3(0.60, 0.53, 0.47), inside * nt) * (0.05 + 0.85 * relief * relief) * mix(0.75, 1.0, far);
			bone *= mix(vec3(1.0), src / max(ls, 0.002), 0.14);
			col = mix(col, mix(bone, vec3(0.95, 0.15, 0.035) * (0.25 + 0.9 * src.r), heat * 0.85), body * 0.80);
		}
	}

	// ---- Nebel: Häuser und Stämme stehen bis zur Traufe darin, Fernes verblasst, am Feuer wird er warm
	if (haze > 0.0) {
		float thing_k = (1.0 - ground) * (1.0 - body) * (1.0 - wet);
		float deep = mix(0.55, 1.25, smoothstep(-9.0, 14.0, ahead));
		vec2 fog = fog_at(w, v_dir);
		float k = (fog.x * deep * 1.9 + 0.12 * ground) * (1.0 - 0.78 * gap * ground) * (1.0 - 0.92 * body);
		k += exp(-max(w.y, 0.0) / 2.2) * thing_k * 0.45 * deep * (1.0 - gap);
		k = max(k, thing_k * smoothstep(2.0, 17.0, ahead) * 0.70);
		col *= mix(0.80, 1.0, max(nt, body)) * (1.0 - 0.40 * gap * ground);   // der Tag bleibt düster
		vec3 mist = mix(vec3(0.225, 0.238, 0.262), (vec3(0.140, 0.178, 0.240) * moon * mix(1.05, 1.0, inside)) * mood * press + hue * 0.24 * smoothstep(0.1, 1.0, L), nt);
		col = mix(col, mist * mix(0.62, 1.20, fog.y), 0.93 * (1.0 - exp(-4.5 * haze * k)) * (1.0 - ember * (1.0 - ground)) * (1.0 - 0.7 * wet));
	}

	if (beam > 0.001) {   // fahles Gold, flach über die Asche gestreift: Orange bleibt der Glut
		float rake = max(dot(N, normalize(vec3(SKY.x, 0.22, SKY.z))) * 0.85 + 0.15, 0.0);
		col += vec3(1.05, 0.84, 0.56) * beam * (rake * rake * mix(0.22 + 0.4 * clamp(ls / near, 0.0, 2.0) * 0.5, 0.9, ground * cover) + smoke * 0.16);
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
