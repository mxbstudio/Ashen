// Aschewelt (24.12., Max): das Licht brennt Löcher in die Nacht, der Boden ist dicke, weiche Asche. Ein bildfüllendes
// Rechteck (darkness.gd) liest das fertige Bild und die Tiefe, rechnet daraus die Stelle in der Welt aus und beleuchtet
// sie neu: Asche als Höhenfeld mit Verwehungen und Spuren (ash_map.gd), Feuer von der Seite, kaltes Mond-/Taglicht.
// Alles, was vor dem Rechteck durchsichtig gezeichnet wird, fehlt im Bild: Wege, Bach und Acker sind deshalb „scissor“,
// Blut und Nadeln werden danach multipliziert. SPAR („#define SPAR“, Battery Saver) lässt Feinheiten weg.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
#ifdef SPAR
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
const int FIRES = 7;
uniform sampler2D ash_tex : repeat_enable, filter_linear_mipmap;               // R Verwehung, B Korn, A Risse
#else
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
const int FIRES = 16;
uniform sampler2D ash_tex : repeat_enable, filter_linear_mipmap_anisotropic;
#endif
uniform sampler2D dune_tex : repeat_enable, filter_linear_mipmap;   // asche_duenen.png: RG Neigung, B Höhe (21 m)
uniform sampler2D height_tex : filter_linear, repeat_disable;       // Bachbett (world.gd)
uniform vec4 height_rect;
uniform float bed_depth = 0.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D light_map : filter_linear;    // light_map.gdshader
uniform vec2 map_center;
uniform vec2 map_right;
uniform vec2 map_fwd;
uniform vec2 map_size;
uniform sampler2D ground_map : filter_linear;   // ash_map.gd: R Spur/freie Erde, G Verwehung an Wänden, B Hausschatten
uniform vec2 ground_center;
uniform vec2 ground_size;
uniform vec4 lights[48];          // x, z, Radius, Art (+10 = erlöschend); [0] = Laterne des Helden
uniform int light_count = 0;
uniform vec4 figures[24];         // x, z der Figuren: auf ihnen liegt keine Asche
uniform int figure_count = 0;
uniform vec4 cold[8];             // kaltes Licht: x, z, Radius, Stärke
uniform vec4 cold_col[8];
uniform int cold_count = 0;
uniform float night = 1.0;
uniform float moon = 1.0;         // Helligkeit außerhalb des Lichts (Regler Brightness, Darkness at night)
uniform float haze = 0.3;
uniform float madness = 0.0;
uniform float siege = 0.0;
uniform float boss_night = 0.0;

const float EDGE = 0.22;          // Lichtwert, ab dem die Nacht weggebrannt ist
const vec3 SKY = vec3(-0.697, 0.486, 0.528);    // zum Mond / zur Sonne

varying flat vec3 v_dir;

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

float burn(float l, vec2 p) {     // > 0: das Licht hat die Nacht weggebrannt
	if (l < 0.002) {
		return -EDGE;
	}
	vec2 w = texture(noise_tex, p * 0.02 + TIME * 0.0006).rg - 0.5;
	float n = (texture(noise_tex, p * 0.031 + w * 0.12).r - 0.5) * 0.24 + (texture(noise_tex, p * 0.11 + w * 0.2).g - 0.5) * 0.05;
	return l + n * smoothstep(0.0, 0.10, l) * (1.0 - smoothstep(0.5, 0.85, l)) - EDGE;
}

vec3 ground_at(vec2 p) {
	vec2 d = p - ground_center;
	return textureLod(ground_map, vec2(dot(d, map_right) / ground_size.x + 0.5, 0.5 - dot(d, map_fwd) / ground_size.y), 0.0).rgb;
}

float pile(vec2 p) {              // was auf der Asche liegt oder in sie gedrückt ist
	vec3 g = ground_at(p);
	return g.g * 0.55 - g.r * 0.16;
}

