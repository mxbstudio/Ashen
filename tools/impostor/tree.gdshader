// Bäcker für nadelbaum.gd: malt Rinde und Nadeln rein rechnerisch (keine Bilddateien). Eckpunkt-Werte siehe dort.
// mode 0 Farbe, 1 Normale (Kamera-Raum), 2 Tiefe zur Baumachse (R). Der SubViewport speichert die Ausgabe unverändert.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform int mode = 0;
uniform float ref_z = 0.0;
uniform float ref_y = 0.0;               // Fuß im Kamera-Raum
uniform float depth_range = 5.0;
uniform vec3 leaf_low : source_color;    // Krone unten / oben, verdorrte Büschel unten / oben
uniform vec3 leaf_high : source_color;
uniform vec3 dry_low : source_color;
uniform vec3 dry_high : source_color;
uniform vec3 lichen : source_color;
uniform vec3 ash_col : source_color;
uniform vec3 moss : source_color;
uniform float ash = 0.5;                 // Ascheschicht auf den Ästen
uniform vec3 bark_dark : source_color;
uniform vec3 bark_mid : source_color;
uniform vec3 bark_warm : source_color;

varying flat float plates;
varying float high;
varying vec3 up_v;

float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 h2(vec2 p) { return vec2(h1(p), h1(p + 17.3)); }

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}

// Rindenplatten: gestrecktes Voronoi, rundum geschlossen (n Platten). x = Abstand zur Rille, y = Zufall je Platte
vec2 plate(vec2 uv, float n) {
	vec2 p = vec2(uv.x * n + uv.y * 0.5, uv.y / 1.1);
	p += (vec2(noise(vec2(uv.x * 6.283, uv.y * 9.0)), noise(vec2(uv.y * 6.0, 3.0))) - 0.5) * vec2(0.45, 0.2);
	vec2 c = floor(p);
	float d1 = 9.0, d2 = 9.0, id = 0.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) {
		vec2 g = c + vec2(float(x), float(y));
		vec2 w = vec2(mod(g.x, n), g.y);
		float d = length(g + 0.15 + 0.7 * h2(w) - p);
		if (d < d1) { d2 = d1; d1 = d; id = h1(w + 5.1); } else if (d < d2) d2 = d;
	}
	return vec2(d2 - d1, id);
}

void vertex() { plates = UV2.x; high = VERTEX.y; up_v = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz; }

void fragment() {
	if (high < 0.0) discard;   // was im Boden steckt
	bool leaf = COLOR.a > 0.5;
	vec3 n = normalize(NORMAL);   // Büschel-Normale gilt für beide Halmseiten
	vec3 col;
	float lit = COLOR.g;
	if (leaf && COLOR.b > 0.5) {   // Bartflechte
		n = normalize(vec3(n.xy, abs(n.z) + 0.3));
		col = lichen * COLOR.r * mix(0.45, 1.0, lit);
	} else if (leaf) {
		n = normalize(vec3(n.xy, abs(n.z) + 0.15));   // zur Kamera gedreht: keine schwarzen Nadeln
		vec3 base = mix(leaf_low, leaf_high, smoothstep(0.25, 0.8, lit) * 0.75 + UV.x * 0.25);
		base = mix(base, mix(dry_low, dry_high, UV.x), UV2.x);
		// Tiefe zwischen den Astlagen fast schwarz, Nadelspitzen hell
		col = base * mix(0.45, 1.3, COLOR.r) * mix(0.16, 1.35, smoothstep(0.08, 0.72, lit)) * (0.8 + 0.4 * UV.x);
		float dust = smoothstep(0.45, 0.85, UV.y) * smoothstep(0.35, 0.9, dot(n, up_v)) * smoothstep(0.3, 0.8, COLOR.r);
		col = mix(col, ash_col * (0.75 + 0.35 * COLOR.r), dust * ash);
	} else {
		if (!FRONT_FACING) n = -n;
		vec2 pl = plate(UV, plates);
		float thin = step(plates, 3.5);
		float groove = mix(smoothstep(0.0, 0.16, pl.x) * 0.75 + 0.25, 1.0, thin * 0.7);
		float stroke = noise(vec2(UV.x * plates * 5.0, UV.y * 9.0)) * 0.6 + noise(vec2(UV.x * plates * 2.0, UV.y * 30.0)) * 0.4;
		col = mix(bark_mid, bark_warm, smoothstep(0.45, 0.95, pl.y + (stroke - 0.5) * 0.5));
		col = mix(col, bark_dark, smoothstep(0.55, 0.05, pl.y + (stroke - 0.5) * 0.4) * 0.6);
		col *= 0.75 + 0.5 * stroke;
		col += bark_warm * 0.18 * smoothstep(0.08, 0.14, pl.x) * smoothstep(0.26, 0.14, pl.x) * (1.0 - thin);   // helle Plattenkante
		col = mix(bark_dark * 0.5, col, groove);
		col = mix(col, bark_dark * (0.35 + 0.5 * stroke), COLOR.b);
		float m = smoothstep(0.45, 0.75, noise(vec2(UV.x * 9.0, UV.y * 2.5)) * 0.6 + stroke * 0.25 + 0.35 * dot(n, up_v)) * smoothstep(4.5, 0.3, high) * (1.0 - thin);
		col = mix(col, moss * (0.6 + 0.8 * stroke), m * 0.55);   // Moos am Fuß
		col *= mix(0.18, 1.05, smoothstep(0.05, 0.75, lit));
		// Relief: Platten wölben sich aus den Rillen
		float hgt = smoothstep(0.0, 0.22, pl.x) * 0.022 * (1.0 - thin * 0.7) + stroke * 0.004;
		vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
		vec3 r1 = cross(dy, n), r2 = cross(n, dx);
		float det = dot(dx, r1);
		vec3 grad = sign(det) * (dFdx(hgt) * r1 + dFdy(hgt) * r2);
		n = normalize(max(abs(det), 1e-9) * n - grad);
	}
	col *= 0.8 + 0.8 * smoothstep(0.3, 0.95, dot(n, normalize(vec3(0.7, 0.6, 0.3))));   // gemalte Lichtkante rechts oben
	if (mode == 0) ALBEDO = col;
	else if (mode == 1) ALBEDO = n * 0.5 + 0.5;
	else {   // R ganze Stufen, B Rest dazwischen: zusammen fein genug für glatte Flächen, auch gemittelt und gefiltert
		float d = clamp((VERTEX.z - ref_z - (VERTEX.y - ref_y) * 0.70711) / depth_range * 0.5 + 0.5, 0.0, 1.0) * 254.0;
		ALBEDO = vec3(floor(d) / 255.0, 0.0, fract(d));
	}
}
