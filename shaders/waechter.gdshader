// Held „Wächter“: gebackene Texturen (tools/figur/waechter_backen.py). orm = Verdeckung, Rauheit, Glut am Saum.
// Randlicht wie rim.gdshader, aber mit Relief und Verdeckung (als Überzug verwischte es die Falten).
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D farbe : source_color, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D orm : filter_linear_mipmap;
uniform float bright = 1.2;
uniform float strength = 0.0;     // Randlicht, siehe Lights.set_rim
uniform vec3 lamp = vec3(0.0);    // Laterne am Gürtel (Welt), scheint warm auf die Kutte (lantern.gd)
uniform float lamp_on = 0.0;
uniform float ember = 1.6;        // wie stark der verbrannte Saum glimmt

void fragment() {
	vec3 m = texture(orm, UV).rgb;
#ifdef TUSCHE
	vec3 tuch = texture(farbe, UV).rgb;
	ALBEDO = mix(vec3(dot(tuch, vec3(0.33))), tuch, 0.45) * 0.62 + 0.010;
#else
	ALBEDO = texture(farbe, UV).rgb * bright * mix(0.45, 1.0, m.r);   // Falten auch im direkten Licht dunkler
#endif
	vec3 r = texture(relief, UV).rgb * 2.0 - 1.0;
	NORMAL = normalize(TANGENT * r.x + BINORMAL * r.y + NORMAL * r.z);
	AO = m.r;
	ROUGHNESS = m.g;
	SPECULAR = mix(0.4, 0.12, m.g);
	float puls = 0.7 + 0.3 * sin(TIME * 1.7 + UV.x * 40.0);
	EMISSION = vec3(1.0, 0.28, 0.05) * m.b * m.b * ember * puls;
	vec3 to = (VIEW_MATRIX * vec4(lamp, 1.0)).xyz - VERTEX;
	float d = length(to);
#ifdef TUSCHE
	EMISSION *= 0.25;
#else
	EMISSION += ALBEDO * vec3(1.0, 0.45, 0.15) * lamp_on * clamp(dot(NORMAL, to / d) * 0.65 + 0.35, 0.0, 1.0) / (1.0 + d * d * 5.0);
	// kaltes Randlicht, kräftig auf der Rückseite (oben links, der Laterne gegenüber)
	float rand = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6) * smoothstep(-0.15, 0.1, dot(NORMAL, VIEW));
	float back = smoothstep(-0.1, 0.8, dot(NORMAL, vec3(-0.62, 0.78, 0.0)));
	EMISSION += vec3(0.42, 0.62, 1.0) * rand * strength * mix(0.4, 2.8, back) * m.r;
#endif
}
