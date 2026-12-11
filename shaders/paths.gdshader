// Wege (17. Chat). Eine Fläche über dem ganzen Baugebiet, eine kleine Textur: rot = Kies (0/1), grün = Trampelpfad
// (0 … 1). 39. Chat: Pflaster gestrichen (Wege entstehen nur noch durch Laufen). Die weiche Abtastung + Schwelle rundet die Ecken der
// Rasterfelder ab, sodass verbundene Felder wie ein Weg aussehen. Beleuchtet wie der Boden (Dunkelheit wirkt).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_disabled;

uniform sampler2D map : filter_linear, repeat_disable;
uniform vec2 origin;
uniform vec2 extent;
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
	// Kies (23. Chat): feine helle und dunkle Körner auf grauem Grund
	vec2 gp = floor(wpos.xz * 9.0);
	float g1 = hash(gp);
	float g2 = noise(wpos.xz * 3.0);
	vec3 gravel = mix(vec3(0.27, 0.28, 0.27), vec3(0.44, 0.44, 0.42), g1) * (0.8 + 0.3 * g2);   // 38. Chat: kühler zum blaugrünen Gras
	vec3 dirt = vec3(0.17, 0.15, 0.13) * (0.85 + 0.3 * n);   // 38. Chat: dunkle Erde, hebt sich vom Ocker-Gras ab
	ALBEDO = mix(dirt, gravel, road);
	ALPHA = max(road, trample);   // 38. Chat: voll deckend, sonst geht der Pfad im Ocker-Gras unter
	EMISSION = ALBEDO * road * highlight * 0.9;
}
