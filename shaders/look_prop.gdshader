// Look-Prototyp: gemaltes Bild auf grobem Proxy, "Project from View" in Echtzeit.
// Das Bild wird entlang der (festen) Kamerarichtung auf den Proxy gelegt: aus Kamerasicht sieht man genau
// die Zeichnung, der Proxy liefert Tiefe (Verdeckung), Licht und Schatten.
shader_type spatial;
render_mode cull_disabled;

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
uniform bool mirrored = false;         // 40. Chat: gespiegeltes 3D-Modell – Flächen gelten als Rückseiten, Normale zurückdrehen
uniform float sat = 0.8;                // weniger satt als die KI-Bilder, passend zum Boden
uniform float foot_dark = 0.45;         // Fuß abdunkeln (Kontakt zum Boden) …
uniform float foot_h = 0.6;             // … bis zu dieser Höhe (m)
uniform float tufts = 0.16;             // Grasbüschel vor der Unterkante: unten ausgefranst bis zu dieser Höhe (m)               // -1 = Bild gespiegelt (39. Chat: Hütten-Tür nach links oder rechts)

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
	vec3 wp = rel + NODE_POSITION_WORLD;
	float tuft = fract(sin(dot(floor(wp.xz * 14.0), vec2(12.9898, 78.233))) * 43758.5453);
	if (rel.y < tufts * k * tuft * tuft) discard;
	vec3 col = mix(vec3(dot(c.rgb, vec3(0.3, 0.59, 0.11))), c.rgb, sat);
	ALBEDO = col * tint * mix(1.0 - foot_dark, 1.0, smoothstep(0.0, foot_h * k, rel.y));
	vec3 soft = normalize(cross(cam_right, cam_up) + vec3(0.0, 0.8, 0.0));   // zur Kamera und nach oben
	vec3 n = mirrored ? -NORMAL : NORMAL;
	NORMAL = normalize(mix(n, (VIEW_MATRIX * vec4(soft, 0.0)).xyz, flatten));
	ROUGHNESS = 1.0;
}
