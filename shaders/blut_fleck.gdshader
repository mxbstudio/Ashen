// Blut am Boden (scripts/blood.gd): alle Flecken in einem MultiMesh, Form aus assets/look/blut.png (Abstandsfeld).
// Tränkt die Asche: multipliziert das fertige Bild (nach der Dunkelheit) und ist deshalb so hell wie der Boden darunter.
// Instanz: x-Achse Richtung × Länge (m), z-Achse Breite, y-Achse (Aufschlag-Zeit s, Zufall, Feld 0–7).
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform sampler2D shape_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float now = 0.0;      // Spielzeit (s)
uniform float head = 0.0;     // so viele Flecken gab es schon; die ältesten zerbröseln, bevor ihr Platz neu vergeben wird
uniform float count = 1.0;
uniform float dry_time = 25.0;
varying flat vec3 d;
varying flat float old;
varying vec2 wp;

void vertex() {
	d = MODEL_MATRIX[1].xyz;
	old = mod(head - 1.0 - float(INSTANCE_ID), count) / count;
	vec3 at = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * VERTEX.x + MODEL_MATRIX[2].xyz * VERTEX.z;
	wp = at.xz;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	if (now < d.x) {
		VERTEX = vec3(0.0, 0.0, 10.0);   // noch in der Luft
	}
}

float shape(vec2 uv) {
	return texture(shape_tex, (vec2(mod(d.z, 4.0), floor(d.z / 4.0)) + clamp(uv, 0.01, 0.99)) * vec2(0.25, 0.5)).r;
}

void fragment() {
	float age = now - d.x;
	float n = texture(noise_tex, wp * 0.45 + d.y).r;
	float fine = texture(noise_tex, wp * 1.9 + d.y).r;
	float is_pool = step(3.5, d.z) * step(d.z, 5.5);
	float h = shape(UV);
	// Lachen laufen aus der Mitte auseinander, Spritzer sind sofort da
	float spread = 1.0 - exp(-age * mix(30.0, 1.1, is_pool));
	float r = length(UV - 0.5) * 2.0;
	h -= is_pool * smoothstep(spread * 1.15 - 0.2, spread * 1.15 + 0.05, r + (n - 0.5) * 0.3) * 0.6;
	float dry = smoothstep(0.15, 1.0, age / dry_time);
	float gone = smoothstep(0.75, 1.0, old);
	float lim = 0.5 + (n - 0.5) * 0.10 + (fine - 0.5) * 0.10;             // Rand frisst sich in den Boden
	float w = max(fwidth(h), 0.02);
	float a = smoothstep(lim - w, lim + w, h);
	a *= smoothstep(gone * 1.1 - 0.12, gone * 1.1, fine * 0.55 + n * 0.45 + 0.02);
	if (a < 0.02) {
		discard;
	}
	float thick = smoothstep(lim, 1.0, h);
	float rim = 1.0 - smoothstep(0.0, 0.25, thick);
	vec3 fresh = mix(vec3(0.62, 0.035, 0.035), vec3(0.36, 0.012, 0.016), thick);
	vec3 old_c = mix(vec3(0.42, 0.10, 0.09), vec3(0.23, 0.05, 0.05), thick);   // geronnen: braunschwarz
	vec3 stain = mix(fresh, old_c, dry) * (0.75 + 0.5 * smoothstep(0.3, 0.7, fine * 0.5 + n * 0.5)) * (1.0 - 0.35 * rim * dry);
	ALBEDO = mix(vec3(1.0), stain, a * mix(0.96, 0.85, dry));
}
