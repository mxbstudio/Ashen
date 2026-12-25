// Rundholz mit der Rinde der Kiefern (abgehackte Stücke ImpactFx.log_piece, Gerüste Holzbau.pole): Zylinder, Rinde aus dem
// Streifen des entasteten Stamms im Baum-Atlas (letzte Spalte). Schnittflächen: helles Holz mit Jahresringen.
shader_type spatial;

uniform sampler2D col_tex : source_color, filter_linear_mipmap;
uniform vec4 strip;        // Mitte u, halbe Breite u, v am dicken Ende, v am dünnen Ende

void fragment() {
	if (UV.y > 0.501) {    // Godots Zylinder: Mantel oben im UV-Bild, Deckel darunter
		float q = length(UV - (UV.x < 0.5 ? vec2(0.25, 0.75) : vec2(0.75, 0.75))) * 4.0;
		ALBEDO = mix(vec3(0.42, 0.33, 0.24), vec3(0.24, 0.18, 0.13), 0.6 * (0.5 + 0.5 * sin(q * 26.0)));
		ALBEDO *= 1.0 - 0.5 * smoothstep(0.85, 0.95, q);
	} else {
		float a = abs(fract(UV.x * 2.0) * 2.0 - 1.0) * 2.0 - 1.0;   // vorn und hinten dieselbe Rinde, ohne Naht
		ALBEDO = textureLod(col_tex, vec2(strip.x + strip.y * a * 0.8, mix(strip.w, strip.z, UV.y * 2.0)), 0.0).rgb;
	}
#ifdef TUSCHE
	ALBEDO *= vec3(0.34, 0.33, 0.36);     // Ashen V2: so dunkel wie die gemalten Stämme
#endif
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
