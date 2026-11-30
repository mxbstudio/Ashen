// Miniatur-Look (Wunsch Max): Die Mitte (um den Helden) ist scharf, dann wird das Bild unscharf (Tilt-Shift),
// außerhalb davon ist alles schwarz. Nur Lichter (Feuer, Fackeln, beleuchtete Stellen) leuchten im Schwarzen
// als verschwommene Flecken – je weiter weg, desto unschärfer; kommt man näher, werden sie scharf.
// Wahnsinn: die Grenze wabert wie Rauch und das Bild flimmert im Übergang (wave kommt vom Wahnsinn des Helden).
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float inner = 0.22;      // bis hier scharf (Abstand von der Mitte, Anteil der Bildbreite)
uniform float outer = 0.42;      // hier endet die Unschärfe – dahinter ist es schwarz
uniform float far = 0.8;         // so weit draußen sind Lichter am unschärfsten
uniform float blur = 7.0;        // Unschärfe in Bildpunkten am Übergang zum Schwarz
uniform float light_blur = 18.0; // Unschärfe weit entfernter Lichter
uniform float darkness = 1.0;    // 1 = außen schwarz, 0 = nur unscharf
uniform float light_from = 0.42; // ab dieser Helligkeit zählt etwas als Licht
uniform float wave = 0.0;        // Wabern (Wahnsinn), 0 = ruhig
uniform float saturation = 1.18;
uniform float contrast = 1.05;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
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
	vec2 d = uv - vec2(0.5, 0.45);
	d.y *= px.x / px.y;            // Abstand in Bildbreiten (rund, nicht oval)
	float r = length(d);
	if (wave > 0.001) {
		// Wahnsinn: die Grenze wabert (zwei Lagen Rauschen, die langsam treiben)
		float n = vnoise(d * 6.0 + vec2(TIME * 0.35, -TIME * 0.25)) * 0.65
				+ vnoise(d * 14.0 - vec2(TIME * 0.5, TIME * 0.3)) * 0.35;
		r += (n - 0.5) * 0.12 * wave;
	}
	float b = smoothstep(inner, outer, r);              // Unschärfe bis zum Schwarz
	float dk = smoothstep(outer - 0.07, outer + 0.05, r) * darkness;   // weicher Rand ins Schwarz
	float fl = smoothstep(outer, far, r);               // Lichter werden nach außen unschärfer
	if (wave > 0.001) {
		float band = b * (1.0 - b) * 4.0;
		uv += vec2(sin(TIME * 1.7 + d.y * 38.0), cos(TIME * 1.3 + d.x * 38.0)) * px * 2.5 * band * wave;
	}
	float rad = b * blur + fl * (light_blur - blur);
	vec3 col;
	if (rad < 0.3) {
		col = texture(screen_tex, uv).rgb;
	} else {
		float lod = rad * 0.18;
		vec3 sum = textureLod(screen_tex, uv, lod).rgb * 2.0;
		float w = 2.0;
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.785398 + 0.39;
			vec2 o = vec2(cos(a), sin(a)) * px * rad;
			sum += textureLod(screen_tex, uv + o, lod).rgb;
			sum += textureLod(screen_tex, uv + o * 0.5, lod).rgb;
			sum += textureLod(screen_tex, uv + vec2(-o.y, o.x) * 0.75, lod).rgb;
			w += 3.0;
		}
		col = sum / w;
	}
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(l), col, saturation);
	col = (col - 0.5) * contrast + 0.5;
	// außen schwarz – nur was hell genug ist (Lichter), bleibt als verschwommener Schein
	float lit = smoothstep(light_from, light_from + 0.35, l);
	vec3 outside = col * lit * 1.15;
	col = mix(col, outside, dk);
	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}
