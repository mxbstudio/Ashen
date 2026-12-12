// Boden ums 3D-Gebäude (Max: „noch nicht smooth genug auf dem Boden“): der gemalte Boden aus dem Bild läuft weich
// und ausgefranst in den Foto-Boden aus, statt hart abgeschnitten zu enden; dazu ein weicher Kontaktschatten
// (Ersatz für Umgebungsverdeckung, die der Kompatibilitäts-Renderer im Web nicht hat).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled, shadows_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float width_m = 4.0;
uniform vec2 anchor = vec2(0.5, 0.75);
uniform vec3 cam_right;
uniform vec3 cam_up;
uniform float flip = 1.0;
uniform vec3 tint = vec3(0.85);
uniform float sat = 0.8;
uniform float soft = 2.5;           // Rand weich (Mip-Stufe der Bildmaske)
uniform float fray = 0.5;           // Rand ausgefranst (Rauschen)
uniform float edge = 0.2;           // ab diesem Wert der weichen Maske beginnt der gemalte Boden
uniform float blend_dim = 0.9;      // gemalter Boden dunkler/gedeckter, passend zur Foto-Erde
uniform vec2 foot_c;                // Grundfläche des Modells (Mitte, halbe Größe, lokal) …
uniform vec2 foot_h = vec2(2.0);
uniform float ao = 0.45;            // … und Kontaktschatten daran
uniform float ao_r = 1.0;           // so weit reicht er (m)

varying vec3 rel;
varying vec3 loc;

void vertex() {
	rel = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - NODE_POSITION_WORLD;
	loc = VERTEX;   // Viereck liegt mittig im Gebäude-Knoten: lokal = Modell-Koordinaten (auch gespiegelt)
}

void fragment() {
	vec3 wp = rel + NODE_POSITION_WORLD;
	float n = texture(noise_tex, wp.xz / 3.0).r;
	vec2 uv = vec2(flip * dot(rel, cam_right) / width_m, -dot(rel, cam_up) / width_m) + anchor;
	vec4 c = texture(tex, uv);
	float m = textureLod(tex, uv, soft).a;                    // weiche Bildmaske
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) { c.a = 0.0; m = 0.0; }
	float a = smoothstep(edge, edge + 0.4, m + (n - 0.5) * fray) * step(0.5, c.a);
	vec3 col = mix(vec3(dot(c.rgb, vec3(0.3, 0.59, 0.11))), c.rgb, sat) * tint * blend_dim;
	// Kontaktschatten: Abstand zum Rechteck der Grundfläche
	vec2 q = abs(loc.xz - foot_c) - foot_h;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	float sh = (1.0 - smoothstep(-0.3, ao_r, d + (n - 0.5) * 0.5)) * ao * (1.0 - a * 0.6);   // auf dem gemalten Boden schwächer (der hat eigene Schatten)
	// Ergebnis = (Boden · (1 − a) + Bild · a) · (1 − Schatten)
	float A = a + sh - a * sh;
	ALBEDO = col * a * (1.0 - sh) / max(A, 0.001);
	ALPHA = A;
	ROUGHNESS = 1.0;
}
