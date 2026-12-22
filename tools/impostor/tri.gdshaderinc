// Dreiseitige Projektion (Rinde ohne UV) – Farbe und Normale im Modell-Raum.
uniform sampler2D bark_col : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D bark_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D bark_arm : filter_linear_mipmap, repeat_enable;
uniform float tri_scale = 0.9;

varying vec3 opos;
varying vec3 onrm;
varying vec3 vcol;

vec3 tri_w(vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	return w / (w.x + w.y + w.z);
}

vec3 tri_albedo() {
	vec3 n = normalize(onrm);
	vec3 w = tri_w(n);
	vec3 p = opos * tri_scale;
	vec3 c = texture(bark_col, p.zy).rgb * w.x + texture(bark_col, p.xz).rgb * w.y + texture(bark_col, p.xy).rgb * w.z;
	float ao = texture(bark_arm, p.zy).r * w.x + texture(bark_arm, p.xz).r * w.y + texture(bark_arm, p.xy).r * w.z;
	// Rinde grau-verkohlt wie die Spiel-Bäume: unten Ruß (vcol dunkel), oben Asche
	float g = dot(c, vec3(0.3, 0.5, 0.2));
	c = mix(vec3(g), c, 0.2) * vcol * 2.9;
	return c * mix(1.0, ao, 0.6);
}

// Normale (Whiteout-Mischung) im Modell-Raum
vec3 tri_normal() {
	vec3 n = normalize(onrm);
	vec3 w = tri_w(n);
	vec3 p = opos * tri_scale;
	vec3 tx = texture(bark_nrm, p.zy).rgb * 2.0 - 1.0;
	vec3 ty = texture(bark_nrm, p.xz).rgb * 2.0 - 1.0;
	vec3 tz = texture(bark_nrm, p.xy).rgb * 2.0 - 1.0;
	tx = vec3(tx.xy + n.zy, abs(tx.z) * n.x);
	ty = vec3(ty.xy + n.xz, abs(ty.z) * n.y);
	tz = vec3(tz.xy + n.xy, abs(tz.z) * n.z);
	return normalize(tx.zyx * w.x + ty.xzy * w.y + tz.xyz * w.z);
}