float bed(vec2 p) {
	return textureLod(height_tex, (p - height_rect.xy) / height_rect.zw, 0.0).r * bed_depth;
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

	// ---- Fläche: Richtung aus der Tiefe, am Boden aus dem Höhenfeld der Asche
	vec2 bank = vec2(0.0);   // Bachböschung: weich aus der Höhenkarte statt kantig aus den Dreiecken
	if (w.y < 0.03) {
		const vec2 e = vec2(0.5, 0.0);
		bank = -vec2(bed(p + e) - bed(p - e), bed(p + e.yx) - bed(p - e.yx));
	}
	vec3 N;
	float leaves = 0.0;
	if (ground < 0.99) {
		vec3 r = world_at(SCREEN_UV + vec2(5.0 * px.x, 0.0), ip, iv) - w;
		vec3 l = w - world_at(SCREEN_UV - vec2(5.0 * px.x, 0.0), ip, iv);
		vec3 u = world_at(SCREEN_UV + vec2(0.0, 5.0 * px.y), ip, iv) - w;
		vec3 d = w - world_at(SCREEN_UV - vec2(0.0, 5.0 * px.y), ip, iv);
		N = normalize(cross(dot(r, r) < dot(l, l) ? r : l, dot(u, u) < dot(d, d) ? u : d));
		N *= dot(N, v_dir) > 0.0 ? -1.0 : 1.0;
		N = w.y < 0.0 ? normalize(vec3(-bank.x, 1.0, -bank.y)) : N;
#ifndef SPAR
		for (int i = 0; i < 8; i++) {   // Nadeln: viele Tiefensprünge ringsum
			float a = float(i) * 2.4;
			vec2 o = vec2(cos(a), sin(a)) * (2.0 + float(i)) * px;
			leaves += step(0.16, length(world_at(SCREEN_UV + o, ip, iv) - world_at(SCREEN_UV + o + 1.5 * px, ip, iv))) * 0.125;
		}
		leaves = smoothstep(0.02, 0.14, leaves);
#endif
	}
	vec3 ground_n = vec3(0.0, 1.0, 0.0);
	if (ground > 0.01) {
		const vec2 e = vec2(0.07, 0.0);
		vec2 s = (texture(dune_tex, p / 21.0).rg - 0.5) * 0.8 + bank + vec2(pile(p + e) - pile(p - e), pile(p + e.yx) - pile(p - e.yx)) / 0.14;
		ground_n = normalize(vec3(-s.x, 1.15, -s.y));
	}

	// ---- Wo liegt Asche?
	float drift = texture(ash_tex, p / 21.0).r;
	float grain = texture(ash_tex, p / 2.3).b;
	float bare = gm.r * mix(0.55, 1.2, smoothstep(0.3, 0.7, texture(noise_tex, p * 0.13).g));   // Wege: Asche unregelmäßig weggetreten
	float cover = mix(0.55, 1.0, smoothstep(0.08, 0.42, drift * 0.7 + grain * 0.3)) * (1.0 - bare * 0.92);
	float cap = 0.0;    // Ascheschicht auf den Dächern (Kennfarbe Blau, aschenhaus.gdshader)
	float fig = 0.0;    // Figur: keine Asche, dunkler als der Boden, damit sie sich abhebt
	float foot = 0.0;   // an Wänden hochgewehte Asche
	if (ground < 0.99) {
		if (w.y < 2.4) {
			for (int i = 0; i < figure_count; i++) {
				fig = max(fig, smoothstep(0.95, 0.75, length(p - figures[i].xy)));
			}
		}
		float rough = texture(ash_tex, (p + w.y) / 2.6).b - 0.5;
		float at_house = step(0.05, gm.g);
		cap = smoothstep(0.10, 0.30, src.b - max(src.r, src.g));
		foot = smoothstep(gm.g * 0.9 + 0.12, gm.g * 0.9 - 0.12, w.y + rough * 0.16) * at_house * (1.0 - ground) * (1.0 - fig);
		float up = smoothstep(0.12, 0.60, N.y + rough * 0.35) * (1.0 - leaves) * max(at_house, 1.0 - smoothstep(0.9, 1.4, w.y));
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
	float eL = burn(L, p);
	vec2 grad = vec2(burn(light_at(p + vec2(0.3, 0.0)), p + vec2(0.3, 0.0)), burn(light_at(p + vec2(0.0, 0.3)), p + vec2(0.0, 0.3)));
	grad = (grad - eL) / 0.3;
	float dist = eL / max(length(grad), 0.045);   // Meter bis zur Brandkante (innen +)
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
		fire += c * att * nl * nl * (kind > 2.5 && kind < 3.5 ? 0.85 : 1.9);
	}
	fire *= smoothstep(0.0, 0.45, L);
	float sky = pow(max(dot(N, SKY) * 0.72 + 0.28, 0.0), 1.4) * (1.0 - 0.78 * gm.b * ground);
	vec3 amb = mix(vec3(0.16, 0.19, 0.235) + vec3(0.54, 0.55, 0.55) * sky,
			(vec3(0.034, 0.050, 0.080) + vec3(0.085, 0.130, 0.205) * sky) * moon, night);
	amb += mix(vec3(0.15, 0.17, 0.195), vec3(0.020, 0.032, 0.055) * moon, night) * max(N.y, 0.0) * (1.0 - ground * 0.65);
	for (int i = 0; i < cold_count; i++) {   // Altar, Runen, Wegmarken, Segen
		amb += cold_col[i].rgb * cold[i].w * pow(1.0 - smoothstep(0.0, cold[i].z, length(p - cold[i].xy)), 2.0) * mix(0.15, 0.55, night);
	}
	float hot = smoothstep(0.32, 0.68, texture(noise_tex, p * 0.06 + TIME * 0.004).b);
	float pulse = 0.75 + 0.25 * sin(TIME * 1.3 + texture(noise_tex, p * 0.05).r * 12.0);
	vec2 to_edge = -grad / max(length(grad), 0.001) * sign(dist);
	float edge_l = exp(-abs(dist) / 0.55) * max(dot(N, normalize(vec3(to_edge.x, 0.55, to_edge.y))), 0.0) * (0.25 + hot) * pulse * night;
	float contact = 1.0 - 0.68 * smoothstep(0.08, 0.95, gm.g);    // dunkel am Fuß der Wände
	fire *= mix(1.0, contact, 0.45);
	amb *= mix(1.0, contact, 0.75 * max(ground, foot));
	vec3 lit = amb + (fire + vec3(1.0, 0.30, 0.10) * edge_l * 0.35) * mix(0.8, 1.0, night);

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
	float shade = mix(mix(0.55, 1.0, smoothstep(0.12, 0.8, ls / wide)), 1.0, smoothstep(0.0, 0.12, gm.r));   // echte Schatten (Bäume, Figuren) auf der Asche; auf Wegen nicht, sonst drückt deren Steinbild durch
	vec3 ash = mix(vec3(0.50, 0.485, 0.47), vec3(0.62, 0.61, 0.60), smoothstep(0.3, 0.8, texture(noise_tex, p * 0.03).r));
	ash *= (0.90 + 0.12 * grain) * mix(0.86, 1.04, drift) * (1.0 + 0.35 * cap);
	vec3 earth = vec3(0.150, 0.128, 0.112) * (0.75 + 0.5 * grain) * mix(1.0, clamp(ls / wide, 0.5, 1.6), 0.3);   // Weg, Acker: festgetretene Erde
	vec3 floor_c = mix(earth, ash, cover) * lit * mix(1.0, shade, ground);
	float ember = smoothstep(0.80, 0.93, (src.r - src.b) / max(src.r, 0.001)) * smoothstep(0.25, 0.6, src.r);   // Glut, nicht angeleuchtetes Holz
	float cold_glow = smoothstep(0.75, 0.9, (src.g - src.r) / max(src.g, 0.001)) * smoothstep(0.2, 0.5, src.g);   // Pilze, Kräuter, Maskenaugen leuchten kalt
	vec3 thing = mix(vec3(ls), src, 0.62) * mix(1.05, 1.0, night);
	thing = mix(thing, vec3(ls) * vec3(0.75, 0.72, 0.72), leaves * 0.8);
	thing = thing * mix(1.0, 0.9, night) + vec3(0.150, 0.138, 0.135) * mix(1.0, clamp(ls / near, 0.25, 2.2), 0.7) * lit * (1.0 - ember) * (1.0 - 0.8 * wet) + src * fire * 0.3;
	thing += vec3(0.034, 0.050, 0.078) * (0.25 + sky) * clamp(ls / near, 0.35, 1.8) * moon * night * step(0.05, gm.g) * (1.0 - fig) * (1.0 - ember);   // Mond auf Gebäuden: die Form bleibt lesbar
	thing *= 1.0 - 0.5 * fig * (1.0 - ember) * smoothstep(0.05, 0.6, max(fire.r, 1.0 - night));
	thing += ash * lit * leaves * smoothstep(0.02, 0.22, ls) * 0.30;
	thing = mix(thing, src * vec3(2.4, 1.7, 1.2), ember);
	thing = mix(thing, src * 1.3, cold_glow);
	// Schwelbrand: hier und da glimmt es noch in der Asche
	float smoulder = smoothstep(0.60, 0.78, textureLod(noise_tex, p * 0.037 + 0.41, 3.0).g) * ground * (1.0 - bare);
	float crack = smoulder > 0.0 ? smoothstep(0.60, 0.98, texture(ash_tex, p / 5.2 + 0.3).a) : 0.0;
	floor_c *= 1.0 - smoulder * (0.45 + 0.4 * crack);
	vec3 col = mix(thing, floor_c, mix(cover, 1.0, ground) * (1.0 - ember * (1.0 - ground)));

	// ---- Nacht: draußen kaltes Mondlicht, am Rand des Lichts frisst sich die Glut durch
	vec2 pa = p + v_dir.xz * ((1.4 - w.y) / min(v_dir.y, -0.01));   // Rauch hängt auf 1,4 m
	vec2 wr = texture(noise_tex, pa * 0.012 + vec2(TIME * 0.0012, -TIME * 0.0008)).rg - 0.5;
	float smoke = texture(noise_tex, pa * 0.022 + wr * 0.35 + vec2(TIME * 0.0022, TIME * 0.0012)).b * 0.7
			+ texture(noise_tex, pa * 0.06 + wr * 0.6 - vec2(TIME * 0.004, 0.0)).b * 0.3;
	smoke = smoothstep(0.30, 0.85, smoke);
	float La = light_at(pa);
	float inside = smoothstep(-0.25, 1.1, dist);
	if (night > 0.02) {
		vec3 dark = col * vec3(0.62, 0.78, 1.0) + vec3(0.010, 0.015, 0.026) * (0.35 + smoke * 1.6);
		dark *= mix(0.82, 2.2, fig);   // Figuren bleiben im Dunkeln lesbar
		dark = mix(dark, col, cold_glow);
		dark += vec3(0.05, 0.080, 0.13) * (1.0 - ground) * cover * sky * 0.6;
		dark *= 1.0 - siege * (0.12 + 0.10 * sin(TIME * 1.1 + smoke * 3.0));
		dark *= mix(vec3(1.0), vec3(1.9, 0.62, 0.45), boss_night);
		col = mix(col, mix(dark, col, inside), night);
		// Kruste, Glutsaum, heller Faden
		if (abs(dist) < 2.0) {
			float on = (ground + (1.0 - ground) * smoothstep(0.9, 0.1, w.y) * 0.25) * night;
			float dk = dist + (texture(ash_tex, p / 1.7).b - 0.5) * 0.10 + (texture(ash_tex, p / 3.1).a - 0.4) * 0.10;
			col *= 1.0 - smoothstep(0.75, 0.0, dk) * smoothstep(-0.12, 0.05, dk) * on * 0.6;
			float veins = smoothstep(0.62, 0.95, texture(ash_tex, p / 3.4).a) * exp(-max(dk, 0.0) / 0.32) * step(0.0, dk);
			float seam = exp(-pow(max(dk, 0.0) / 0.13, 1.2)) * smoothstep(-0.10, 0.02, dk);
			float s = (0.22 + 0.85 * hot * hot) * pulse * smoothstep(0.01, 0.10, L) * on;
			col += (vec3(1.0, 0.22, 0.04) * (seam * 0.17 + veins * 0.16) + vec3(1.0, 0.45, 0.16) * exp(-pow((dk - 0.012) / 0.028, 2.0)) * 0.10
					+ vec3(0.85, 0.17, 0.03) * exp(-abs(dk) / 0.38) * 0.04) * s;
		}
		col += vec3(0.75, 0.20, 0.07) * exp(-abs(eL) / 0.10) * smoothstep(0.02, 0.12, La) * (0.008 + 0.018 * smoke) * (0.3 + hot) * night;
		col += vec3(0.85, 0.32, 0.10) * La * La * smoke * 0.085 * night;
	}
	float ahead = dot(p - map_center, map_fwd);
	if (night < 0.98) {   // kalter Aschetag: Bodennebel in Schichten, fern heller
		float fog = clamp(smoothstep(-2.0, 16.0, ahead) * 0.55 + smoke * 0.22 * exp(-max(w.y, 0.0) / 1.6), 0.0, 0.8) * (1.0 - 0.6 * wet);
		col = mix(col, vec3(0.215, 0.235, 0.265), fog * (1.0 - night));
	}
	col = mix(col, src * vec3(2.6, 1.45, 0.9), ember * (1.0 - ground));
	col += (vec3(1.0, 0.24, 0.04) * crack * 0.85 + vec3(0.30, 0.05, 0.01) * 0.28) * smoulder
			* (0.55 + 0.45 * sin(TIME * 0.9 + texture(noise_tex, p * 0.09).r * 14.0)) * mix(0.8, 0.5, night);
	vec3 veil = mix(vec3(0.20, 0.215, 0.24), vec3(0.017, 0.026, 0.045) + vec3(0.165, 0.063, 0.019) * La, night);
	col = mix(col, veil, clamp((0.33 + smoke) * haze * exp(-max(w.y, 0.0) / 2.2) * mix(0.55, 1.0, smoothstep(-3.0, 15.0, ahead)), 0.0, 0.5) * (1.0 - ember));

	// Wahnsinns-Sicht (16.12., Max): im Dunkeln lila Umrisse von allem, was über dem Boden steht
	float mk = smoothstep(0.15, 0.75, madness) * mix(0.3, 1.0 - inside, night);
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
	col *= 1.12;
	ALBEDO = clamp((col * (2.51 * col + 0.03)) / (col * (2.43 * col + 0.59) + 0.14), 0.0, 1.0);   // Filmkurve
}
