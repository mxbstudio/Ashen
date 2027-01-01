// Nebel (1.1., Max): ziehende Schichten in 0,5, 1,6 und 3 m Höhe für die Aschewelt und die Gruft. Er öffnet sich um den
// Helden und um Gegner, die man sieht, damit sie vor dunklem Boden stehen; Bewohner stehen dunkel vor hellem Dunst.
// Braucht vorher noise_tex.
uniform vec4 figures[48];         // x, z, Höhe, Art: 1 Held, 2 Gegner (bis 2,9 = ungesehen, der Nebel bleibt zu), 3 Bewohner
uniform int figure_count = 0;
#ifdef SPAR
const int FOG_LAYERS = 2;
#else
const int FOG_LAYERS = 3;
#endif

// So weit öffnet die Figur i den Nebel (0…1), d = Abstand zu ihr am Boden
float fog_gap(int i, float d) {
	float k = figures[i].w;
	return smoothstep(2.4, 0.5, d) * (k < 1.5 ? 1.0 : clamp((2.9 - k) / 0.9, 0.0, 1.0));
}

// x Dichte, y 0…1 Schwade oder Lücke; w = Stelle in der Welt, ray = Blickrichtung
vec2 fog_at(vec3 w, vec3 ray) {
	vec2 swirl = texture(noise_tex, w.xz * 0.021 + TIME * 0.0015).rg - 0.5;
	vec2 f = vec2(0.0);
	for (int i = 0; i < FOG_LAYERS; i++) {
		float h = i == 0 ? 0.5 : (i == 1 ? 1.6 : 3.0);
		vec2 q = w.xz + ray.xz * (h - w.y) / min(ray.y, -0.01);
		float n = texture(noise_tex, q * vec2(0.020, 0.031) + swirl * 0.10 + vec2(TIME * 0.0075, TIME * 0.0030) + h).b;
#ifdef SPAR
		n = n * 0.65 + 0.21;
#else
		n = n * 0.65 + texture(noise_tex, q * vec2(0.060, 0.085) + swirl * 0.22 - vec2(TIME * 0.0060, -TIME * 0.0050)).b * 0.35;
#endif
		f.y += smoothstep(0.28, 0.66, n) / float(FOG_LAYERS);
		f.x += smoothstep(0.32, 0.62, n) * smoothstep(h + 0.5, h - 0.7, w.y) * (i == 0 ? 0.60 : 0.45);
	}
	f.x *= 3.0 / float(FOG_LAYERS);
	return f;
}
