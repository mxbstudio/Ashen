// Krähenschwarm (scripts/look/flock.gd): jede Krähe ist ein flacher Körper aus wenigen Dreiecken; Flügel schlagen hier.
// INSTANCE_CUSTOM: x Versatz im Schlag, y Schlagtempo, z angelegte Flügel 0…1, w Aufglühen beim Treffer. UV.x = Abstand vom Leib (0…1).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
varying vec3 v_n;
varying float v_out;
varying flat float v_seed;
varying flat float v_hot;

void vertex() {
	float k = UV.x;
	float beat = sin(TIME * INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.x * 6.283 - k * 0.9);
	float fold = INSTANCE_CUSTOM.z;
	VERTEX.y += k * k * (0.34 * beat + 0.05) * (1.0 - fold);
	VERTEX.z -= k * 0.22 * fold;
	VERTEX.x *= mix(1.0, 0.45, fold * step(0.01, k));
	NORMAL = normalize(vec3(-sign(VERTEX.x) * k * beat * 0.9, 1.0, 0.25));
	v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_out = k;
	v_seed = fract(INSTANCE_CUSTOM.x * 17.3);
	v_hot = INSTANCE_CUSTOM.w;
}

void fragment() {
	vec3 n = FRONT_FACING ? normalize(v_n) : -normalize(v_n);
	float sky = pow(max(dot(n, vec3(-0.697, 0.486, 0.528)) * 0.6 + 0.4, 0.0), 2.0);
	vec3 c = mix(vec3(0.010, 0.012, 0.014), vec3(0.050, 0.060, 0.070), v_seed * 0.6) + vec3(0.085, 0.105, 0.125) * sky * (0.45 + 0.9 * v_out);
	ALBEDO = mix(c, vec3(0.55, 0.16, 0.03), v_hot);
}
