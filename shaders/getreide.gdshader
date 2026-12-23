// Getreide der Farm (scripts/fortress/field_crops.gd): Büschel aus flachen Halmen, zur festen Kamera gedreht.
// Reife je Beet in cells: -2 Stoppeln, -1 leer, 0…1 wächst (1 = reif). INSTANCE_CUSTOM = Beet, drei Zufallswerte.
// UV = quer (-1…1) und Höhe am Halm (0…1), UV2.x = Zufall je Halm.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform float cells[24];
uniform float height_m = 0.95;
uniform float ember = 1.0;          // reife Ähren glimmen (0 = nur fahles Stroh)
uniform vec3 cam_right = vec3(0.7071, 0.0, -0.7071);
uniform vec3 sprout_col = vec3(0.22, 0.25, 0.165);
uniform vec3 mid_col = vec3(0.215, 0.2, 0.13);
uniform vec3 straw_col = vec3(0.42, 0.32, 0.18);
uniform vec3 ember_col = vec3(1.0, 0.33, 0.06);

varying float hv;
varying float ear;
varying float ripe;
varying vec3 tone;

void vertex() {
	float g = cells[int(INSTANCE_CUSTOM.x + 0.5)];
	float rnd = fract(UV2.x + INSTANCE_CUSTOM.y);
	bool stubble = g < -1.5;
	// nicht alles keimt und reift gleichzeitig
	float a = clamp(g * 1.12 - rnd * 0.12, 0.0, 1.0);
	float h = stubble ? 0.13 + 0.06 * rnd : (g < 0.0 ? 0.0 : height_m * (0.16 + 0.84 * smoothstep(0.04, 0.85, a)) * smoothstep(0.0, 0.03, a) * (0.65 + 0.5 * rnd));
	hv = UV.y;
	ear = stubble ? 0.0 : smoothstep(0.6, 0.66, UV.y) * smoothstep(0.5, 0.8, a);
	ripe = stubble ? 1.0 : smoothstep(0.72, 1.0, a);
	float leaf = (1.0 - UV.y) * mix(0.045, 0.02, smoothstep(0.1, 0.6, a)) + 0.006;   // jung: breite Blätter
	float grain = sin(clamp((UV.y - 0.6) / 0.4, 0.0, 1.0) * 3.1416) * 0.042 + 0.004;
	float w = mix(leaf, grain, ear);
	vec3 root = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 0.9 + root.x * 0.55 + root.z * 0.35) + 0.45 * sin(TIME * 2.3 + root.x * 1.7 - root.z * 1.3 + rnd * 3.0);
	float lean = (rnd - 0.5) * mix(0.7, 0.35, smoothstep(0.1, 0.6, a)) + gust * 0.07;
	float droop = ripe * (0.25 + 0.25 * fract(rnd * 7.3)) * (rnd > 0.5 ? 1.0 : -1.0);   // schwere Ähren hängen über
	float bend = lean * UV.y * UV.y + (stubble ? 0.0 : droop * pow(UV.y, 4.0));
	vec3 p = root + cam_right * (UV.x * w + bend * h);
	p.y += h * (UV.y - abs(bend) * 0.35 * UV.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	NORMAL = normalize(vec3(0.35, 1.0, 0.35) + cam_right * UV.x * 0.5);
	tone = mix(mix(sprout_col, mid_col, smoothstep(0.1, 0.6, a)), straw_col, ripe) * (0.7 + 0.6 * rnd);
	if (stubble) { tone *= 0.6; }
	ripe = stubble ? 0.0 : ripe * smoothstep(0.35, 1.0, fract(rnd * 5.7));   // nur manche Ähren glimmen stark
	ripe *= 0.8 + 0.2 * sin(TIME * 1.7 + rnd * 40.0 + root.x);   // atmet wie Glut
}

void fragment() {
	ALBEDO = tone * mix(0.3, 1.0, smoothstep(0.0, 0.7, hv)) * mix(1.0, 1.25, ear);
	EMISSION = ember_col * ear * ripe * ripe * ember;
	ROUGHNESS = 1.0;
}
