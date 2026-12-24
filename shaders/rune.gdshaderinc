// Glutrunen (24.12.): gemeißelte Kerbe, in der Glut fließt. Bilder aus tools/runen/runen_backen.py.
#include "asche_fx.gdshaderinc"
uniform sampler2D kerbe : filter_linear_mipmap, repeat_disable;   // RG Normale, B Abstand (0,5 = Rand), A Schreibrichtung

// Farbe der Glut in einer Kerbe: in = 0 Rand … 1 tief, heat 0 kalt … 1 heiß … 2 weißglühend, n = Rauschen (fließt)
vec3 schmelze(float deep, float heat, float n) {
	float crust = smoothstep(0.34, 0.62, n + heat * 0.22);   // abgekühlte Haut treibt obenauf
	float h = smoothstep(0.0, 0.55, deep) * (0.40 + 0.34 * heat) * mix(0.62, 1.12, crust) + deep * 0.12 * heat;
	return glut(clamp(h, 0.0, 1.0)) * (0.9 + 0.55 * heat);
}

// Schein der Glut auf den Rand der Kerbe; dist = 0 am Rand, wächst nach außen (Anteil des Bildes)
vec3 schein(float dist, float heat) {
	return mix(vec3(0.62, 0.115, 0.018), vec3(0.34, 0.30, 0.22), pale) * (exp(-dist * 34.0) * 0.75 + exp(-dist * 11.0) * 0.17) * heat;
}

// Runenstein von vorn (rune_stein in der Welt, rune_bild im Menü)
uniform sampler2D stein : source_color, filter_linear_mipmap, repeat_disable;
uniform float cell = 0.0;     // Platz in RuneData.ORDER
uniform float fill = 1.0;     // so weit ist die Kerbe mit Glut gefüllt
uniform float heat = 0.6;
uniform float light = 1.0;

vec3 vorderseite(vec2 uv, vec4 s, vec4 k, float t) {
	vec3 c;
	vec3 n = vec3(k.rg * 2.0 - 1.0, 0.0);
	n.z = sqrt(max(1.0 - dot(n.xy, n.xy), 0.0));
	const vec3 key = vec3(-0.54, 0.63, 0.56);
	const vec3 rim = vec3(0.82, -0.12, 0.56);
	c = s.rgb * (vec3(1.0, 0.76, 0.52) * max(dot(n, key), 0.0) * 1.25 + vec3(0.36, 0.5, 0.9) * max(dot(n, rim), 0.0) * 0.75 + 0.10);
	c += vec3(1.0, 0.75, 0.5) * pow(max(dot(n, normalize(key + vec3(0, 0, 1))), 0.0), 26.0) * 0.035;
	c *= light;
	float lit = step(k.a, fill) * step(0.001, fill);
	float nz = texture(noise_tex, uv * 5.0 + vec2(t * 0.02, -t * 0.035)).r;
	float d = (k.b - 0.5) / 3.2;
	float front = exp(-abs(k.a - fill) * 26.0) * step(fill, 0.995) * step(0.001, fill);
	if (d > -0.004) {
		c = mix(c, schmelze(smoothstep(-0.004, 0.017, d), heat + front * 1.5, nz), max(lit, front));
	}
	float near = smoothstep(0.10, 0.0, k.a - fill) * step(0.001, fill);
	c += schein(max(-d, 0.0) * 1.0, heat * (0.75 + 0.5 * nz)) * near * (0.25 + 0.75 * max(n.z, 0.0));
	return c;
}
