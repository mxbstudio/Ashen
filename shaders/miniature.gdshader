// Miniatur-Look als Tilt-Shift-Optik (Wunsch Max, 1.12.): Ein waagerechter Streifen um den Helden ist scharf,
// nach oben und unten wird das Bild immer unschärfer – wie ein Foto von einer Modelllandschaft, das mit einem
// Tilt-Shift-Objektiv gemacht wurde. Dazu kräftigere Farben und etwas mehr Kontrast (wie bemalte Modelle).
// Der Rand wird dunkler (oben/unten mit der Unschärfe, an den Seiten nur leicht), und mit Wahnsinn wabert die Grenze.
shader_type canvas_item;

// 15.12. (FPS): ohne Miniatur wird eine Fassung mit „#define SHARP“ genutzt – dann baut Godot keine Mipmaps vom Bild
#ifdef SHARP
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
#else
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
#endif
uniform float inner = 0.1;       // halbe Höhe des scharfen Streifens (Anteil der Bildhöhe)
uniform float soft = 0.3;        // so weit (Bildhöhe) nimmt die Unschärfe oberhalb/unterhalb des Streifens zu
uniform float blur = 7.0;        // Unschärfe in Bildpunkten am Rand
uniform float darkness = 0.75;   // so dunkel wird der Rand (0 = gar nicht, 1 = schwarz)
uniform float wave = 1.0;        // wie stark die Grenze wabert (0 = ruhig)
// 60. Chat, Stufe 2 „Düster“: dunkle Ecken und feine Körnung, in der Gruft dazu Farbe nur im Licht, Schatten kalt und entsättigt
uniform float grade = 1.0;
uniform float grain = 1.0;
uniform float bloom = 1.0;       // Überstrahlen von Glut und Feuer (0 = aus)
uniform float gruft = 0.0;       // 1 = in der Gruft: düstere Farbabstufung (grade) und ganz dunkler Rand
uniform float coarse = 1.0;      // Bildpunkte je gezeichnetem Punkt der 3D-Welt (Battery Saver zeichnet sie gröber)
// 16.12. (Max) Wahnsinn kippt das Bild ins Negativ, verschmiert und doppelt – auch am Tag (0 … 1)
uniform float pull = 2.0;      // 16.12. (Max) Stufenaufstieg: Negativ außerhalb dieses Rands, zieht sich in den Helden (2 = aus)
uniform float madness = 0.0;

// 15.12. (Max: diagonaler Flacker-Streifen am Handy): Zufall ohne sin() – sin() großer Zahlen (Bildpunkt × 311) rechnen
// Handy-Grafikchips ungenau, dann wird die Körnung entlang schräger Linien gleich und flackert als Streifen.
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// 18.12. (Max: Rechtecke wandern übers Bild): Gradienten- statt Wert-Rauschen – Wert-Rauschen zeigt sein Gitter
// als Kästen, und die trieben mit der Zeit übers Bild (Negativ-Rand, Schlieren). 0 … 1, Mitte 0,5.
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float g00 = dot(sin(hash(i) * 6.2832 + vec2(1.5708, 0.0)), f);
	float g10 = dot(sin(hash(i + vec2(1.0, 0.0)) * 6.2832 + vec2(1.5708, 0.0)), f - vec2(1.0, 0.0));
	float g01 = dot(sin(hash(i + vec2(0.0, 1.0)) * 6.2832 + vec2(1.5708, 0.0)), f - vec2(0.0, 1.0));
	float g11 = dot(sin(hash(i + vec2(1.0, 1.0)) * 6.2832 + vec2(1.5708, 0.0)), f - vec2(1.0, 1.0));
	return 0.5 + mix(mix(g00, g10, u.x), mix(g01, g11, u.x), u.y);
}

