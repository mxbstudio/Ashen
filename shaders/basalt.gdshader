// Basaltsäulen (Look-Prototyp 36. Chat, große Mauer 37. Chat). Seiten mit Säulenrillen (basalt_seite), Köpfe rau
// (basalt_kopf), dunkle Tusche-Kanten an jeder Säulenkante. Mesh aus scripts/look/basalt.gd:
// UV.x = Meter um die Säule (+ Zufall), UV.y = Breite der Seitenfläche,
// UV2.x = Abstand zur Kante (Seite: Meter quer, Kopf: Meter zum Rand), UV2.y = 1 auf dem Kopf, sonst −Kopfhöhe,
// COLOR.g = Helligkeit der Säule, COLOR.r = 1: Kopf auf der Schnitthöhe (UV.x = eigentliche Höhe).
// Große Mauer: oberhalb cut_y abgeschnitten (Held draußen), die Schnittfläche ist dunkel (Rückseiten);
// Loch um den Helden (hole_r), wo die Mauer ihn verdecken würde – gerastert, damit sie undurchsichtig bleibt.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D side_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D top_tex : source_color, filter_linear_mipmap, repeat_enable;
#ifdef TUSCHE
uniform sampler2D striche_tex : repeat_enable, filter_linear_mipmap;
#endif
uniform float side_m = 4.5;     // so viele Meter breit ist die Seiten-Textur
uniform float top_m = 5.0;
uniform float ink_m = 0.07;     // Breite der Tusche-Kante in Metern
uniform vec3 ink_color : source_color = vec3(0.02, 0.03, 0.035);
uniform vec3 tint : source_color = vec3(0.8, 0.86, 0.9);
uniform float dark_from = 1000.0;   // ab dieser Höhe wird die Mauer nach oben dunkler …
uniform float dark_to = 2000.0;     // … bis hier auf 20 %
uniform float cut_y = 10000.0;      // darüber abgeschnitten
uniform vec3 hero_pos = vec3(0.0, -1000.0, 0.0);
uniform float hole_r = 0.0;         // Halbmesser des Lochs vor dem Helden (m, quer zur Blickrichtung)
uniform float hole_alpha = 0.45;    // so viel Mauer bleibt im Loch stehen (Raster)

const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

varying vec3 wpos;
varying flat float cut;

void vertex() {
	cut = cut_y;
#ifdef TUSCHE
	cut -= fract(COLOR.g * 37.0) * min(cut_y * 0.2, 1.2);     // jede Säule bricht etwas anders ab
	if (COLOR.r > 0.5) {
		VERTEX.y = cut < UV.x ? cut - 0.01 : -1.0;            // Kopf auf der Schnitthöhe (basalt.gd: cap)
	}
#endif
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (wpos.y > cut) {
		discard;
	}
	if (hole_r > 0.0) {
		// Blickrichtung (orthografisch) = Kamera-z; Abstand quer dazu und ob die Mauer vor dem Helden liegt
		vec3 view_dir = normalize((INV_VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
		vec3 d = wpos - (hero_pos + vec3(0.0, 1.0, 0.0));
		float along = dot(d, view_dir);
		float r = length(d - view_dir * along) / hole_r;
		if (along > 0.0 && r < 1.0) {
			ivec2 q = ivec2(FRAGCOORD.xy) % 4;
			float bayer = BAYER[q.x + q.y * 4] / 16.0;
			float keep = mix(hole_alpha, 1.0, smoothstep(0.7, 1.0, r));
			if (bayer >= keep) {
				discard;
			}
		}
	}
	vec3 c;
	float e;
	if (!FRONT_FACING) {
		ALBEDO = ink_color;   // Schnittfläche: man schaut ins Innere der Säulen
		ROUGHNESS = 1.0;
	} else {
		if (UV2.y > 0.5) {
			c = texture(top_tex, wpos.xz / top_m).rgb * 1.15;
			e = UV2.x;
		} else {
			c = texture(side_tex, vec2(UV.x / side_m, -wpos.y / (side_m * 2.0))).rgb;
			e = min(min(UV2.x, UV.y - UV2.x), (-UV2.y - wpos.y) * 0.6);
			c *= mix(0.55, 1.0, smoothstep(0.0, 6.0, wpos.y));   // unten dunkler (Geröll, Feuchte)
		}
		c *= tint * COLOR.g;
#ifdef TUSCHE
		vec2 q = UV2.y > 0.5 ? wpos.xz : vec2(UV.x, wpos.y);
		c = pow((UV2.y > 0.5 ? vec3(0.36, 0.45, 0.46) : vec3(0.255, 0.31, 0.36)) * COLOR.g, vec3(2.2)) * 1.9;
		c *= 1.0 - 0.7 * texture(striche_tex, q * 0.13).r;
#endif
		c *= 1.0 - 0.8 * smoothstep(dark_from, dark_to, wpos.y);
		e = COLOR.r > 0.5 ? e : min(e, (cut - wpos.y) * 0.6);   // Tusche-Linie an der Schnittkante
		float ink = 1.0 - smoothstep(ink_m * 0.5, ink_m * 1.5, e);
		ALBEDO = mix(c, ink_color, ink * 0.92);
		ROUGHNESS = 0.95;
	}
}
