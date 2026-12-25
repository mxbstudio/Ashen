// Boden unter der Asche: fast überall deckt ihn aschewelt.gdshader zu, die nur Helligkeit und Schatten daraus liest. Zu sehen
// sind freie Erde (Wege, Spuren) und das Bachbett, das hier nach der Höhenkarte abgesenkt wird.
shader_type spatial;

uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D height_tex : filter_linear, repeat_disable;   // world.gd _make_height: 0 eben … 1 Bachsohle
uniform vec4 height_rect;         // x0, z0, Breite, Tiefe in m
uniform float bed_depth = 0.55;

varying vec3 wpos;

float bed(vec2 p) {
	return texture(height_tex, (p - height_rect.xy) / height_rect.zw).r;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y -= bed(wpos.xz) * bed_depth;
}

void fragment() {
	vec2 p = wpos.xz;
	vec3 e = texture(dirt_tex, p / 3.6).rgb;
	e = mix(vec3(dot(e, vec3(0.33))), e, 0.8) * 0.8;
	float bk = bed(p);
	e *= mix(vec3(1.0), vec3(0.45, 0.41, 0.37), smoothstep(0.05, 0.5, bk)) * (1.0 - smoothstep(0.6, 1.0, bk) * 0.5);   // nasse Böschung
	vec2 o = vec2(0.4, 0.0);
	vec2 h = vec2(bed(p + o) - bed(p - o), bed(p + o.yx) - bed(p - o.yx)) * bed_depth / 0.8;
	NORMAL = normalize((VIEW_MATRIX * vec4(-h.x, 1.0, -h.y, 0.0)).xyz);
#ifdef TUSCHE
	e = vec3(0.21) * (1.0 - 0.6 * smoothstep(0.05, 0.6, bk));   // Farbe malt tusche.gdshader
#endif
	ALBEDO = e;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
