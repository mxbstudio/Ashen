// Wege (17. Chat). Eine Fläche über dem ganzen Baugebiet, eine kleine Textur: rot = Kies (0/1), grün = Trampelpfad
// (0 … 1). 39. Chat: Pflaster gestrichen (Wege entstehen nur noch durch Laufen); Max' Bilder: Trampelpfad = Erde mit
// Steinen (assets/look/pfad.png), Kies = ausgetretener Steinweg (assets/look/steinweg.png). Die weiche Abtastung + Schwelle rundet die Ecken der
// Rasterfelder ab, sodass verbundene Felder wie ein Weg aussehen. Beleuchtet wie der Boden (Dunkelheit wirkt).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_disabled;

uniform sampler2D map : filter_linear, repeat_disable;
uniform vec2 origin;
uniform vec2 extent;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float tile_m = 3.5;      // so viele Meter deckt ein Bild ab
uniform float highlight = 0.0;   // beim Bauen: Wege leuchten (über der Dunkelheit gezeichnet)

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
	vec2 uv = (wpos.xz - origin) / extent;
	vec4 m = texture(map, uv);
	float n = noise(wpos.xz * 1.7);
	float road = smoothstep(0.40, 0.55, m.r + (n - 0.5) * 0.14);
	float trample = smoothstep(0.15, 0.85, m.g) * (0.5 + 0.5 * noise(wpos.xz * 0.8 + 7.0));
	// zwei gegeneinander gedrehte Lagen, damit sich das Bild nicht als Muster wiederholt
	vec2 a = wpos.xz / tile_m;
	vec2 b = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * wpos.xz / (tile_m * 1.3) + 0.41;
	float k = smoothstep(0.3, 0.7, noise(wpos.xz * 0.35));
	vec3 gravel = mix(texture(stone_tex, a).rgb, texture(stone_tex, b).rgb, k);
	vec3 dirt = mix(texture(dirt_tex, a + 0.27).rgb, texture(dirt_tex, b).rgb, k);
	ALBEDO = mix(dirt, gravel, road);
	ALPHA = max(road, trample);   // 38. Chat: voll deckend, sonst geht der Pfad im Ocker-Gras unter
	EMISSION = ALBEDO * road * highlight * 0.9;
}
