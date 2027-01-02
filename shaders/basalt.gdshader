// Basaltsäulen (Look-Prototyp 36. Chat, große Mauer 37. Chat). Seiten aus behauenem, feuchtem Mauerstein (mauerstein), Köpfe rau
// (basalt_kopf), dunkle Tusche-Kanten an jeder Säulenkante. Mesh aus scripts/look/basalt.gd:
// UV.x = Meter um die Säule (+ Zufall), UV.y = Breite der Seitenfläche,
// UV2.x = Abstand zur Kante (Seite: Meter quer, Kopf: Meter zum Rand), UV2.y = 1 auf dem Kopf, sonst −Kopfhöhe,
// COLOR.g = Helligkeit der Säule.
// Große Mauer: oberhalb cut_y abgeschnitten (Held draußen), die Schnittfläche ist dunkel (Rückseiten);
// Loch um den Helden (hole_r), wo die Mauer ihn verdecken würde – gerastert, damit sie undurchsichtig bleibt.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D top_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float side_m = 3.4;     // so viele Meter breit ist die Seiten-Textur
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

uniform sampler2D stone_tex : filter_linear_mipmap, repeat_enable;   // Material Maker: RG Neigung, B Höhe, A Helligkeit

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (wpos.y > cut_y) {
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
	float drip = 0.0;
	float e;
	if (!FRONT_FACING) {
		ALBEDO = ink_color;   // Schnittfläche: man schaut ins Innere der Säulen
		ROUGHNESS = 1.0;
	} else {
		if (UV2.y > 0.5) {
			c = texture(top_tex, wpos.xz / top_m).rgb * 1.15;
			e = UV2.x;
		} else {
			vec4 q = texture(stone_tex, vec2(UV.x, -wpos.y) / side_m);
			vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
			vec2 bump = (q.rg - 0.5) * 2.0;
			NORMAL = normalize(NORMAL + (cross(up, NORMAL) * bump.x + up * bump.y) * 0.5);
			c = vec3(0.30, 0.31, 0.32) * (0.15 + 1.25 * q.a) * (1.0 + bump.y * 0.45 + bump.x * 0.25) * mix(0.25, 1.0, smoothstep(0.05, 0.25, q.b));
			drip = smoothstep(0.45, 0.75, texture(stone_tex, vec2(UV.x / 2.1, wpos.y / 19.0)).a + 0.25 - wpos.y * 0.03);   // Nässe läuft herab
			c *= 1.0 - 0.45 * drip;
			e = min(min(UV2.x, UV.y - UV2.x), (-UV2.y - wpos.y) * 0.6);
			c *= mix(0.55, 1.0, smoothstep(0.0, 6.0, wpos.y));   // unten dunkler (Geröll, Feuchte)
		}
		c *= tint * COLOR.g;
		c *= 1.0 - 0.8 * smoothstep(dark_from, dark_to, wpos.y);
		e = min(e, (cut_y - wpos.y) * 0.6);   // Tusche-Linie an der Schnittkante
		float ink = 1.0 - smoothstep(ink_m * 0.5, ink_m * 1.5, e);
		ALBEDO = mix(c, ink_color, ink * 0.92);
		ROUGHNESS = mix(0.95, 0.5, drip);
		SPECULAR = 0.4;
	}
}
