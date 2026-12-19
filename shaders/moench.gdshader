// Held „Wächter“: Max' Vorder- und Rückansicht werden auf sein 3D-Modell projiziert (tools/figur/waechter_bauen.gd):
// UV = Vorderbild, UV2 = Rückbild, COLOR.r = wie sehr die Stelle nach vorn zeigt (in der A-Haltung des Bilds).
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D front : source_color, filter_linear;
uniform sampler2D back : source_color, filter_linear;
uniform float bright = 1.3;
uniform vec3 tint : source_color = vec3(1.08, 1.0, 0.86);   // etwas wärmer (Bilder wirken im Spiel bläulich)

void fragment() {
	vec3 f = texture(front, UV).rgb;
	vec3 b = texture(back, UV2).rgb;
	ALBEDO = mix(b, f, COLOR.r) * bright * tint;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
