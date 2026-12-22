// Festwinkel-Impostor (22.12., Video „Octahedral Impostor“): ein Viereck zur festen Spielkamera statt eines Modells.
// Bild aus dem Atlas (tools/impostor/bake.gd): Zeile = Modell (row), Spalte = Drehung der Instanz (views Schritte).
// Normale aus dem Normalenbild -> Laternen/Mond beleuchten mit Relief; Tiefe aus dem Tiefenbild -> Figuren
// verschwinden richtig hinter Stamm und Ästen. Funktioniert, weil die Kamera nie dreht (camera_rig.gd, orthogonal).
shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, depth_draw_opaque;

uniform sampler2D col_tex : source_color, filter_linear_mipmap;
uniform sampler2D nrm_tex : filter_linear_mipmap;
uniform sampler2D dep_tex : filter_linear;
uniform float views = 8.0;
uniform float rows = 1.0;
uniform float row = 0.0;
uniform vec4 rect = vec4(0.0);     // Viereck im Kamera-Raum: Mitte u, v, Breite, Höhe (Meter)
uniform float depth_range = 5.0;   // wie bake.gd DEPTH_RANGE

varying flat float view_i;
varying float scale_s;

void vertex() {
	vec3 xa = MODEL_MATRIX[0].xyz;
	scale_s = length(xa);
	float yaw = atan(-xa.z, xa.x);   // Drehung um y
	view_i = mod(round(yaw / (6.2831853 / views)), views);
	vec3 o = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	VERTEX = o + vec3(rect.x + (UV.x - 0.5) * rect.z, rect.y + (0.5 - UV.y) * rect.w, 0.0) * scale_s;
	NORMAL = vec3(0.0, 0.0, 1.0);
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 uv = (vec2(view_i, row) + UV) / vec2(views, rows);
	vec4 c = texture(col_tex, uv);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	NORMAL = normalize(texture(nrm_tex, uv).rgb * 2.0 - 1.0);
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	float d = (texture(dep_tex, uv).r * 2.0 - 1.0) * depth_range * scale_s;
	vec4 p = PROJECTION_MATRIX * vec4(VERTEX.xy, VERTEX.z + d, 1.0);
	DEPTH = p.z / p.w * 0.5 + 0.5;   // Compatibility: Tiefe 0…1
}
