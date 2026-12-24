// Umgegrabene Erde unter dem Getreide (scripts/fortress/field_crops.gd): Furchen mit weichem, ausgefranstem Rand.
// UV2 = Richtung des Felds von der Hofmitte.
shader_type spatial;
render_mode blend_mix, specular_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float t0;
uniform float t1;
uniform float furrow = 0.25;        // m von Furche zu Furche (wie field_crops ROW)
uniform vec3 soil = vec3(0.115, 0.083, 0.058);

varying vec3 loc;
varying vec3 wpos;

void vertex() {
	loc = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 d = UV2;
	float t = dot(loc.xz, d);
	float l = dot(loc.xz, vec2(-d.y, d.x));
	float n = texture(noise_tex, wpos.xz / 2.3).r;
	float n2 = texture(noise_tex, wpos.xz / 0.7).g;
	float edge = min(min(t - t0, t1 - t), t * 0.577 - abs(l)) + (n - 0.5) * 0.9;
	float ph = (t + (n - 0.5) * 0.08) / furrow * 6.2832;
	float crest = 0.5 + 0.5 * cos(ph);                                     // Halme stehen auf dem Kamm
	ALBEDO = soil * (0.35 + 0.95 * crest) * (0.6 + 0.8 * n2);
	vec3 nw = normalize(vec3(d.x * sin(ph) * 0.6, 1.0, d.y * sin(ph) * 0.6));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALPHA = smoothstep(-0.05, 0.45, edge);
	ALPHA_SCISSOR_THRESHOLD = 0.4;   // undurchsichtig, sonst fehlt der Acker in aschewelt.gdshader
	ROUGHNESS = 1.0;
}