// Kantenglättung (FXAA): läuft an der Kante entlang statt in alle Richtungen zu verwischen
vec3 smooth_at(vec2 uv, vec2 px) {
	const vec3 L = vec3(0.299, 0.587, 0.114);
	vec3 m = texture(screen_tex, uv).rgb;
	float nw = dot(texture(screen_tex, uv + vec2(-1.0, -1.0) * px).rgb, L);
	float ne = dot(texture(screen_tex, uv + vec2(1.0, -1.0) * px).rgb, L);
	float sw = dot(texture(screen_tex, uv + vec2(-1.0, 1.0) * px).rgb, L);
	float se = dot(texture(screen_tex, uv + vec2(1.0, 1.0) * px).rgb, L);
	float mm = dot(m, L);
	float lo = min(mm, min(min(nw, ne), min(sw, se)));
	float hi = max(mm, max(max(nw, ne), max(sw, se)));
	if (hi - lo < max(0.012, hi * 0.07)) return m;
	vec2 d = vec2(-((nw + ne) - (sw + se)), (nw + sw) - (ne + se));
	float r = max((nw + ne + sw + se) * 0.03, 0.002);
	d = clamp(d / (min(abs(d.x), abs(d.y)) + r), vec2(-8.0), vec2(8.0)) * px;
	vec3 a = 0.5 * (texture(screen_tex, uv - d / 6.0).rgb + texture(screen_tex, uv + d / 6.0).rgb);
	vec3 b = a * 0.5 + 0.25 * (texture(screen_tex, uv - d * 0.5).rgb + texture(screen_tex, uv + d * 0.5).rgb);
	float lb = dot(b, L);
	return lb < lo || lb > hi ? a : b;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 d = uv - vec2(0.5, 0.45);   // der Held steht etwas über der Bildmitte
	float r = abs(d.y);              // Tilt-Shift: nur der Abstand nach oben/unten zählt
	vec2 da = d * vec2(px.y / px.x, 1.0);   // seitengerecht: Rauschen ist rund statt hochkant gestreckt
	// wabernde Grenze: zwei Lagen Rauschen, die langsam treiben
	float n = vnoise(da * 6.0 + vec2(TIME * 0.35, -TIME * 0.25)) * 0.65
			+ vnoise(da * 14.0 - vec2(TIME * 0.5, TIME * 0.3)) * 0.35;    // 0 … 1
	float rw = r + (n - 0.5) * 0.12 * wave;
	float b = smoothstep(inner, inner + soft, rw);
	b = b * b * (2.0 - b);           // weich anlaufen, dann kräftig zunehmen
	// im Übergang flimmert das Bild leicht (wie Hitze oder Nebel)
	float band = b * (1.0 - b) * 4.0;
	uv += vec2(sin(TIME * 1.7 + d.y * 38.0), cos(TIME * 1.3 + d.x * 38.0)) * px * 2.5 * band * wave;
	vec3 col = smooth_at(uv, px * coarse);
#ifndef SHARP
	if (b > 0.01 && blur > 0.0) {
		// 15.12. (FPS): 9 statt 17 Proben, dafür eine Stufe gröbere Mipmap – sieht gleich weich aus
		float rad = b * blur * 0.75;
		float lod = b * 2.6;
		vec3 sum = textureLod(screen_tex, uv, lod).rgb;
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.785398 + 0.39;
			sum += textureLod(screen_tex, uv + vec2(cos(a), sin(a)) * px * rad, lod).rgb;
		}
		col = sum / 9.0;
	}
#endif
#ifndef SHARP
	// 24.12. (Max: alles weicher): ein weicher Filmschein über dem ganzen Bild
	vec3 veil = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785 + 0.3;
		vec2 o = vec2(cos(a), sin(a)) * px;
		veil += (textureLod(screen_tex, uv + o * 7.0, 2.5).rgb * 0.55 + textureLod(screen_tex, uv + o * 26.0, 4.5).rgb * 0.45) / 8.0;
	}
	col = mix(col, 1.0 - (1.0 - col) * (1.0 - veil * 0.55), mix(0.25, 0.55, gruft));
	// 24.12. Überstrahlen: nur Glut und Feuer bluten in die Umgebung (grobe Mipmaps des Bildes, drei Zugriffe)
	vec3 g1 = textureLod(screen_tex, uv, 3.0).rgb;
	vec3 g2 = textureLod(screen_tex, uv, 4.5).rgb;
	vec3 g3 = textureLod(screen_tex, uv, 6.0).rgb;
	vec3 gl = g1 * smoothstep(0.25, 0.7, g1.r - g1.b) * 0.35 + g2 * smoothstep(0.14, 0.5, g2.r - g2.b) * 0.4 + g3 * smoothstep(0.08, 0.35, g3.r - g3.b) * 0.4;
	col += gl * vec3(1.0, 0.62, 0.35) * bloom * (1.0 - col);
