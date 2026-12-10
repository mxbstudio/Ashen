// Look-Prototyp: Basaltsäulen. Seiten mit Säulenrillen (basalt_seite), Köpfe rau (basalt_kopf),
// dunkle Tusche-Kanten an jeder Säulenkante. Daten aus scripts/look/probe.gd:
// UV.x = Meter um die Säule (+ Zufall), UV.y = Breite der Seitenfläche,
// UV2.x = Abstand zur Kante (Seite: Meter quer, Kopf: Meter zum Rand), UV2.y = 1 auf dem Kopf,
// COLOR.r = Kopfhöhe / 32, COLOR.g = Helligkeit der Säule.
shader_type spatial;

uniform sampler2D side_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D top_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float side_m = 4.5;     // so viele Meter breit ist die Seiten-Textur
uniform float top_m = 5.0;
uniform float ink_m = 0.07;     // Breite der Tusche-Kante in Metern
uniform vec3 ink_color : source_color = vec3(0.02, 0.03, 0.035);
uniform vec3 tint : source_color = vec3(0.8, 0.86, 0.9);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c;
	float e;
	if (UV2.y > 0.5) {
		c = texture(top_tex, wpos.xz / top_m).rgb * 1.15;
		e = UV2.x;
	} else {
		c = texture(side_tex, vec2(UV.x / side_m, -wpos.y / (side_m * 2.0))).rgb;
		e = min(min(UV2.x, UV.y - UV2.x), (COLOR.r * 32.0 - wpos.y) * 0.6);
		c *= mix(0.55, 1.0, smoothstep(0.0, 6.0, wpos.y));   // unten dunkler (Geröll, Feuchte)
	}
	c *= tint * COLOR.g;
	float ink = 1.0 - smoothstep(ink_m * 0.5, ink_m * 1.5, e);
	ALBEDO = mix(c, ink_color, ink * 0.92);
	ROUGHNESS = 0.95;
}
