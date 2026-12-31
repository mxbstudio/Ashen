// Gebäude der Aschewelt (tools/look/grundform.gd, aschenbau.gd): verkohltes Holz, Schindeln und Basalt aus der Vertexfarbe, Glut
// hinter Fugen und Fenstern (COLOR.a: 1 = nur wenn jemand da ist, darunter immer). Reines Blau ist die Ascheschicht auf dem Dach: aschewelt.gdshader erkennt daran,
// wo Asche liegt.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D ash_tex : repeat_enable, filter_linear_mipmap;
uniform float glow = 0.25;        // Glut: jemand ist zu Hause (LookProp.set_lit)

uniform float flash = 0.0;        // Treffer am Tor (gate.gd)

varying vec3 at;
varying vec3 dir;

void vertex() {
	at = VERTEX;
	dir = NORMAL;
}

void fragment() {
	vec2 q = abs(dir.x) > 0.6 ? at.zy : (abs(dir.y) > 0.6 ? at.xz : at.xy);
	float fibre = texture(ash_tex, vec2(q.x * 1.6, q.y * 0.12)).b * 0.6 + texture(ash_tex, vec2(q.x * 0.7, q.y * 0.9)).b * 0.4;
	float crack = texture(ash_tex, q * vec2(0.55, 0.35)).a;
	vec3 c = COLOR.rgb * 2.3 * (0.35 + 1.35 * fibre) * (1.0 - 0.6 * smoothstep(0.55, 0.9, crack));
	float flicker = 0.8 + 0.2 * sin(TIME * 2.1 + at.x * 3.0 + at.y * 2.0);
	ALBEDO = mix(c, vec3(0.02), step(0.01, COLOR.a)) + flash;
	float heat = smoothstep(0.2, 0.8, texture(ash_tex, q * 0.9).b * 0.6 + texture(ash_tex, q * 0.4).r * 0.4);   // Kruste und heiße Stellen
	vec3 tone = COLOR.rgb * vec3(1.0, COLOR.g < COLOR.r ? mix(0.7, 1.08, heat) : 1.0, 1.0);
	if (COLOR.a > 0.95 && COLOR.r > COLOR.b) {
		tone = vec3(0.62, 0.45, 0.27);   // bewohnte Fenster: Talglicht, Orange bleibt den Öfen
	}
	EMISSION = tone * COLOR.a * (0.35 + 1.1 * heat) * 1.8 * flicker * (COLOR.a > 0.95 ? glow : 1.0);
	if (COLOR.b > 0.95) {
		ALBEDO = vec3(0.0);
		EMISSION = vec3(0.0, 0.0, 0.8);
	}
	ROUGHNESS = 0.9;
}
