// Aschekarte am Dorffeuer (ui/unmaking_map.gd): das Gebiet vor der Mauer als Asche auf Stein. Was fehlt, ist weggewischt bis auf den
// schwarzen Grund; das Gebiet, das als Nächstes fällt, ist von Rissen durchzogen. Feld wie in aschewelt.gdshader.
shader_type canvas_item;

uniform sampler2D unmake_map : filter_linear, repeat_disable;
uniform vec4 unmake_area;
uniform float unmake_t = 0.0;
uniform float unmake_near = 0.0;
uniform vec4 area;                // Ausschnitt der Karte: Ecke (x, z) und Größe
uniform sampler2D ash_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

vec2 field(vec2 p) {
	vec2 e = textureLod(unmake_map, (p - unmake_area.xy) / unmake_area.zw + 0.5 / vec2(textureSize(unmake_map, 0)), 0.0).rg;
	return vec2(mix(e.r, e.g, unmake_t), e.g);
}

void fragment() {
	vec2 p = area.xy + UV * area.zw;
	float n = texture(noise_tex, p * 0.004).r;
	float fine = texture(noise_tex, p * 0.019).g;
	vec4 a = texture(ash_tex, p / 170.0);
	vec2 e = field(p) + (fine - 0.5) * 26.0;
	float rim = length(p - vec2(0.0, -12.0)) - 405.0 + (fine - 0.5) * 34.0;   // Rand der Karte
	e = max(e, vec2(rim));
	e.x = max(e.x, (p.y + 6.0) * 1.5 + (fine - 0.5) * 20.0);
	float here = smoothstep(3.0, -5.0, e.x);
	vec3 ash = mix(vec3(0.17, 0.173, 0.18), vec3(0.36, 0.36, 0.365), smoothstep(0.25, 0.8, a.r * 0.55 + n * 0.45)) * (0.75 + 0.5 * a.b);
	ash *= 0.55 + 0.45 * smoothstep(0.0, -40.0, e.x);                          // zum Rand hin dünner gestreut
	ash += vec3(0.10, 0.11, 0.125) * smoothstep(-9.0, -3.0, e.x) * smoothstep(3.0, -3.0, e.x);   // aufgeworfener Wall am Rand
	float doomed = smoothstep(-4.0, 6.0, e.y) * here;
	float crack = smoothstep(0.30, 0.55, texture(ash_tex, p / 60.0 + 0.2).a);
	ash *= 1.0 - doomed * (0.5 + 0.5 * crack);
	vec3 stone = vec3(0.012, 0.013, 0.016) + 0.012 * a.b;
	COLOR = vec4(mix(stone, ash, here), 1.0);
}
