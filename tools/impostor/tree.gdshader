// Bäcker für tree_hd.gd: malt Rinde und Nadeln rein rechnerisch (keine Bilddateien). Eckpunkt-Werte siehe dort.
// mode 0 Farbe, 1 Normale (Kamera-Raum), 2 Tiefe zur Baumachse (R) und Glut (G). Der SubViewport speichert die Ausgabe unverändert.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform int mode = 0;
uniform float ref_z = 0.0;
uniform float ref_y = 0.0;               // Fuß im Kamera-Raum
uniform float depth_range = 4.0;
uniform vec3 leaf_low : source_color;    // Krone unten / oben, verdorrte Büschel unten / oben
uniform vec3 leaf_high : source_color;
uniform vec3 dry_low : source_color;
uniform vec3 dry_high : source_color;
uniform vec3 bark_dark : source_color;
uniform vec3 bark_mid : source_color;
uniform vec3 bark_warm : source_color;

varying flat float plates;
varying flat float ember;

float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 h2(vec2 p) { return vec2(h1(p), h1(p + 17.3)); }

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}

// Rindenplatten: gestrecktes Voronoi, rundum geschlossen (n Platten). x = Abstand zur Rille, y = Zufall je Platte
vec2 plate(vec2 uv, float n) {
	vec2 p = vec2(uv.x * n, uv.y / 0.75);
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

void vertex() { plates = UV2.x; ember = UV2.y; }

void fragment() {
	bool leaf = COLOR.a > 0.5;
	vec3 n = normalize(NORMAL);   // Büschel-Normale gilt für beide Halmseiten
	vec3 col;
	float glow = 0.0;
	if (leaf && COLOR.b > 0.5) {   // Bartflechte
		n = normalize(vec3(n.xy, abs(n.z) + 0.3));
		col = mix(leaf_low, vec3(0.42, 0.45, 0.4), 0.6) * COLOR.r;
	} else if (leaf) {
		n = normalize(vec3(n.xy, abs(n.z) + 0.15));   // zur Kamera gedreht: keine schwarzen Halme
		float dry = UV2.x;
		float up = smoothstep(0.2, 0.95, COLOR.g + (UV.x - 0.5) * 0.35);
		vec3 base = mix(mix(leaf_low, leaf_high, up), mix(dry_low, dry_high, clamp(up + UV.x * 0.4 - 0.2, 0.0, 1.0)), dry);
		// innen tief dunkel, Halmspitzen hell – daraus entsteht der gemalte Pinselstrich
		col = base * mix(0.3, 1.25, COLOR.r) * mix(0.55, 1.0, UV.y) * mix(0.55, 1.1, n.y * 0.5 + 0.5);
	} else {
		if (!FRONT_FACING) n = -n;
		vec2 pl = plate(UV, plates);
		float thin = step(plates, 3.5);
		float groove = mix(smoothstep(0.0, 0.09, pl.x) * 0.8 + 0.2, 1.0, thin * 0.7);
		float stroke = noise(vec2(UV.x * plates * 5.0, UV.y * 9.0)) * 0.6 + noise(vec2(UV.x * plates * 2.0, UV.y * 30.0)) * 0.4;
		col = mix(bark_mid, bark_warm, smoothstep(0.45, 0.95, pl.y + (stroke - 0.5) * 0.5));
		col = mix(col, bark_dark, smoothstep(0.55, 0.05, pl.y + (stroke - 0.5) * 0.4) * 0.6);
		col *= 0.75 + 0.5 * stroke;
		col += bark_warm * 0.18 * smoothstep(0.08, 0.14, pl.x) * smoothstep(0.26, 0.14, pl.x) * (1.0 - thin);   // helle Plattenkante
		col = mix(bark_dark * 0.5, col, groove);
		col = mix(col, bark_dark * (0.35 + 0.5 * stroke), COLOR.b);
		col *= mix(0.92, 1.0, smoothstep(0.0, 0.12, COLOR.g));   // Ruß am Fuß
		// Glut in den Rillen (abgebrochener Baum): unten am Stamm und an der Bruchstelle
		glow = ember * (1.0 - smoothstep(0.02, 0.12, pl.x)) * smoothstep(0.35, 0.7, noise(vec2(UV.x * 6.283, UV.y * 1.3)))
				* (1.0 - smoothstep(0.1, 0.3, COLOR.g) + smoothstep(0.45, 0.58, COLOR.g)) * (1.0 - thin);
		// Relief: Platten wölben sich aus den Rillen
		float hgt = smoothstep(0.0, 0.22, pl.x) * 0.022 * (1.0 - thin * 0.7) + stroke * 0.004;
		vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
		vec3 r1 = cross(dy, n), r2 = cross(n, dx);
		float det = dot(dx, r1);
		vec3 grad = sign(det) * (dFdx(hgt) * r1 + dFdy(hgt) * r2);
		n = normalize(max(abs(det), 1e-9) * n - grad);
	}
	col *= 0.85 + 0.75 * smoothstep(0.35, 0.95, dot(n, normalize(vec3(0.7, 0.6, 0.3))));   // gemalte Lichtkante rechts oben
	if (mode == 0) ALBEDO = col;
	else if (mode == 1) ALBEDO = n * 0.5 + 0.5;
	else {   // R ganze Stufen, B Rest dazwischen: zusammen fein genug für glatte Flächen, auch gemittelt und gefiltert
		float d = clamp((VERTEX.z - ref_z - (VERTEX.y - ref_y) * 0.70711) / depth_range * 0.5 + 0.5, 0.0, 1.0) * 254.0;
		ALBEDO = vec3(floor(d) / 255.0, glow, fract(d));
	}
}
