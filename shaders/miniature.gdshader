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
uniform float saturation = 1.3;
uniform float contrast = 1.1;
// 60. Chat, Stufe 2 „Düster“: Farbe nur im Licht – Schatten kalt und entsättigt, Licht warm und farbig, tieferes
// Schwarz (S-Kurve), Ecken dunkler, feine Körnung. 0 = Bild wie vorher.
uniform float grade = 1.0;
uniform float grain = 1.0;
uniform float ash_world = 1.0;   // 15.12. (Max) Aschewelt: matte Farben werden grau, nur Glut, Blut und Magie bleiben farbig

// 15.12. (Max: diagonaler Flacker-Streifen am Handy): Zufall ohne sin() – sin() großer Zahlen (Bildpunkt × 311) rechnen
// Handy-Grafikchips ungenau, dann wird die Körnung entlang schräger Linien gleich und flackert als Streifen.
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 d = uv - vec2(0.5, 0.45);   // der Held steht etwas über der Bildmitte
	float r = abs(d.y);              // Tilt-Shift: nur der Abstand nach oben/unten zählt
	// wabernde Grenze: zwei Lagen Rauschen, die langsam treiben
	float n = vnoise(d * 6.0 + vec2(TIME * 0.35, -TIME * 0.25)) * 0.65
			+ vnoise(d * 14.0 - vec2(TIME * 0.5, TIME * 0.3)) * 0.35;    // 0 … 1
	float rw = r + (n - 0.5) * 0.12 * wave;
	float b = smoothstep(inner, inner + soft, rw);
	b = b * b * (2.0 - b);           // weich anlaufen, dann kräftig zunehmen
	// im Übergang flimmert das Bild leicht (wie Hitze oder Nebel)
	float band = b * (1.0 - b) * 4.0;
	uv += vec2(sin(TIME * 1.7 + d.y * 38.0), cos(TIME * 1.3 + d.x * 38.0)) * px * 2.5 * band * wave;
	vec3 col = texture(screen_tex, uv).rgb;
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
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	float lit = smoothstep(0.04, 0.42, l);                     // 0 = Schatten, 1 = im Licht
	col = mix(vec3(l), col, mix(saturation, mix(0.35, 1.2, lit), grade));
	if (ash_world > 0.0) {
		float sat = max(col.r, max(col.g, col.b)) - min(col.r, min(col.g, col.b));
		float keep = smoothstep(0.18, 0.42, sat) * smoothstep(0.12, 0.35, max(col.r, max(col.g, col.b)));
		col = mix(col, mix(vec3(l) * vec3(0.97, 0.98, 1.02), col, keep), ash_world);
	}
	col = (col - 0.5) * contrast + 0.5;
	col *= mix(vec3(1.0), mix(vec3(0.78, 0.86, 1.04), vec3(1.07, 0.98, 0.86), lit), grade);   // kalt … warm
	col = clamp(col, 0.0, 1.0);
	col = mix(col, col * col * (3.0 - 2.0 * col), 0.3 * grade);   // S-Kurve: Schwarz tiefer, Licht kräftiger
	float vig = smoothstep(0.45, 0.95, length(d * vec2(1.0, 1.25)));
	col *= 1.0 - vig * 0.4 * grade;
	col += (hash(FRAGCOORD.xy + fract(TIME * 7.3) * 113.0) - 0.5) * 0.045 * grain * grade;
	// Dunkelheit folgt der Unschärfe, mit rauchigen Schlieren im Übergang
	float side = smoothstep(0.3, 0.75, abs(d.x)) * 0.45;   // an den Seiten nur leicht dunkler
	float dk = clamp(max(smoothstep(inner + 0.08, inner + soft + 0.15, rw), side) + (n - 0.5) * 0.35 * band * wave, 0.0, 1.0);
	col = mix(col, vec3(0.015, 0.012, 0.025), dk * darkness);
	COLOR = vec4(col, 1.0);
}
