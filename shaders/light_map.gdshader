// Lichtkarte (15.12., FPS): rechnet die Lichtkreise samt Schatten nicht mehr für jeden Bildpunkt, sondern einmal je
// Punkt einer kleinen Karte des Bodens rund um das Bild (Config.light_map_m Meter je Punkt). Die Dunkelheits-Maske
// (darkness.gdshader) liest daraus nur noch einen Wert. Die Ränder sind ohnehin weich, deshalb sieht man keinen Unterschied.
// Ausgabe: R Licht (0 … 1, nach den Ranken), G Ranken, B Lichtart / 4, A 1 = ein Licht scheint hier (sonst nur Tagesschein).
shader_type canvas_item;
render_mode blend_disabled;

uniform vec2 map_center;          // Mitte der Karte (x, z)
uniform vec2 map_right;           // Kartenachsen am Boden (Einheitsvektoren): rechts im Bild …
uniform vec2 map_fwd;             // … und von der Kamera weg
uniform vec2 map_size;            // Breite, Tiefe in Metern
uniform vec4 lights[48];          // x, z, Radius, Art (0 Feuer, 1 Fackel, 2 Torfeuer, 3 Laterne, 4 Leuchtfeuer; +10 erlöschend)
uniform int light_count = 0;
uniform float night = 1.0;
uniform vec3 hero = vec3(0.0);
uniform float day_sight = 11.0;
uniform float day_glow = 1.0;
uniform float lamp_r = 0.0;
uniform float edge_noise = 1.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float look_tendrils = 1.0;
uniform float madness = 0.0;
// Schatten „Weg 2“ (16. Chat): Schattenwerfer als Kreise x, z, Halbmesser – je Licht ein Abschnitt (Anfang, Anzahl) in occ
const int MAX_OCC_PER_LIGHT = 16;
uniform vec4 occ[96];
uniform vec2 light_occ[48];
uniform vec2 lamp_occ = vec2(0.0);
uniform vec2 lamp_pos = vec2(0.0);
uniform float shadow_soft = 0.5;
// 16.12. (Max): langer, weicher Auslauf. 0 = kurzer Rand wie bis #423, 1 = Licht nimmt ab dem Kern ab (bis 1,45 × Radius), über 1 noch länger. Der Außenrand
// bleibt nah am echten Radius, weil Gegner dort erst sichtbar werden (Sicht-Regeln unverändert).
uniform float fade = 1.0;

// Helligkeit bei Abstand d von einem Licht mit Radius r: innen (Anteil von r) voll, außen 0, dazwischen weich.
float falloff(float d, float r, float inner, float outer) {
	return 1.0 - smoothstep(r * mix(inner, 0.0, fade), r * mix(outer, 1.45, fade), d);
}

// Wie viel vom Licht an l kommt bei p an? 1 = frei, 0 = ganz im Schatten.
float shade(vec2 p, vec2 l, vec2 range) {
	int start = int(range.x + 0.5);
	int cnt = int(range.y + 0.5);
	vec2 dv = p - l;
	float dd = max(dot(dv, dv), 0.0001);
	float s = 1.0;
	for (int j = 0; j < MAX_OCC_PER_LIGHT; j++) {
		if (j >= cnt) {
			break;
		}
		vec4 c = occ[start + j];
		float dpc = length(p - c.xy);
		if (dpc < c.z) {
			continue;   // im Werfer selbst (Stamm, Dach): nicht im eigenen Schatten
		}
		float t = clamp(dot(c.xy - l, dv) / dd, 0.0, 1.0);
		float perp = length(l + dv * t - c.xy);
		float w = shadow_soft * (0.2 * c.z + 0.07 * dpc) + 0.02;   // Halbschatten, nach hinten breiter
		s = min(s, smoothstep(c.z - w, c.z + w, perp));
	}
	return s;
}

