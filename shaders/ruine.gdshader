// Eingestürztes Haus der Ruine (zones/ruin.gd): dieselben Modelle wie im Dorf (aschenhaus.gdshader), oben zerklüftet weggebrochen,
// jedes anders, das Innere dunkel, keine Glut mehr. Das Licht macht die Aschewelt.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D ash_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 at;
varying vec3 dir;
varying flat vec2 own;            // Versatz je Haus

void vertex() {
	at = VERTEX;
	dir = NORMAL;
	own = NODE_POSITION_WORLD.xz * 0.137;
}

void fragment() {
	float broken = textureLod(noise_tex, at.xz * 0.045 + own, 1.0).g;
	float crumb = textureLod(noise_tex, vec2(at.x + at.z * 0.7, 0.4) * 0.35 + own, 0.0).r;
	float wall = smoothstep(0.7, 1.7, max(abs(at.x), abs(at.z)));          // innen ist das Dach immer eingestürzt
	float top = 0.9 + mix(0.5, 4.6 * smoothstep(0.42, 0.64, broken), wall) + crumb * 1.5;
	if (at.y > top) {
		discard;
	}
	vec2 q = abs(dir.x) > 0.6 ? at.zy : (abs(dir.y) > 0.6 ? at.xz : at.xy);
	float fibre = texture(ash_tex, vec2(q.x * 1.6, q.y * 0.12)).b * 0.6 + texture(ash_tex, vec2(q.x * 0.7, q.y * 0.9)).b * 0.4;
	float crack = texture(ash_tex, q * vec2(0.55, 0.35)).a;
	vec3 c = COLOR.a > 0.01 ? vec3(0.02) : COLOR.rgb * 1.7 * (0.35 + 1.35 * fibre) * (1.0 - 0.6 * smoothstep(0.55, 0.9, crack));
	c *= mix(0.35, 1.0, smoothstep(0.0, 0.5, top - at.y));   // Bruchkante verkohlt
	ALBEDO = FRONT_FACING ? c : c * 0.25;
	if (COLOR.b > 0.95 || (dir.y > 0.75 && fibre + crumb > 0.75)) {     // hier liegt Asche (Zeichen für aschewelt.gdshader, siehe aschenhaus)
		ALBEDO = vec3(0.0);
		EMISSION = vec3(0.0, 0.0, 0.8);
	}
	ROUGHNESS = 0.9;
}
