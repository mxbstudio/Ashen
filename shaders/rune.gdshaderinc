// Glutrunen: Steine aus Max' Bild und ihre glühenden Symbole. Bilder aus tools/runen/runen_backen.py.
#include "asche_fx.gdshaderinc"
uniform sampler2D kerbe : filter_linear_mipmap, repeat_disable;   // R glüht am Stein, G davon schon gemalt, B Füllrichtung
uniform float cell = 0.0;     // Platz in RuneData.ORDER
uniform float fill = 1.0;     // so weit ist die Rune mit Glut gefüllt
uniform float heat = 0.6;     // 0,6 ruhig, 1,3 wach, 2 weißglühend

vec2 feld(vec2 uv) {
	return (uv + vec2(mod(cell, 3.0), floor(cell / 3.0))) / vec2(3.0, 5.0);
}

// Glimmende Linie im Boden: s = Strich, enger, weiter Schein; h 0 kalt … 1 wach … 2 lodert, n = Rauschen (Glut zieht langsam hindurch).
vec3 zeichen_glut(vec3 s, float h, float n) {
	float k = h * mix(0.45, 1.25, smoothstep(0.25, 0.75, n));
	vec3 line = mix(vec3(0.20, 0.026, 0.006), vec3(0.92, 0.27, 0.06), smoothstep(0.1, 1.5, k)) + vec3(0.1, 0.35, 0.2) * smoothstep(1.5, 2.6, k);
	return s.r * line * min(k * 1.6, 1.0) + vec3(0.42, 0.065, 0.010) * s.g * k * 0.26 + vec3(0.30, 0.042, 0.007) * s.b * k * 0.10;
}

// Runenstein von vorn (rune_stein in der Welt, rune_bild im Menü): kalt sind die Adern verkohlt, mit fill glühen sie auf
uniform sampler2D stein : source_color, filter_linear_mipmap, repeat_disable;

vec3 vorderseite(vec2 uv, vec3 s, float t) {
	s *= vec3(0.62, 0.53, 0.47);
	vec3 k = texture(kerbe, uv).rgb;
	vec3 soft = textureLod(kerbe, uv, 3.0).rgb;   // weicher Hof um die Adern
	float n = texture(noise_tex, uv * 4.0 + vec2(t * 0.02, -t * 0.035)).r;
	float lit = smoothstep(-0.04, 0.04, fill * 1.08 - k.b - 0.04);
	float pulse = 0.75 + 0.5 * n;
	vec3 c = mix(s, vec3(dot(s, vec3(0.12, 0.1, 0.05))), k.g);
	vec3 hot = mix(glut(clamp(0.42 + 0.22 * heat + dot(s, vec3(0.35)), 0.0, 1.0)), s * vec3(2.0, 1.75, 1.4), k.g);
	c = mix(c, hot * (0.45 + 0.65 * heat) * pulse, clamp(k.r, 0.0, 1.0) * lit);
	return c + vec3(0.62, 0.115, 0.018) * soft.r * lit * heat * 0.35 * pulse;
}
