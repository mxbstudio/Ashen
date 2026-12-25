// Wege (17. Chat). Eine Fläche über dem ganzen Baugebiet, eine kleine Textur: rot = Kies (0/1), grün = Trampelpfad
// (0 … 1). 39. Chat: Pflaster gestrichen (Wege entstehen nur noch durch Laufen); Max' Bilder: Trampelpfad = Erde mit
// Steinen (assets/look/pfad.png), Kies = ausgetretener Steinweg (assets/look/steinweg.png). Die weiche Abtastung + Schwelle rundet die Ecken der
// Rasterfelder ab, sodass verbundene Felder wie ein Weg aussehen. Beleuchtet wie der Boden (Dunkelheit wirkt).
shader_type spatial;
render_mode blend_mix, cull_back, specular_disabled;

uniform sampler2D map : filter_linear, repeat_disable;
uniform vec2 origin;
uniform vec2 extent;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float sink = 0.25;       // 16.12.: Weg liegt tiefer – Kante im Licht (Neigung in m je m Rand)
uniform float tile_m = 3.5;      // so viele Meter deckt ein Bild ab
uniform float highlight = 0.0;   // beim Bauen: Wege leuchten (über der Dunkelheit gezeichnet)
uniform vec4 zone = vec4(0.0);   // 60. Chat: Viertel der Gebäudeart beim Setzen (x0, z0, x1, z1), hell markiert

varying vec3 wpos;

// 16.12.: Rauschen aus dem Bild statt sin()-Zufall (der flackert auf Handy-Chips bei großen Weltkoordinaten, vgl. miniature)
float noise(vec2 p) {
	return texture(noise_tex, p / 6.0).r;
}

// Wegmaske 0 … 1 an einer Stelle (weich, ohne Rauschen) – für die Neigung der Wegkante
float mask(vec2 p) {
	vec4 m = texture(map, (p - origin) / extent);
	return max(smoothstep(0.25, 0.6, m.r), smoothstep(0.15, 0.85, m.g) * 0.7);
}

void vertex() {
#if defined(TUSCHE) && !defined(HIGHLIGHT)
	VERTEX = vec3(0.0);   // nichts zu sehen: malt tusche.gdshader aus der Aschekarte
#endif
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = (wpos.xz - origin) / extent;
	vec4 m = texture(map, uv);
	float n = noise(wpos.xz * 1.7);
	// 60. Chat (Max: Wege schöner): weicher Rand, Kies erdig statt blaugrau, dunklere Kante
	float road = smoothstep(0.25, 0.6, m.r + (n - 0.5) * 0.25);
	float trample = smoothstep(0.15, 0.85, m.g) * (0.5 + 0.5 * noise(wpos.xz * 0.8 + 7.0));
	// zwei gegeneinander gedrehte Lagen, damit sich das Bild nicht als Muster wiederholt
	vec2 a = wpos.xz / tile_m;
	vec2 b = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * wpos.xz / (tile_m * 1.3) + 0.41;
	float k = smoothstep(0.3, 0.7, noise(wpos.xz * 0.35));
	vec3 gravel = mix(texture(stone_tex, a).rgb, texture(stone_tex, b).rgb, k);
	vec3 dirt = mix(texture(dirt_tex, a + 0.27).rgb, texture(dirt_tex, b).rgb, k);
	gravel = mix(dirt, gravel, 0.2) * vec3(1.25, 1.1, 0.9);
	ALBEDO = mix(dirt, gravel, road) * mix(0.7, 1.0, smoothstep(0.3, 0.9, m.r + (n - 0.5) * 0.2));
	float lum = dot(ALBEDO, vec3(0.3, 0.59, 0.11));
	ALBEDO = mix(vec3(lum) * vec3(1.3, 1.08, 0.82), ALBEDO, 0.35);   // grüne/blaue Flecken der Bilder → Erdton
	// 16.12. (Max: Weg zu flach): ausgetretene Rinne – Kante neigt sich zur Mitte, dunkler Saum innen, kleiner Wall außen
	float e0 = 0.7;
	vec2 g = vec2(mask(wpos.xz + vec2(e0, 0.0)) - mask(wpos.xz - vec2(e0, 0.0)), mask(wpos.xz + vec2(0.0, e0)) - mask(wpos.xz - vec2(0.0, e0))) / (2.0 * e0);
	float mk = mask(wpos.xz);
	float lip = smoothstep(0.0, 0.25, mk) * (1.0 - smoothstep(0.25, 0.5, mk));   // Wall am Rand: Neigung umgekehrt
	vec3 wn = normalize(vec3(g.x * sink * 4.0 * (1.0 - 2.0 * lip), 1.0, g.y * sink * 4.0 * (1.0 - 2.0 * lip)));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ALBEDO *= 1.0 - 0.35 * smoothstep(0.3, 0.55, mk) * (1.0 - smoothstep(0.6, 0.95, mk));   // Schatten an der Innenkante
	ALPHA = max(road, trample);   // 38. Chat: voll deckend, sonst geht der Pfad im Ocker-Gras unter
	EMISSION = ALBEDO * road * highlight * 0.9;
#ifdef TUSCHE
	EMISSION = dot(ALBEDO, vec3(0.3, 0.59, 0.11)) * vec3(0.75, 0.95, 0.95) * road;   // V2: kaltes Grau, ohne das warme Licht
	ALBEDO = vec3(0.0);
#endif
	vec2 zi = min(wpos.xz - zone.xy, zone.zw - wpos.xz);
	float zk = (zone.z > zone.x) ? smoothstep(0.0, 1.5, min(zi.x, zi.y)) * highlight : 0.0;
	vec3 zc = vec3(1.0, 0.85, 0.5);
	ALBEDO = mix(ALBEDO, zc, zk * (1.0 - ALPHA) );
	EMISSION += zc * zk * 0.12;
	ALPHA = max(ALPHA, zk * 0.22);
#ifndef HIGHLIGHT
	ALPHA_SCISSOR_THRESHOLD = 0.35;   // 24.12.: undurchsichtig zeichnen, damit aschewelt.gdshader den Weg im Bild findet
#endif
}
