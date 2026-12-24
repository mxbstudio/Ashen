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
	return vec3(0.62, 0.115, 0.018) * (exp(-dist * 34.0) * 0.75 + exp(-dist * 11.0) * 0.17) * heat;
}
