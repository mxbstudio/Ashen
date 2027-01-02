// Pfützen der Gruft: gemeinsam für den Boden (gruft_boden) und das, was sich darin spiegelt (gruft_spiegel)
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_tex : filter_linear_mipmap, repeat_enable;   // Material Maker: RG Neigung, B Höhe, A Helligkeit
uniform float wet = 0.4;             // 0 = trocken
uniform vec4 drift = vec4(0.0);      // Mitte x, z · Halbmesser · Deckung: helle Asche liegt über Platten und Fugen

// n und n2 = Rauschen dort, high = Höhe des Steins, groove = Fuge; Wasser steht in Mulden und Fugen
float pool_at(float n, float n2, float high, float groove) {
	return smoothstep(0.0, 0.10, smoothstep(0.36, 0.60, n * 0.7 + n2 * 0.3) * (0.83 + 0.3 * wet) - high * 0.72 + groove * 0.3) * step(0.01, wet);
}

float ash_at(vec2 p, float n, float n2) {
	return drift.w > 0.0 ? smoothstep(1.0, 0.45, length(p - drift.xy) / drift.z + (n - 0.5) * 0.9 + (n2 - 0.5) * 0.3) * drift.w : 0.0;
}
