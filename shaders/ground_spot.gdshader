// Weicher Bodenfleck (20. Chat, Max: „Vierecke im Boden“): statt harter Rechtecke ein Fleck mit ausfransendem Rand.
// Liegt unter der Dunkelheit (render_priority ganz unten) und wird wie der Boden beleuchtet.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_disabled;

uniform vec4 color : source_color = vec4(0.14, 0.14, 0.15, 1.0);
uniform float roundness = 1.0;   // 1 = rund/oval, 0 = Rechteck mit weichen Ecken
uniform float edge = 0.35;       // Breite des weichen Rands (Anteil)
uniform float seed = 0.0;

varying vec3 wpos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 d = abs(UV * 2.0 - 1.0);
	float r_round = length(d);
	float r_box = max(d.x, d.y);
	float r = mix(r_box, r_round, roundness);
	r += (noise(wpos.xz * 0.9 + seed) - 0.5) * 0.35;   // ausfransender Rand
	float a = 1.0 - smoothstep(1.0 - edge, 1.0, r);
	ALBEDO = color.rgb;
	ALPHA = a * color.a;
}
