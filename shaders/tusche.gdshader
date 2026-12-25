// Ashen V2 (25.12., Max): das ganze Bild als Tuschezeichnung. Wie aschewelt.gdshader ein bildfüllendes Rechteck (darkness.gd,
// gleiche Werte): liest das fertige Bild und die Tiefe, zeichnet den Boden als Illustration (tools/look/tusche_boden.py), Linien an
// allen Kanten, kaltes Licht in flachen Tönen, Feuer und Laterne als roten Lichtteich und petrolfarbenen Dunst.
// Gerechnet wird in Bildschirmfarben (nicht linear), damit die Farben genau die der Vorlage sind.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
#ifdef SPAR
const int FIRES = 7;
#else
const int FIRES = 16;
#endif
uniform sampler2D boden_tex : repeat_enable, filter_linear_mipmap;      // 48 m
uniform sampler2D weg_tex : repeat_enable, filter_linear_mipmap;        // 12 m
uniform sampler2D stein_tex : repeat_enable, filter_linear_mipmap;      // 8 m, Alpha: Stein
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D light_map : filter_linear;    // light_map.gdshader
uniform vec2 map_center;
uniform vec2 map_right;
uniform vec2 map_fwd;
uniform vec2 map_size;
uniform sampler2D ground_map : filter_linear;   // ash_map.gd: R Spur/freie Erde, G Nähe von Wänden, B Schatten
uniform vec2 ground_center;
uniform vec2 ground_size;
uniform vec4 lights[48];          // x, z, Radius, Art (+10 = erlöschend); [0] = Laterne des Helden
uniform int light_count = 0;
uniform vec4 figures[24];
uniform int figure_count = 0;
uniform vec4 cold[8];             // kaltes Licht: x, z, Radius, Stärke
uniform vec4 cold_col[8];
uniform int cold_count = 0;
uniform vec3 hero;
uniform vec2 fire_at = vec2(0.0, 5.088);        // Feuerstelle: ringsum Pflaster
uniform float reach = 12.0;      // m vom Helden bis zum oberen Bildrand
uniform float night = 1.0;
uniform float moon = 1.0;
uniform float haze = 0.3;
uniform float madness = 0.0;
uniform float siege = 0.0;
uniform float boss_night = 0.0;
uniform float below = 0.0;        // 1 in der Gruft: Platten statt Waldboden, außerhalb des Lichts Finsternis

varying flat mat4 v_inv;

vec3 world_at(vec2 uv, float d) {
	vec4 v = v_inv * vec4(vec3(uv, d) * 2.0 - 1.0, 1.0);
	return v.xyz / v.w;
}

float dep(vec2 uv) {
	return textureLod(depth_tex, uv, 0.0).r;
}

float rausch(vec2 p, int ch) {
	return textureLod(noise_tex, p, 0.0)[ch];
}

float light_at(vec2 p) {
	vec2 d = p - map_center;
	return textureLod(light_map, vec2(dot(d, map_right) / map_size.x + 0.5, 0.5 - dot(d, map_fwd) / map_size.y), 0.0).r;
}

