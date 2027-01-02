// Gemeinsamer Teil von look_prop.gdshader (unter der Dunkelheit) und look_prop_mond.gdshader (Wegmarken, OVER:
// über der Dunkelheits-Maske, damit man sie nachts im Mondlicht sieht).

uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float width_m = 4.0;            // Bildbreite in Metern (in der Bildebene der Kamera)
uniform float aspect = 1.0;             // Bildhöhe / Bildbreite
uniform vec2 anchor = vec2(0.5, 0.75);  // Bildpunkt (0…1), der auf dem Ursprung des Proxys liegt
uniform vec3 cam_right = vec3(0.7071, 0.0, -0.7071);
uniform vec3 cam_up = vec3(-0.4082, 0.8165, -0.4082);
uniform float flatten = 0.6;            // 0 = Licht folgt den Proxy-Flächen, 1 = wie ein flaches Bild
uniform float lift = 0.0;              // Abstand Proxy-Mitte → Fuß
uniform vec3 tint = vec3(0.85);         // gemalte Farbe dämpfen/tönen, das Licht kommt aus Godot
uniform float flip = 1.0;
uniform float sat = 0.8;                // weniger satt als die KI-Bilder, passend zum Boden
uniform float foot_dark = 0.45;         // Fuß abdunkeln (Kontakt zum Boden) …
uniform float foot_h = 0.6;             // … bis zu dieser Höhe (m)
#ifdef OVER
uniform float gone = 0.0;               // Wegmarken: 1 = vom Rand der Welt verschluckt (unmaking.gd)
uniform float moon_lift = 0.0;          // Wegmarken: nachts schwach selbst hell (Mondsilhouette)
#endif
uniform float tufts = 0.16;             // Grasbüschel vor der Unterkante: unten ausgefranst bis zu dieser Höhe (m)               // -1 = Bild gespiegelt (39. Chat: Hütten-Tür nach links oder rechts)

// Abbauen (18.12., Max, Video „Make mining juicy“): Risse wachsen mit jedem Stein, glühen vor dem Zerbrechen,
// Schlag hellt kurz auf. Je Felsen eigene Werte (instance uniform), das Material teilen sich alle Felsen.
instance uniform float crack = 0.0;
instance uniform float crack_glow = 0.0;
instance uniform float hit_flash = 0.0;

vec2 hash2(vec2 p) {   // ohne sin() (Handy-Flackern, 15.12.)
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

varying vec3 rel;
varying float k;

void vertex() {
	k = length(MODEL_MATRIX[0].xyz);    // skalierte Node (Felsen schrumpft beim Abbau) → Bild schrumpft mit
	rel = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - NODE_POSITION_WORLD + vec3(0.0, lift * k, 0.0);
}

void fragment() {
	float w = width_m * k;
	vec2 uv = vec2(flip * dot(rel, cam_right) / w, -dot(rel, cam_up) / (w * aspect)) + anchor;
	vec4 c = texture(tex, uv);
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) c.a = 0.0;
	if (c.a < 0.5) discard;
#ifdef OVER
	if (hash2(floor(uv * vec2(110.0, 110.0 * aspect))).x < gone * 1.7 - uv.y * 0.7) discard;   // zerfällt von oben zu Asche
	ALPHA = 1.0;
#endif
	vec3 wp = rel + NODE_POSITION_WORLD;
	float tuft = fract(sin(dot(floor(wp.xz * 14.0), vec2(12.9898, 78.233))) * 43758.5453);
	if (rel.y < tufts * k * tuft * tuft) discard;
	vec3 col = mix(vec3(dot(c.rgb, vec3(0.3, 0.59, 0.11))), c.rgb, sat);
	vec3 hot = vec3(0.0);
	if (crack > 0.0) {   // Risse: Kanten eines Zellmusters im Bild, Zelle für Zelle mehr
		vec2 p = uv * 7.0;
		vec2 ip = floor(p);
		float d1 = 8.0;
		float d2 = 8.0;
		vec2 c1 = ip;
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 g = ip + vec2(float(x), float(y));
				float d = length(p - g - hash2(g));
				if (d < d1) { d2 = d1; d1 = d; c1 = g; } else if (d < d2) { d2 = d; }
			}
		}
		float on = step(hash2(c1 + 7.0).x, crack) * (1.0 - smoothstep(0.03, 0.09, d2 - d1));
		col = mix(col, vec3(0.03, 0.02, 0.02), on * 0.9);
		hot = vec3(1.0, 0.32, 0.06) * on * crack_glow * 2.5;
	}
	col += hit_flash * 0.45;
	ALBEDO = col * tint * mix(1.0 - foot_dark, 1.0, smoothstep(0.0, foot_h * k, rel.y));
	EMISSION = hot;
#ifdef OVER
	EMISSION += ALBEDO * moon_lift;
#endif
	vec3 soft = normalize(cross(cam_right, cam_up) + vec3(0.0, 0.8, 0.0));   // zur Kamera und nach oben
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(soft, 0.0)).xyz, flatten));
	ROUGHNESS = 1.0;
}
