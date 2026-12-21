// Gemeinsamer Teil der Basalt-Shader (basalt.gdshader: Mauer/Grate, beleuchtet; basalt_mond.gdshader: Wegmarken,
// unbeleuchtet über der Dunkelheit, mit MOON). Erklärung der Mesh-Daten in basalt.gdshader.

uniform sampler2D side_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D top_tex : source_color, filter_linear_mipmap, repeat_enable;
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
#ifdef MOON
uniform vec3 moon_dir = vec3(0.55, 0.6, -0.55);   // Mond kommt von Nordosten, schräg oben
uniform vec3 moon_col : source_color = vec3(0.55, 0.62, 0.8);
uniform vec3 accent_pos = vec3(0.0, -100.0, 0.0);  // eigener Schein der Wegmarke (Glut, Irrlicht …)
uniform vec3 accent_col : source_color = vec3(1.0, 0.45, 0.15);
varying vec3 wn;
#endif

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifdef MOON
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
#endif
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
	float e;
#ifdef MOON
	ALPHA = 1.0;
#endif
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
		c *= 1.0 - 0.8 * smoothstep(dark_from, dark_to, wpos.y);
		e = min(e, (cut_y - wpos.y) * 0.6);   // Tusche-Linie an der Schnittkante
		float ink = 1.0 - smoothstep(ink_m * 0.5, ink_m * 1.5, e);
#ifdef MOON
		// Mondsilhouette: Licht von moon_dir, kalte Kante zum Betrachter hin, Akzent-Schein nahe accent_pos
		vec3 vdir = normalize((INV_VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
		float lit = 0.3 + 0.9 * pow(max(dot(wn, normalize(moon_dir)), 0.0), 1.5) + pow(1.0 - abs(dot(wn, vdir)), 3.0) * 0.6;
		vec3 acc = accent_col * pow(1.0 - smoothstep(0.0, 5.0, length(wpos - accent_pos)), 2.0) * 1.35;
		c *= 2.0 * (moon_col * lit + acc);
#endif
		ALBEDO = mix(c, ink_color, ink * 0.92);
		ROUGHNESS = 0.95;
	}
}
