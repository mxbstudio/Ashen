// Gebäude der Aschewelt (tools/look/aschenhaus.gd, aschenbau.gd): verkohltes Holz, Schindeln und Basalt aus der Vertexfarbe, Glut
// hinter Fugen und Fenstern (COLOR.a: 1 = nur wenn jemand da ist, darunter immer). Reines Blau ist die Ascheschicht auf dem Dach: aschewelt.gdshader erkennt daran,
// wo Asche liegt.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D ash_tex : repeat_enable, filter_linear_mipmap;
#ifdef TUSCHE
uniform sampler2D striche_tex : repeat_enable, filter_linear_mipmap;   // Tuschestriche: R Stein, G Holz, B Laub
#endif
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
#ifdef TUSCHE
	// flache Farben: kühler Stein, dunkles Holz, dazu Striche entlang der Fläche
	float l = (COLOR.r + COLOR.g + COLOR.b) / 3.0;
	float warm = clamp((COLOR.r - COLOR.b) / 0.05, 0.0, 1.0);
	bool wood = l < 0.066 || COLOR.r - COLOR.b > 0.045;
	vec3 pen = texture(striche_tex, wood ? q * 0.26 : q * 0.23).rgb;
	c = wood ? mix(vec3(0.215, 0.235, 0.27), vec3(0.34, 0.255, 0.225), warm) * pow(clamp(l / 0.055, 0.7, 4.5), 0.55)
			: vec3(0.33, 0.39, 0.44) * pow(clamp(l / 0.13, 0.35, 2.2), 0.62) * (0.5 + 0.5 * COLOR.rgb / max(l, 0.01));
	c = COLOR.r > COLOR.g * 3.0 ? vec3(0.42, 0.10, 0.09) : c;
	c *= 1.0 - 0.72 * (wood ? pen.g * 0.8 : pen.r);
	c = pow(c, vec3(2.2)) * 1.9;
#endif
	ALBEDO = mix(c, vec3(0.02), step(0.01, COLOR.a)) + flash;
	float heat = smoothstep(0.2, 0.8, texture(ash_tex, q * 0.9).b * 0.6 + texture(ash_tex, q * 0.4).r * 0.4);   // Kruste und heiße Stellen
	vec3 tone = COLOR.rgb * vec3(1.0, COLOR.g < COLOR.r ? mix(0.7, 1.08, heat) : 1.0, 1.0);
	EMISSION = tone * COLOR.a * (0.35 + 1.1 * heat) * 1.8 * flicker * (COLOR.a > 0.95 ? glow : 1.0);
	if (COLOR.b > 0.95) {
#ifdef TUSCHE
		ALBEDO = pow(vec3(0.45, 0.545, 0.535) * (1.0 - 0.45 * texture(striche_tex, at.xz * 0.2).b), vec3(2.2)) * 1.9;
		EMISSION = vec3(0.0);
#else
		ALBEDO = vec3(0.0);
		EMISSION = vec3(0.0, 0.0, 0.8);
#endif
	}
	ROUGHNESS = 0.9;
}