vec3 ground_at(vec2 p) {
	vec2 d = p - ground_center;
	return textureLod(ground_map, vec2(dot(d, map_right) / ground_size.x + 0.5, 0.5 - dot(d, map_fwd) / ground_size.y), 0.0).rgb;
}

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
	v_inv = INV_VIEW_MATRIX * INV_PROJECTION_MATRIX;
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float d0 = dep(SCREEN_UV);
	vec3 w = world_at(SCREEN_UV, d0);
	vec3 eye = normalize(world_at(SCREEN_UV, 0.9) - world_at(SCREEN_UV, 0.1));
	vec2 p = w.xz;
	vec2 g = vec2(dot(p, map_right), dot(p, map_fwd));    // Bildachsen am Boden, m
	vec3 src = texture(screen_tex, SCREEN_UV).rgb;
	float ground = smoothstep(0.10, 0.04, w.y) * smoothstep(-0.14, -0.06, w.y);
	float wet = smoothstep(-0.20, -0.42, w.y) * smoothstep(-1.2, -1.0, w.y);
	vec3 gm = ground_at(p) * (1.0 - below);

	// ---- Tusche: Die Tiefe im Bild ist auf jeder Fläche eine Ebene, jede Abweichung davon ist eine Kante. Die Feder zittert.
	float wob = rausch(g * 0.11 + w.y * 0.13, 0);
	float wob2 = rausch(g * 0.043 + 0.37 + w.y * 0.05, 1);
	float pen = max(VIEWPORT_SIZE.y, VIEWPORT_SIZE.x) / 1500.0 * (0.75 + 0.75 * wob);
	vec2 at = SCREEN_UV + (vec2(rausch(g * 0.17 + w.y * 0.2, 2), rausch(g * 0.17 + 0.5 + w.y * 0.2, 0)) - 0.5) * px * 2.0;
	vec3 far_p = world_at(SCREEN_UV, d0 + 0.0001);
	float per_m = 0.0001 / max(length(far_p - w), 0.00001);     // Tiefe je Meter an dieser Stelle
	float dc = dep(at);
	float kink = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 o = (i == 0 ? vec2(1.0, 0.0) : i == 1 ? vec2(0.0, 1.0) : i == 2 ? vec2(0.71, 0.71) : vec2(0.71, -0.71)) * px * pen;
		float a = dep(at + o);
		float b = dep(at - o);
		kink = max(kink, abs(a + b - 2.0 * dc) / per_m);
	}
	kink /= length(world_at(SCREEN_UV + vec2(px.x, 0.0), d0) - w) * pen;     // in Bildpunkten: gleich dick bei jedem Zoom
	float line = smoothstep(4.5, 9.0, kink) * (0.75 + 0.25 * wob2);
	line = max(line, smoothstep(1.5, 2.8, kink) * 0.62 * smoothstep(0.25, 0.55, wob2 + wob * 0.3));

	// ---- Fläche: Richtung aus der Tiefe
	vec3 N = vec3(0.0, 1.0, 0.0);
	if (ground < 0.99) {
		vec2 e = 2.0 * px;
		vec3 r = world_at(SCREEN_UV + vec2(e.x, 0.0), dep(SCREEN_UV + vec2(e.x, 0.0))) - w;
		vec3 l = w - world_at(SCREEN_UV - vec2(e.x, 0.0), dep(SCREEN_UV - vec2(e.x, 0.0)));
		vec3 u = world_at(SCREEN_UV + vec2(0.0, e.y), dep(SCREEN_UV + vec2(0.0, e.y))) - w;
		vec3 d = w - world_at(SCREEN_UV - vec2(0.0, e.y), dep(SCREEN_UV - vec2(0.0, e.y)));
		N = normalize(cross(dot(r, r) < dot(l, l) ? r : l, dot(u, u) < dot(d, d) ? u : d));
		N *= dot(N, eye) > 0.0 ? -1.0 : 1.0;
	}

	// ---- Stoffe
	float fig = 0.0;
	if (w.y < 2.6 && w.y > 0.05) {
		for (int i = 0; i < figure_count; i++) {
			fig = max(fig, smoothstep(1.0, 0.8, length(p - figures[i].xy)));
		}
	}
	float ember = smoothstep(0.55, 0.75, (src.r - src.b) / max(src.r, 0.001)) * smoothstep(0.55, 0.85, src.r - 0.4 * below);
	float cold_glow = smoothstep(0.55, 0.75, (src.g - src.r) / max(src.g, 0.001)) * smoothstep(0.35, 0.6, src.g);
	vec3 c = src;
	float shade = 1.0;
	if (below > 0.5) {   // Stein: nur die Helligkeit des Bilds zählt, in drei flachen Tönen
		float v = pow(dot(src, vec3(0.33)), 0.7) + (wob - 0.5) * 0.10;
		vec3 stone = mix(vec3(0.15, 0.225, 0.245), vec3(0.29, 0.40, 0.405), smoothstep(0.20, 0.24, v));
		stone = mix(stone, vec3(0.42, 0.54, 0.52), smoothstep(0.50, 0.54, v));
		c = mix(stone * (0.8 + 0.4 * v), src, fig);
	} else if (ground > 0.01) {
		// Zwei gegeneinander verschobene Lagen desselben Blatts, getrennt entlang einer gezeichneten Grenze: keine Wiederholung
		float side = rausch(g * 0.013, 1) + (wob - 0.5) * 0.06;
		vec3 a = texture(boden_tex, vec2(g.x, -g.y) / 48.0).rgb;
		vec3 b = texture(boden_tex, vec2(-g.x, -g.y) / 48.0 + vec2(0.37, 0.61)).rgb;
		vec3 f = mix(a, b, smoothstep(0.495, 0.505, side));
		float bare = gm.r + (wob - 0.5) * 0.35 + (rausch(g * 0.06, 2) - 0.5) * 0.3 + (rausch(g * 0.22, 0) - 0.5) * 0.5;   // ausgefranst, der Rand läuft nie gerade
		vec3 erde = texture(weg_tex, vec2(g.x, -g.y) / 12.0).rgb;
		f = mix(f, erde, 0.85 * smoothstep(0.26, 0.40, bare));
		f *= 1.0 - 0.55 * smoothstep(0.035, 0.012, abs(bare - 0.32)) * step(0.4, wob2);     // Linie am Wegrand
		float leaf = smoothstep(0.08, 0.16, src.r - src.b);      // Laub unter den Bäumen (nadelteppich.gdshader)
		f = mix(f, vec3(0.455, 0.240, 0.215) * (0.35 + 1.55 * dot(f, vec3(0.33))) * mix(0.86, 1.08, step(0.42, src.r)), leaf);
		float fire_d = length((p - fire_at));
		if (fire_d < 9.0) {
			vec4 st = texture(stein_tex, vec2(g.x, -g.y) / 8.0);
			float keep = smoothstep(4.0, 8.0, fire_d + (wob2 - 0.5) * 3.0);
			f = mix(f, st.rgb, step(keep * 1.05 + 0.04, st.a));
		}
		shade = 1.0 - 0.52 * smoothstep(0.15, 0.85, gm.b + (wob - 0.5) * 0.35);
		shade *= 1.0 - 0.45 * smoothstep(0.35, 0.75, gm.g + (wob - 0.5) * 0.2);     // dunkel am Fuß der Wände
		c = mix(c, f, ground);
		line *= 1.0 - 0.3 * ground;
	}
	c = mix(c, vec3(0.115, 0.175, 0.19) + 0.10 * step(0.63, rausch(vec2(g.x * 0.05, g.y * 0.02 + TIME * 0.02), 1)), wet);

	// ---- Alles in die Farben des Vorbilds: Dinge nachtblau bis moosgrau, nur rotes Laub behält seinen Ton
	float ly = dot(c, vec3(0.3, 0.55, 0.15));
	vec3 pal = mix(vec3(0.060, 0.075, 0.105), vec3(0.175, 0.245, 0.285), smoothstep(0.02, 0.28, ly));
	pal = mix(pal, vec3(0.33, 0.43, 0.42), smoothstep(0.25, 0.70, ly));
	float rost = smoothstep(0.05, 0.16, c.r - c.b);
	c = mix(c, pal, (1.0 - ground) * (1.0 - below) * mix(0.66, 0.2, rost));

	// ---- Licht
	float L = light_at(p);
	float fire = 0.0;
	for (int i = 0; i < FIRES; i++) {
		if (i >= light_count) {
			break;
		}
		vec4 q = lights[i];
		vec2 dv = q.xy - p;
		float dd = length(dv);
		float R = q.z * (i == 0 ? 2.6 : 1.35);
		if (dd > R) {
			continue;
		}
		float att = pow(1.0 - dd / R, 1.9);
		vec3 to = normalize(vec3(dv.x, 1.3 - min(w.y, 2.2), dv.y) + vec3(0.0, 0.35 + 0.10 * dd, 0.0));
		fire += att * mix(1.0, clamp(dot(N, to) * 0.95 + 0.22, 0.0, 1.0), 1.0 - ground) * (q.w > 2.5 && q.w < 3.5 && i > 0 ? 0.75 : 1.0);
	}
	fire *= smoothstep(0.02, 0.45, L + 0.35 * smoothstep(14.0, 4.0, length(p - hero.xz))) * mix(0.8, 1.0, night);
	float warm = min(fire * 1.4, 1.45) * mix(1.0, 0.8, 1.0 - shade);
	float steps = floor(warm * 5.0 + (wob - 0.5) * 0.9 + 0.5) / 5.0;     // flache Stufen, von Hand gezogen
	warm = max(mix(warm, steps, 0.35), 0.0);
	float open = mix(1.0, 0.66, night) * moon;
	vec3 sky = mix(vec3(0.335, 0.405, 0.475) * 1.05, vec3(0.90, 0.99, 1.0), shade) * open;
	for (int i = 0; i < cold_count; i++) {   // Altar, Runen, Wegmarken, Segen
		sky += cold_col[i].rgb * cold[i].w * pow(1.0 - smoothstep(0.0, cold[i].z, length(p - cold[i].xy)), 2.0) * mix(0.3, 0.8, night);
	}
	sky *= mix(vec3(1.0), vec3(1.25, 0.62, 0.60), boss_night);
	sky *= 1.0 - siege * 0.12;
	sky *= mix(1.0, 0.36 + 0.70 * L, below);
	// Außerhalb des Scheins fällt der Boden in kühles Moos, Laub glimmt nur in einzelnen Flecken
	float fleck = smoothstep(0.46, 0.56, rausch(g * 0.031, 0) + (wob - 0.5) * 0.12);
	float y = dot(c, vec3(0.3, 0.55, 0.15));
	c = mix(c, y * vec3(0.80, 1.07, 1.05), ground * (1.0 - below) * (1.0 - smoothstep(0.03, 0.3, warm)) * mix(0.9, 0.15, fleck));
	vec3 red = mix(vec3(1.10, 0.27, 0.23), vec3(2.05, 0.52, 0.375), smoothstep(0.10, 0.95, warm)) * warm;
	red = mix(red, vec3(2.25, 0.78, 0.50) * warm, smoothstep(1.0, 1.6, warm));
	vec3 lit = (c * vec3(0.62, 0.35, 0.35) + y * vec3(0.40, 0.62, 0.62) + 0.012) * red;
	lit *= 1.0 - 0.72 * fig * (1.0 - ground) * (1.0 - below);      // Figuren stehen dunkel vor dem roten Schein
	vec3 col = c * sky * (1.0 - 0.62 * min(warm, 1.0)) + lit;
	vec3 ink = mix(vec3(0.030, 0.044, 0.058), vec3(0.13, 0.020, 0.028), min(warm * 1.1, 1.0));
	float hot = dot(src, vec3(0.3, 0.55, 0.15));      // Feuer rot wie im Vorbild, nur der Kern hell
	col = mix(col, mix(vec3(0.62, 0.10, 0.085), vec3(1.0, 0.47, 0.31), smoothstep(0.25, 0.75, hot)), ember);
	col = mix(col, src * vec3(0.55, 0.72, 0.74), cold_glow);
	col = mix(col, ink, clamp(line, 0.0, 1.0) * (1.0 - ember * 0.75) * 0.92);

	// ---- Dunst: in der Ferne, in der Schlucht des Bachs und in treibenden Bänken
	float ahead = dot(p - hero.xz, map_fwd) + w.y * 0.35;
	float n = rausch(g * vec2(0.010, 0.016) + vec2(TIME * 0.0032, TIME * 0.0008), 2) * 0.6 + rausch(g * vec2(0.026, 0.044) + vec2(TIME * 0.006, w.y * 0.03), 0) * 0.4;
	float far = 1.0 - exp(-pow(max(ahead - 0.16 * reach, 0.0) / (0.50 * reach), 1.4) * (0.75 + 0.6 * n));
	float bank = smoothstep(0.55, 0.80, n) * smoothstep(3.2, 0.0, w.y) * 0.22 * smoothstep(4.0, 11.0, length(p - hero.xz));
	float m = (1.0 - (1.0 - far * 0.88) * (1.0 - bank)) * (1.0 - 0.5 * below);
	vec3 mist = mix(vec3(0.255, 0.392, 0.392), vec3(0.120, 0.205, 0.222), night) * mix(vec3(1.0), vec3(1.5, 0.55, 0.55), boss_night);
	mist *= 1.0 - 0.6 * below;
	mist = mix(mist, vec3(0.50, 0.16, 0.13), 0.6 * L * L * night);
	col = mix(col, mist, m * (1.0 - 0.6 * ember) * smoothstep(0.0, 0.3, haze));

	float past = max(abs(p.x) - 67.0, p.y - 77.0) * step(-12.0, p.y);     // hinter der Lagergrenze versinkt der Wald im Dunst
	col = mix(col, mist * (0.9 + 0.35 * n), smoothstep(0.0, 26.0, past) * 0.75 * (1.0 - below));

	// Wahnsinns-Sicht: im Dunkeln lila Umrisse von allem, was über dem Boden steht
	float mk = smoothstep(0.15, 0.75, madness) * mix(0.3, 1.0 - smoothstep(0.0, 0.4, L), night);
	if (mk > 0.02 && w.y > 0.2) {
		col = mix(col, vec3(0.62, 0.26, 1.0), max(line * mk, 0.06 * mk));
	}
	float top = max(col.r, max(col.g, col.b));
	if (top > 0.88) {
		col *= (0.88 + 0.12 * (1.0 - exp(-(top - 0.88) / 0.12))) / top;
	}
	vec2 q = (SCREEN_UV - 0.5) * vec2(1.0, 0.92);
	col *= 1.0 - smoothstep(0.34, 0.80, length(q)) * 0.42;
	col *= mix(vec3(1.0), vec3(0.42, 0.50, 0.62), smoothstep(0.30, 0.75, length(vec2(q.x, max(q.y, 0.0) * 1.1))) * smoothstep(-0.1, 0.4, q.y) * (1.0 - below));   // vordere Ecken nachtblau
	ALBEDO = max(col, 0.0);
}
