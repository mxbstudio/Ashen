// The Gravecaller (31.12.): Max' Bild in Lagen mit echter Tiefe (tools/figur/gravecaller_lagen.py), weich bewegt aus Formeln.
// UV2.x = Lage (0 Gewand, 1 Kapuze, 2/3 Haende, 4 Kranz), UV2.y = wie frei der Stoff haengt, CUSTOM0 = linker Arm, rechter Arm, Fetzen, Holz.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
stencil_mode write, compare_always, 2;   // Figur, siehe Umriss.mark

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D form : filter_linear_mipmap_anisotropic, repeat_disable;   // rg = Neigung, b = Stickerei
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float t = 0.0;
uniform float call = 0.0;         // 1 = hebt die Haende und ruft
uniform float wind = 0.0;
uniform vec2 swing = vec2(0.0);   // Nachschwingen des Stoffs
uniform vec2 look = vec2(0.0);    // Kopf: drehen, nicken
uniform float fall = 0.0;         // 0 = steht, 1 = leeres Gewand
uniform float ash = 0.0;          // 1 = zu Asche zerfallen
uniform float fill = 0.0;         // geraubte Glut in der Stickerei
uniform float flash = 0.0;
uniform float glow = 0.42;         // so viel vom gemalten Licht bleibt auch im Dunkeln
varying float wood;
varying float height;
varying vec3 bent;
varying vec3 rest;                  // Ruhelage x, y und wie frei der Stoff haengt

vec2 turn(vec2 p, vec2 at, float a) {
	p -= at;
	return at + vec2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a));
}

vec3 move(vec3 p, float lay, float free, vec4 w) {
	float x = p.x;
	float h = p.y;
	float breath = sin(t * 1.15);
	float side = w.x > w.y ? -1.0 : 1.0;
	float arm = max(w.x, w.y);
	// Haende: Handflaechen oeffnen sich um das Handgelenk
	if (lay > 1.5 && lay < 3.5) {
		vec2 wrist = lay < 2.5 ? vec2(-0.155, 1.20) : vec2(0.235, 1.21);
		float a = (0.035 * sin(t * 1.15 - 0.9 + side) + 0.20 * call) * -side;
		p.xy = turn(p.xy, wrist, a);
		p.z += 0.05 * call;
	}
	// Arme: heben sich und gehen auseinander, die Aermel haengen schwer daran
	float near_hand = 1.0 - smoothstep(0.1, 0.42, abs(x - 0.03));
	p.y += arm * ((0.07 + 0.15 * near_hand) * call + 0.007 * sin(t * 1.15 - 0.5));
	p.x += side * arm * (0.12 * call + 0.05 * call * (1.0 - near_hand));
	p.z += arm * 0.06 * call;
	// Kopf und Kranz: um den Nacken
	if (lay > 0.5 && (lay < 1.5 || lay > 3.5)) {
		vec3 n = vec3(0.03, 1.52, 0.0);
		vec3 q = p - n;
		float k = smoothstep(-0.05, 0.18, q.y);          // der Kragen bleibt auf den Schultern liegen
		if (lay > 3.5) {
			q.xy = turn(q.xy, vec2(-0.021, 0.283), 0.10 * sin(t * 0.21) + 0.5 * call);
			q.xy = vec2(-0.021, 0.283) + (q.xy - vec2(-0.021, 0.283)) * (1.0 + 0.16 * call + 0.012 * sin(t * 1.15 - 0.4));
		}
		float ya = look.x * k;
		float ni = look.y * k;
		q.xz = vec2(q.x * cos(ya) + q.z * sin(ya), q.z * cos(ya) - q.x * sin(ya));
		q.yz = vec2(q.y * cos(ni) + q.z * sin(ni), q.z * cos(ni) - q.y * sin(ni));
		q.xy = turn(q.xy, vec2(0.0), 0.025 * sin(t * 0.43) * k);
		p = n + q;
	}
	// Atem und langsames Wiegen
	float chest = smoothstep(0.7, 1.45, h);
	p.y += 0.010 * breath * chest;
	p.z += 0.014 * breath * smoothstep(0.6, 1.2, h) * (1.0 - smoothstep(1.4, 1.8, h));
	p.x += (0.012 * sin(t * 0.57) + 0.006 * sin(t * 0.93 + 1.0)) * h;
	// Stoff: Wellen laufen von den Schultern zum Saum, ungleich schnell, damit sich nichts wiederholt
	float f = free * (1.0 + 0.5 * w.z);
	float d = 1.8 - h;
	float a1 = sin(d * 3.6 - t * 1.35 + x * 2.1);
	float a2 = sin(d * 6.1 - t * 2.05 - x * 4.3 + 1.7);
	float a3 = sin(d * 10.5 - t * 3.7 + x * 7.9 + 0.6);
	float g = 1.0 + 0.35 * sin(t * 0.31) * sin(t * 0.47 + 2.0);          // der Wind wird staerker und schwaecher
	p.x += f * g * ((0.016 + 0.020 * wind) * a1 + (0.007 + 0.016 * wind) * a2 + (0.002 + 0.008 * wind) * a3);
	p.z += f * g * ((0.022 + 0.030 * wind) * a2 + (0.010 + 0.020 * wind) * a1 + (0.003 + 0.012 * wind) * a3);
	p.x += f * swing.x * (0.35 + 0.65 * d);
	p.y += f * f * abs(swing.x) * 0.15 + f * swing.y * 0.5;
	p.x += x * f * 0.10 * wind * smoothstep(0.05, 0.35, h);              // beim Ruf blaeht sich das Gewand
	// Tod: Es traegt ihn nichts mehr. Alles faellt, unten staut sich der Stoff zu Falten, die Kapuze kommt zuletzt.
	if (fall > 0.0) {
		float late = lay > 0.5 ? 0.12 : 0.0;
		float s = clamp((fall - late) / (1.0 - late), 0.0, 1.0);
		float drop = 2.1 * s * s;
		float pile = 0.05 + 0.13 * h * (1.0 - 0.5 * abs(x)) + 0.035 * sin(x * 17.0 + h * 9.0) * smoothstep(0.1, 0.6, h);
		float y0 = p.y - drop * smoothstep(0.0, 0.5, h);
		float y1 = min(p.y, pile);
		float e = clamp(0.5 + (y0 - y1) / 0.24, 0.0, 1.0);
		float ny = mix(y1, y0, e) + 0.12 * e * (1.0 - e);
		float lay_down = (1.0 - e) * step(0.001, s);
		p.y = mix(p.y, ny, smoothstep(0.0, 0.06, s));
		p.x += (x * 0.45 + 0.07 * sin(h * 11.0 + x * 3.0)) * lay_down * s;
		p.z += (0.30 - 0.28 * h + 0.05 * sin(h * 13.0 + x * 5.0)) * lay_down * s;
		if (lay > 0.5 && lay < 1.5 || lay > 3.5) p.xy = turn(p.xy, vec2(0.0, p.y), 0.0);
	}
	return p;
}