#endif
	if (gruft > 0.0) {   // über Tage bleiben die sanften Mitteltöne der Aschewelt
		// 22.12. Blut: tiefes Rot ist fast ohne Helligkeit und würde zu Schwarz entsättigt. Glut hat mehr Grün als Blau, Blut nicht.
		vec3 raw = col;
		float top = max(col.r, 0.001);
		float blood = smoothstep(0.50, 0.66, (col.r - max(col.g, col.b)) / top) * smoothstep(0.13, 0.06, (col.g - col.b) / top) * smoothstep(0.04, 0.12, col.r) * smoothstep(0.88, 0.72, col.r);
		float l = dot(col, vec3(0.299, 0.587, 0.114));
		float lit = smoothstep(0.04, 0.42, l);                     // 0 = Schatten, 1 = im Licht
		col = mix(vec3(l), col, mix(1.3, mix(0.35, 1.2, lit), grade));
		// matte Farben werden grau, nur Glut, Blut und Magie bleiben farbig
		float high = max(col.r, max(col.g, col.b));
		float keep = smoothstep(0.18, 0.42, high - min(col.r, min(col.g, col.b))) * smoothstep(0.12, 0.35, high);
		col = mix(vec3(l) * vec3(0.90, 1.0, 1.01), col, keep);
		col = (col - 0.5) * 1.1 + 0.5;
		col *= mix(vec3(1.0), mix(vec3(0.72, 0.94, 0.97), vec3(1.02, 1.0, 0.95), lit), grade);   // kalter Dunst … fahles Licht
		col = clamp(col, 0.0, 1.0);
		col = mix(col, col * col * (3.0 - 2.0 * col), 0.3 * grade);   // S-Kurve: Schwarz tiefer, Licht kräftiger
		col = mix(col, raw * vec3(0.95, 0.7, 0.7), blood);
	}
	float mk = smoothstep(0.2, 1.0, madness);
	if (mk > 0.0) {
		vec3 src = texture(screen_tex, uv).rgb;
		float purple = smoothstep(0.15, 0.35, src.b - src.g) * smoothstep(0.1, 0.3, src.r - src.g);   // lila Umrisse
		// Schlieren vom Helden weg und ein treibendes Doppelbild (wie mit dem Ring am Finger)
		vec2 dir = normalize(d + vec2(0.0001)) * px * 18.0 * mk;
		float wob = vnoise(da * 5.0 + TIME * 0.6);
		vec3 smear = vec3(0.0);
		float jit = hash(FRAGCOORD.xy);   // 18.12.: je Bildpunkt versetzt, sonst 4 harte Kopien (Namensbalken als Kästen)
		for (int i = 1; i <= 4; i++) {
			smear += texture(screen_tex, uv - dir * (float(i) - jit) * (0.6 + wob)).rgb;
		}
		vec3 ghost = texture(screen_tex, uv + vec2(sin(TIME * 0.9), cos(TIME * 0.7)) * px * 9.0 * mk).rgb;
		vec3 c = mix(col, smear * 0.25, 0.5 * mk) * (1.0 - 0.3 * mk) + ghost * 0.3 * mk;
		// Negativ: kriecht vom Bildrand zur Mitte (halbes Mischen wäre grauer Brei), die Grenze wabert
		float edge = length(d * vec2(1.0, 0.8)) + (vnoise(da * 7.0 + TIME * 0.3) - 0.5) * 0.12;
		float k = smoothstep(-0.04, 0.04, edge - mix(0.75, -0.1, mk));
		c = mix(c, vec3(1.0) - c, k);
		col = mix(col, c, 1.0 - purple * 0.8);   // lila Umrisse bleiben lila
	}
	if (pull < 1.5) {
		float e = length(da) + (vnoise(da * 9.0 + TIME * 2.0) - 0.5) * 0.04;
		col = mix(col, vec3(1.0) - col, smoothstep(-0.015, 0.015, e - pull));
		col += vec3(1.0) * (1.0 - smoothstep(0.0, 0.012, abs(e - pull)));   // feiner heller Rand
	}
	float vig = smoothstep(0.45, 0.95, length(d * vec2(1.0, 1.25)));
	col *= 1.0 - vig * 0.45 * grade;
	col += (hash(FRAGCOORD.xy + fract(TIME * 7.3) * 113.0) - 0.5) * 0.045 * grain * grade * mix(0.4, 1.0, gruft);
	// Dunkelheit folgt der Unschärfe, mit rauchigen Schlieren im Übergang
	float side = smoothstep(0.3, 0.75, abs(d.x)) * 0.45;   // an den Seiten nur leicht dunkler
	float dk = clamp(max(smoothstep(inner + 0.08, inner + soft + 0.15, rw), side) + (n - 0.5) * 0.35 * band * wave, 0.0, 1.0);
	col = mix(col, vec3(0.015, 0.012, 0.025), dk * darkness * mix(0.08, 1.0, gruft));
	COLOR = vec4(col, 1.0);
}
