// Held „Wächter“: gebackene Texturen (tools/figur/waechter_backen.py). orm = Verdeckung, Rauheit, Glut am Saum.
// Randlicht wie rim.gdshader, aber mit Relief und Verdeckung (als Überzug verwischte es die Falten).
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D farbe : source_color, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D orm : filter_linear_mipmap;
uniform float bright = 1.2;
uniform float strength = 0.0;     // Randlicht, siehe Lights.set_rim
uniform float ember = 1.6;        // wie stark der verbrannte Saum glimmt

void fragment() {
	vec3 m = texture(orm, UV).rgb;
	ALBEDO = texture(farbe, UV).rgb * bright * mix(0.45, 1.0, m.r);   // Falten auch im direkten Licht dunkler
	vec3 r = texture(relief, UV).rgb * 2.0 - 1.0;
	NORMAL = normalize(TANGENT * r.x + BINORMAL * r.y + NORMAL * r.z);
	AO = m.r;
	ROUGHNESS = m.g;
	SPECULAR = mix(0.4, 0.12, m.g);
	float puls = 0.7 + 0.3 * sin(TIME * 1.7 + UV.x * 40.0);
	EMISSION = vec3(1.0, 0.28, 0.05) * m.b * m.b * ember * puls;
	float rand = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5) * smoothstep(-0.15, 0.1, dot(NORMAL, VIEW));
	EMISSION += vec3(0.52, 0.69, 1.0) * rand * strength * 0.8 * m.r;
}
