// Glutrunen: Steine aus Max' Bild und ihre glühenden Symbole. Bilder aus tools/runen/runen_backen.py.
#include "asche_fx.gdshaderinc"
uniform sampler2D kerbe : filter_linear_mipmap, repeat_disable;   // R glüht am Stein, G davon schon gemalt, B Abstand zum Symbol (0,5 = Rand), A Schreibrichtung
uniform float cell = 0.0;     // Platz in RuneData.ORDER
uniform float fill = 1.0;     // so weit ist die Rune mit Glut gefüllt
uniform float heat = 0.6;     // 0,6 ruhig, 1,3 wach, 2 weißglühend

vec2 feld(vec2 uv) {
	return (uv + vec2(mod(cell, 3.0), floor(cell / 3.0))) / 3.0;
}

// Glut in einem Symbol. d = Abstand zum Rand nach innen (Anteil des Bildes), h 0 kalt … 1 heiß … 2 weißglühend,
// n = Rauschen (fließt). Schmale Striche glühen ganz, breite Flächen tragen abgekühlte Haut mit glühenden Adern.
vec3 lava(float d, float h, float n, vec2 uv) {
	float vein = smoothstep(0.20, 0.0, abs(texture(noise_tex, uv * 2.6 - vec2(0.0, TIME * 0.03)).r - 0.5) * 2.0);
	float skin = smoothstep(0.012, 0.045, d) * (1.0 - 0.75 * vein);
	return glut(clamp(0.36 + 0.27 * h * (0.75 + 0.5 * n) - 0.30 * skin, 0.0, 1.0)) * (0.85 + 0.35 * h);
}

// Schein der Glut um ein Symbol; dist = 0 am Rand, wächst nach außen (Anteil des Bildes)
vec3 schein(float dist, float h) {
	return vec3(0.62, 0.115, 0.018) * (exp(-dist * 34.0) * 0.75 + exp(-dist * 11.0) * 0.17) * h;
}

// Runenstein von vorn (rune_stein in der Welt, rune_bild im Menü): kalt sind die Adern verkohlt, mit fill glühen sie auf
uniform sampler2D stein : source_color, filter_linear_mipmap, repeat_disable;

vec3 vorderseite(vec2 uv, vec3 s, float t) {
	s *= vec3(0.62, 0.53, 0.47);
	vec4 k = texture(kerbe, uv);
	vec3 soft = textureLod(kerbe, uv, 3.0).rgb;   // weicher Hof um die Adern
	float n = texture(noise_tex, uv * 4.0 + vec2(t * 0.02, -t * 0.035)).r;
	float lit = smoothstep(-0.04, 0.04, fill * 1.08 - k.a - 0.04);
	float pulse = 0.75 + 0.5 * n;
	vec3 c = mix(s, vec3(dot(s, vec3(0.12, 0.1, 0.05))), k.g);
	vec3 hot = mix(glut(clamp(0.42 + 0.22 * heat + dot(s, vec3(0.35)), 0.0, 1.0)), s * vec3(2.0, 1.75, 1.4), k.g);
	c = mix(c, hot * (0.45 + 0.65 * heat) * pulse, clamp(k.r, 0.0, 1.0) * lit);
	return c + vec3(0.62, 0.115, 0.018) * soft.r * lit * heat * 0.35 * pulse;
}
