shader_type canvas_item;
// Palisade der Chronik: ein Pfahl je Nacht, so hoch, wie das Tor in dieser Nacht noch stand; Abgebranntes glüht an der Bruchkante.
uniform float low[64];     // Rest des Tors 0–1, < 0 = noch nicht erreicht
uniform float mark[64];    // 1 = Tor gefallen, 2 = Boss
uniform int count = 20;
uniform float ratio = 4.0; // Breite : Höhe
uniform float burn = 1.0;  // Einblenden: so weit ist der Lauf erzählt (0–1)

float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return n(p) * 0.5 + n(p * 2.1) * 0.27 + n(p * 4.3) * 0.15 + n(p * 9.1) * 0.08; }

void fragment() {
	float fx = UV.x * float(count);
	int i = int(clamp(floor(fx), 0.0, float(count - 1)));
	float s = float(i) * 7.31;
	float x = (fract(fx) - 0.5) * 2.0;           // −1 … 1 im Pfahl
	float y = (1.0 - UV.y) * 1.22 - 0.06;        // 0 = Boden, 1 = heiler Pfahl
	float w = ratio / float(count) * 0.5;        // halbe Breite in Höhen
	float px = x * w;
	float bend = (n(vec2(y * 1.6, s)) - 0.5) * w * 0.28;
	float edge = 0.80 + 0.07 * (n(vec2(y * 9.0, s + 3.0)) - 0.5);
	float q = (px + bend) / (w * edge);          // quer über den Pfahl
	bool open = low[i] < 0.0;                    // nie erreichte Nacht: nur ein Schatten
	float v = open ? 1.0 : low[i];
	float full = 0.93 + 0.09 * h(vec2(s, 1.0));
	float tip = full - abs(q) * w * 1.5;         // angespitzt
	float jag = (fbm(vec2(px * 22.0 + s, s)) - 0.5) * 0.17 + (n(vec2(px * 70.0, s)) - 0.5) * 0.05;
	float top = min(tip, max(v, 0.07) * full + jag * step(v, 0.985));
	float inside = step(abs(q), 1.0) * step(y, top) * smoothstep(-0.05, 0.03, y + 0.03 * fbm(vec2(fx * 6.0, 1.0)));
	inside *= step((float(i) + 0.0) / float(count), burn - 0.0001);
	// Holz: Rundung, Maserung, Risse; kaltes Licht von links oben
	float grain = fbm(vec2(px * 60.0 + s, y * 5.0));
	float crack = smoothstep(0.62, 0.72, n(vec2(px * 95.0 + s * 3.0, y * 3.2)));
	float nx = clamp(q, -1.0, 1.0);
	float lit = pow(clamp(dot(vec2(nx, sqrt(1.0 - nx * nx)), vec2(-0.78, 0.5)), 0.0, 1.0), 1.4);
	vec3 col = vec3(0.42, 0.46, 0.52) * lit * (0.35 + 0.9 * grain) * (1.0 - 0.75 * crack) + vec3(0.018, 0.02, 0.025);
	col *= 0.45 + 0.55 * smoothstep(0.0, 0.6, y);
	// Kohle und Glut an der Bruchkante
	float gone = clamp((1.0 - v) * 1.4, 0.0, 1.0);
	float d = (top - y);
	float hot = exp(-d * mix(38.0, 11.0, gone)) * step(v, 0.985);
	float coal = exp(-d * 5.0) * step(v, 0.985);
	col *= 1.0 - 0.85 * coal;
	float vein = smoothstep(0.50, 0.42, abs(fbm(vec2(px * 34.0 + s, y * 15.0)) - 0.5) * 9.0 + 0.32);
	vec3 ember = mix(vec3(0.75, 0.07, 0.01), vec3(1.0, 0.52, 0.14), hot * hot);
	if (mark[i] == 1.0) ember = mix(vec3(0.5, 0.01, 0.0), vec3(1.0, 0.13, 0.04), hot * hot);
	col += ember * (hot * 1.15 + coal * vein * 0.9) * (0.55 + 0.6 * grain);
	float a = inside;
	if (open) { col *= 0.16; }
	// Schein über der Bruchkante
	float gl = exp(-max(y - top, 0.0) * 9.0) * exp(-q * q * 0.9) * gone * step(float(i) / float(count), burn - 0.0001) * smoothstep(1.16, 0.9, y);
	vec3 glc = mark[i] == 1.0 ? vec3(0.9, 0.06, 0.02) : vec3(1.0, 0.32, 0.06);
	COLOR = vec4(mix(glc * 0.5, col, a), max(a, gl * 0.42));
}
