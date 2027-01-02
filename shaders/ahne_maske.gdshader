// Ahnenmaske im Gesicht des Geists: gewölbte Schale, eigenes schwaches Licht, sonst wie gemalt.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled;
uniform sampler2D bild : source_color, filter_linear_mipmap;
uniform float bright = 1.0;
uniform float form = 1.0;

void fragment() {
	vec4 t = texture(bild, UV);
	if (t.a < 0.4) {
		discard;
	}
	float lit = clamp(dot(NORMAL, normalize(vec3(-0.45, 0.75, 0.5))) * 0.5 + 0.6, 0.0, 1.0);
	ALBEDO = t.rgb * lit * bright;
	ALPHA = form;
}
