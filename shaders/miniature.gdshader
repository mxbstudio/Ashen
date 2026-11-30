// Miniatur-Look (Wunsch Max): Die Mitte (um den Helden) ist scharf, nach außen wird das Bild unscharf –
// wie bei einem Foto von einer Modelllandschaft (Tilt-Shift). Dazu etwas kräftigere Farben.
// Neu: Mit der Unschärfe wird es auch dunkel, und die Grenze wabert wie Rauch (bewegtes Rauschen).
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float inner = 0.22;      // bis zu diesem Abstand von der Mitte ist alles scharf (Anteil der Bildbreite)
uniform float outer = 0.55;      // ab hier volle Unschärfe
uniform float blur = 7.0;        // Unschärfe in Bildpunkten am Rand
uniform float darkness = 0.75;   // so dunkel wird der Rand (0 = gar nicht, 1 = schwarz)
uniform float wave = 1.0;        // wie stark die Grenze wabert (0 = ruhig)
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
	// wabernde Grenze: zwei Lagen Rauschen, die langsam treiben
	float n = vnoise(d * 6.0 + vec2(TIME * 0.35, -TIME * 0.25)) * 0.65
			+ vnoise(d * 14.0 - vec2(TIME * 0.5, TIME * 0.3)) * 0.35;    // 0 … 1
	float rw = r + (n - 0.5) * 0.12 * wave;
	float b = smoothstep(inner, outer, rw);
	// im Übergang flimmert das Bild leicht (wie Hitze oder Nebel)
	float band = b * (1.0 - b) * 4.0;
	uv += vec2(sin(TIME * 1.7 + d.y * 38.0), cos(TIME * 1.3 + d.x * 38.0)) * px * 2.5 * band * wave;
	vec3 col = texture(screen_tex, uv).rgb;
	if (b > 0.01) {
		float rad = b * blur;
		float lod = b * 1.5;
		vec3 sum = textureLod(screen_tex, uv, lod).rgb * 2.0;
		float w = 2.0;
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.785398 + 0.39;
			vec2 o = vec2(cos(a), sin(a)) * px * rad;
			sum += textureLod(screen_tex, uv + o, lod).rgb;
			sum += textureLod(screen_tex, uv + o * 0.5, lod).rgb;
			w += 2.0;
		}
		col = sum / w;
	}
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(l), col, saturation);
	col = (col - 0.5) * contrast + 0.5;
	// Dunkelheit folgt der Unschärfe, mit rauchigen Schlieren im Übergang
	float dk = clamp(smoothstep(inner + 0.04, outer + 0.1, rw) + (n - 0.5) * 0.35 * band * wave, 0.0, 1.0);
	col = mix(col, vec3(0.015, 0.012, 0.025), dk * darkness);
	COLOR = vec4(col, 1.0);
}