void vertex() {
	vec3 p = VERTEX;
	float lay = UV2.x;
	vec3 q = move(p, lay, UV2.y, CUSTOM0);
	rest = vec3(p.xy, UV2.y * (1.0 + 0.5 * CUSTOM0.z));
	bent = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	height = q.y;
	q.z += 0.36 * (0.75 - q.y);          // nach hinten geneigt: Die Kamera sieht ihn wie auf dem Bild (um die Mitte, sonst hielte die Aschewelt den Kopf fuer Boden)
	VERTEX = q;
	wood = CUSTOM0.w;
}

void fragment() {
	vec4 c = texture(tex, UV);
	vec3 f = texture(form, UV).rgb;
	float n = texture(noise_tex, UV * 5.0).r * 0.75 + texture(noise_tex, UV * 17.0).g * 0.25;
	float gone = step(0.0001, ash) * (0.18 + 0.70 * ash) - n;
	ALPHA = c.a * step(gone, 0.0);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec2 s = f.rg * 2.0 - 1.0;
	vec3 tx = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	vec3 ty = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	// Neigung der laufenden Wellen: So wandert das Licht mit den Falten. Erst hier und nicht im Punktteil, sonst rechnen Tiefen- und
	// Farbdurchgang um ein Haar verschieden und der Stoff bekommt Loecher.
	float d = 1.8 - rest.y;
	float free = rest.z * (1.0 - fall);
	float c1 = cos(d * 3.6 - t * 1.35 + rest.x * 2.1) * (0.010 + 0.020 * wind);
	float c2 = cos(d * 6.1 - t * 2.05 - rest.x * 4.3 + 1.7) * (0.022 + 0.030 * wind);
	float c3 = cos(d * 10.5 - t * 3.7 + rest.x * 7.9 + 0.6) * (0.003 + 0.012 * wind);
	vec2 bow = 1.4 * free * vec2(2.1 * c1 - 4.3 * c2 + 7.9 * c3, -3.6 * c1 - 6.1 * c2 - 10.5 * c3);
	vec3 calm = mix(normalize(bent), normalize(ty * 0.35 + normalize(cross(tx, ty)) * 0.94), 0.65 * wood);   // Holz: ruhiges Licht
	NORMAL = normalize(calm - tx * bow.x - ty * bow.y + (tx * s.x + ty * s.y) * mix(1.1, 0.55, wood));
	vec3 col = mix(pow(c.rgb, vec3(1.22)) * vec3(0.97, 0.98, 1.03), c.rgb * 0.88, wood);   // Tuch fast schwarz, Maske und Haende bleich
	ALBEDO = mix(col, vec3(1.0, 0.8, 0.6), 0.4 * flash);
	ROUGHNESS = mix(0.92, 0.55, wood);
	SPECULAR = mix(0.25, 0.4, wood);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 em = col * (glow + 0.5 * edge) * vec3(0.92, 0.96, 1.02);
	float pulse = 0.75 + 0.25 * sin(t * 2.3 - height * 5.0);
	em += vec3(1.0, 0.27, 0.035) * f.b * (fill * pulse * 1.5 + 0.9 * call * smoothstep(0.02, 0.2, fill));   // geraubte Glut laeuft durch die Stickerei
	em += vec3(1.0, 0.35, 0.08) * smoothstep(-0.10, 0.0, gone) * step(0.001, ash) * 1.6;
	EMISSION = em * (1.0 - 0.75 * smoothstep(0.3, 1.0, fall)) + vec3(0.9, 0.35, 0.1) * flash * 0.25;
}
