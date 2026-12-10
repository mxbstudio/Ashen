// Look-Prototyp: Boden aus Gras (entsättigt, blaugrün) und Weg; der Weg folgt einem Linienzug.
shader_type spatial;

uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D path_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float tile_m = 7.0;
uniform vec2 path_pts[6];
uniform float path_w = 2.2;
uniform float grass_sat = 0.2;
uniform vec3 grass_tint : source_color = vec3(0.62, 0.8, 0.82);
uniform vec3 wall_dirt : source_color = vec3(0.16, 0.14, 0.13);
uniform float wall_z = -7.0;    // Mauerfuß: dort dunkler Schotter

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return length(p - a - ab * t);
}

void fragment() {
	vec2 p = wpos.xz;
	float n = texture(noise_tex, p / 9.0).r;
	float d = 1e3;
	for (int i = 0; i < 5; i++) d = min(d, seg(p, path_pts[i], path_pts[i + 1]));
	float path = 1.0 - smoothstep(path_w * 0.6, path_w * 1.1, d + (n - 0.5) * 2.2);
	vec3 g = mix(texture(grass_tex, p / tile_m).rgb,           // zwei gedrehte Lagen: Kachel-Muster fällt weniger auf
			texture(grass_tex, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / (tile_m * 1.37)).rgb, smoothstep(0.35, 0.65, n));
	g = mix(vec3(dot(g, vec3(0.3, 0.5, 0.2))), g, grass_sat) * grass_tint;
	vec3 w = texture(path_tex, p / tile_m + 0.37).rgb;
	w = mix(vec3(dot(w, vec3(0.33))), w, 0.35) * vec3(1.05, 1.05, 1.1);   // Weg grau statt rotbraun
	vec3 c = mix(g, w, path);
	float base = 1.0 - smoothstep(0.0, 3.5, (p.y - wall_z) + (n - 0.5) * 2.5);
	c = mix(c, wall_dirt * (0.7 + n * 0.6), base * 0.75);
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
