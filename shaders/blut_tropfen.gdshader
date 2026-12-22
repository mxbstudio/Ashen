// Blut in der Luft (scripts/blood.gd): jeder Tropfen fliegt seine Wurfbahn im Vertex-Shader, zieht sich mit dem Tempo in
// die Länge und wird wie der Pinselschlag (asche_strich) etwa 14-mal je Sekunde neu gemalt. Nichts blendet weich weg.
// Instanz: x-Achse Geschwindigkeit (m/s), y-Achse (Start s, Flugzeit s, Zufall), z-Achse (Länge, Breite, Helligkeit).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float now = 0.0;
uniform float gravity = 14.0;
varying flat vec3 d;
varying flat vec3 form;
varying flat float redraw;

void vertex() {
	d = MODEL_MATRIX[1].xyz;
	form = MODEL_MATRIX[2].xyz;
	float t = now - d.x;
	redraw = floor((t + d.z) * 14.0);
	vec3 v = MODEL_MATRIX[0].xyz;
	vec3 at = MODEL_MATRIX[3].xyz + v * t - vec3(0.0, gravity * 0.5 * t * t, 0.0);
	vec2 way = (VIEW_MATRIX * vec4(v - vec3(0.0, gravity * t, 0.0), 0.0)).xy;
	vec2 x = normalize(way + 1e-4);
	vec2 c = VERTEX.xy * vec2(form.x * (0.5 + 0.12 * length(way)), form.y) * smoothstep(-0.02, 0.05, t);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	VERTEX.xy += x * c.x + vec2(-x.y, x.x) * c.y;
	NORMAL = vec3(0.0, 0.0, 1.0);
	if (t < 0.0 || t > d.y) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	}
}

void fragment() {
	float k = (now - d.x) / d.y;
	vec2 seed = vec2(d.z * 7.3 + redraw * 0.37, d.z * 3.7 + redraw * 0.61);
	float hair = texture(noise_tex, vec2(UV.x * 0.10, UV.y * 0.5) + seed).r;
	float clump = texture(noise_tex, UV * vec2(0.35, 0.25) + seed * 1.7).r;
	float y = abs(UV.y - 0.5) * 2.0;
	float big = smoothstep(0.1, 0.25, form.y);
	// vorn rund und dick, hinten dünner Schweif; große Schwaden reißen in Strähnen auf
	float body = sqrt(clamp(1.0 - pow(UV.x * 2.0 - 1.0, 2.0), 0.0, 1.0)) * mix(0.25, 1.0, smoothstep(0.0, 0.75, UV.x));
	float s = body - y - big * ((0.5 - clump) * 1.8 + (0.5 - hair) * 2.2 + 0.25 + 0.8 * k);
	float a = smoothstep(0.0, mix(0.35, 0.08, big), s);
	if (a < 0.02) {
		discard;
	}
	ALBEDO = mix(vec3(0.36, 0.007, 0.011), vec3(0.15, 0.002, 0.004), smoothstep(0.1, 0.7, s + (hair - 0.5))) * form.z;
	ALPHA = a * 0.95;
}