void fragment() {
	vec2 p = map_center + map_right * (UV.x - 0.5) * map_size.x + map_fwd * (0.5 - UV.y) * map_size.y;
	float t = TIME;
	// Rand der Lichtkreise wabert mit denselben Schwaden wie der Rauch in der Maske
	vec2 warp = texture(noise_tex, p * 0.03 + vec2(t * 0.004, -t * 0.003)).rg - 0.5;
	vec2 q = p * 0.045 + warp * 0.8;
	float smoke = texture(noise_tex, q + vec2(t * 0.008, t * 0.005)).r * 0.62
			+ texture(noise_tex, q * 1.7 - vec2(t * 0.013, -t * 0.007)).g * 0.38;
	float dist_h = length(p - hero.xz);

	float lit = 0.0;
	int best = -1;   // das Licht, das hier am stärksten scheint (für Ranken und Farbe)
	for (int i = 0; i < 48; i++) {
		if (i >= light_count) {
			break;
		}
		vec4 l = lights[i];
		float fl = (l.w > 2.5 && l.w < 3.5) ? 0.3 : 1.0;   // Laternen flackern kaum
		float flick = 1.0 + fl * (0.025 * sin(t * 2.3 + float(i) * 1.7) + 0.012 * sin(t * 4.1 + float(i) * 3.1));
		float r = l.z * flick;
		float d = length(p - l.xy) + (smoke - 0.5) * edge_noise * min(r * 0.3, 1.8);
		float c = falloff(d, r, 0.65, 1.06);
		if (c > lit && light_occ[i].y > 0.5) {
			c *= shade(p, l.xy, light_occ[i]);
		}
		if (c > lit) {
			lit = c;
			best = i;
		}
	}
	if (lamp_r > 0.0) {
		float dl = dist_h + (smoke - 0.5) * edge_noise * min(lamp_r * 0.3, 1.8);
		float lamp_lit = min(falloff(dl, lamp_r, 0.5, 1.1) * 1.3, 1.0);   // 24.12.: der Kampf rund um den Helden ist nachts lesbar
		if (lamp_lit > 0.0 && lamp_occ.y > 0.5) {
			lamp_lit *= mix(0.45, 1.0, shade(p, lamp_pos, lamp_occ));   // 24.12.: im dichten Wald löschten die Stämme den ganzen Lichtkreis
		}
		if (lamp_lit > lit) {
			lit = lamp_lit;
			best = 48;
		}
	}
	// 30. Chat (Max): am Tag ist es um den Helden hell wie beim „Morgengrauen“. Färbt nicht (best bleibt).
	if (day_glow > 0.0 && night < 0.999) {
		float dd = dist_h + (smoke - 0.5) * edge_noise * 1.8;
		lit = max(lit, falloff(dd, day_sight, 0.6, 1.05) * (1.0 - night) * day_glow);
	}
	vec2 src = best == 48 ? lamp_pos : (best >= 0 ? lights[max(best, 0)].xy : p);
	float src_r = best == 48 ? lamp_r : (best >= 0 ? lights[max(best, 0)].z : 1.0);
	int kind = best == 48 ? 3 : (best >= 0 ? int(lights[max(best, 0)].w + 0.5) : 0);
	float dying = 0.0;   // Baustein 5: erlöschendes Licht wird von der Dunkelheit verschluckt
	if (kind >= 10) {
		kind -= 10;
		dying = 1.0;
	}
	// Ranken (19. Chat): am äußeren Rand des stärksten Lichts kriechen dunkle Finger nach innen, mit dem Wahnsinn gieriger.
	float light = lit;
	float tend = 0.0;
	if ((look_tendrils > 0.0 || dying > 0.0) && best >= 0 && lit > 0.0 && lit < 0.98) {
		vec2 rel = p - src;
		float ang = atan(rel.y, rel.x) * 0.159155;          // −0,5 … 0,5 Umdrehungen
		float rad = length(rel) / max(src_r, 0.5);          // 0 Mitte … 1 Rand
		float creep = 0.045 + 0.06 * madness;
		float rn = textureLod(noise_tex, vec2(ang * 3.0, rad * 1.1 + t * creep), 0.0).b;
		float rn2 = textureLod(noise_tex, vec2(ang * 5.0 + 0.37, rad * 1.7 + t * creep * 1.4), 0.0).b;
		float flare = kind == 3 ? 0.0 : max(0.0, sin(t * 1.3 + float(best) * 2.1) * sin(t * 2.9 + float(best)));
		float reach = mix((0.7 + 0.28 * madness) * (1.0 - 0.5 * flare), 1.05, dying);
		float finger = smoothstep(0.5 - 0.1 * madness - 0.3 * dying, 0.8, max(rn, rn2 * 0.92));
		float band = 1.0 - smoothstep(0.1, reach, lit);
		tend = finger * band * max(look_tendrils, dying) * (0.5 + 0.5 * night);
		light = lit * (1.0 - tend * 0.95);
	}
	COLOR = vec4(light, tend, float(kind) / 4.0, best >= 0 ? 1.0 : 0.0);
}
