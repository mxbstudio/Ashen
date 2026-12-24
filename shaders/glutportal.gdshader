// Glutportal (24.12.): ein Riss in der Luft zwischen zwei Basaltklauen. Ein haarfeiner, weißglühender Saum, dahinter ein
// Schacht aus Rauch, der nach innen zieht, und weit hinten, unscharf wie durch Hitze, das eigene Lagerfeuer.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D home : source_color, filter_linear_mipmap, repeat_disable;
uniform float open = 1.0;      // 0 = zu, 0.3 = nur ein Haarriss, 1 = offen
uniform vec2 size = vec2(4.6, 5.8);

float fbm(vec2 p) {
	return texture(noise_tex, p).r * 0.62 + texture(noise_tex, p * 2.3 + 0.37).g * 0.38;
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.0, -1.0) * size;   // Meter, y nach oben
	float t = TIME;
	float grow = smoothstep(0.0, 0.45, open);
	float wide = smoothstep(0.3, 1.0, open);
	float half_h = 2.45 * grow;
	float y = p.y / max(half_h, 0.01);
	// Umriss: spitz zulaufende Linse, unten bauchiger, die Achse leicht gebrochen (Riss, kein Oval)
	float axis = (fbm(vec2(0.13, p.y * 0.075 + 3.1)) - 0.5) * 0.9 + (fbm(vec2(0.7, p.y * 0.21 - t * 0.012)) - 0.5) * 0.22;
	float lens = pow(max(1.0 - y * y, 0.0), 0.82) * (1.0 - 0.2 * y);
	float w = lens * mix(0.025, 1.16, wide);
	w += lens * wide * (fbm(vec2(sign(p.x - axis) * 0.31 + 0.2, p.y * 0.16 - t * 0.035)) - 0.5) * 0.42;
	float x = p.x - axis * (0.35 + 0.65 * wide);
	float d = (abs(x) - w) / sqrt(1.0 + 0.5 * y * y);   // < 0 innen, Meter
	d += step(1.0, abs(y)) * (abs(y) - 1.0) * half_h;
	float ends = smoothstep(1.0, 0.72, abs(y));

	// --- innen: Schacht aus Rauch, vier Tiefen, jede zieht langsamer nach innen
	float inside = smoothstep(0.02, -0.05, d);
	float depth = clamp(-d / 0.95, 0.0, 1.0);
	vec2 q = vec2(x, p.y * 0.62 + 0.28);
	float r = length(q);
	float a = atan(q.y, q.x) * 0.159155;
	float smoke = 0.0;
	for (int i = 0; i < 3; i++) {
		float f = float(i);
		float n = fbm(vec2(a * (2.0 + f) + f * 0.37 + t * 0.012 * (f - 1.0) + r * 0.16, 0.22 * log(r + 0.08) + t * (0.075 - f * 0.018) + f * 0.31));
		smoke += smoothstep(0.42, 0.78, n) * (0.55 - f * 0.12);
	}
	float hot_wall = exp(-depth * 4.2);          // die Schachtwand glüht am Rand nach
	vec3 core = vec3(0.012, 0.008, 0.007);
	core += vec3(0.62, 0.115, 0.016) * smoke * (hot_wall * 1.5 + 0.30);
	// das Lagerfeuer am Ende des Schachts
	vec2 shake = vec2(fbm(p * 0.22 + vec2(0.0, -t * 0.11)), fbm(p * 0.22 + vec2(0.5, -t * 0.09))) - 0.5;
	vec2 hv = vec2(0.5) + vec2(x, -(p.y + 0.45)) * 0.19 + shake * 0.07;
	float view = smoothstep(0.12, 0.72, depth + shake.x * 0.25) * wide;
	vec3 far = texture(home, hv).rgb;
	float lum = dot(far, vec3(0.3, 0.55, 0.15));
	core += mix(vec3(lum) * vec3(1.0, 0.5, 0.22), far, 0.45) * view * 0.85 * (1.0 - clamp(smoke, 0.0, 1.0) * 0.7);
	core += vec3(1.0, 0.42, 0.11) * exp(-dot(q, q) * 6.0) * 0.26 * wide * (0.9 + 0.1 * sin(t * 5.1) * sin(t * 3.3));

	// --- Saum: haarfeiner Kern, daneben abgelöste Fäden, die dem Rand folgen
	float jag = (fbm(vec2(p.y * 0.55 + sign(x) * 0.4, t * 0.10)) - 0.5) * 0.075;
	float beat = 0.45 + 0.75 * smoothstep(0.35, 0.7, fbm(vec2(sign(x) * 0.3, p.y * 0.12 + t * 0.16)));
	float hair = exp(-abs(d + jag) * 70.0) * beat;
	float vein = exp(-abs(d + jag) * 15.0) * 0.42 * beat;
	float strands = 0.0;
	for (int i = 1; i < 4; i++) {
		float f = float(i);
		float off = 0.07 * f + (fbm(vec2(p.y * (0.16 + 0.05 * f) + f * 0.23, t * 0.045 * f)) - 0.5) * 0.46;
		float on = smoothstep(0.48, 0.66, fbm(vec2(f * 0.41 + sign(x) * 0.17, p.y * 0.10 - t * 0.12)));
		strands += exp(-abs(d + off) * 58.0) * on * (0.75 - 0.15 * f);
	}
	// --- außen: Rauch, von innen angeleuchtet, löst sich in Fahnen ab
	float outer = max(d, 0.0);
	float wisp = fbm(vec2(p.x * 0.17 - sign(x) * d * 0.05, p.y * 0.12 - t * 0.055) + shake * 0.12);
	float halo = exp(-outer * 2.0) * (0.30 + 1.5 * smoothstep(0.45, 0.8, wisp)) * (1.0 - inside);

	vec3 c = core * inside;
	c += (vec3(1.0, 0.80, 0.52) * hair * 1.5 + vec3(1.0, 0.33, 0.06) * vein) * mix(0.6, 1.0, wide);
	c += vec3(1.0, 0.42, 0.10) * strands * wide * smoothstep(0.5, 0.0, d);
	c += vec3(0.46, 0.095, 0.014) * halo * (0.35 + 0.65 * wide);
	vec2 b = abs(UV - 0.5) * 2.0;
	float frame = smoothstep(1.0, 0.72, b.x) * smoothstep(1.0, 0.9, b.y);
	float on = smoothstep(0.0, 0.06, open) * frame * mix(ends, 1.0, 0.25 * step(abs(y), 1.0));
	ALBEDO = c * on;
	ALPHA = clamp(inside * 0.97 + halo * 0.18, 0.0, 1.0) * on;
}
