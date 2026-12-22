// Bäcker-Shader: schreibt je nach mode Farbe (0), Normale im Kamera-Raum (1) oder Tiefe zur Drehachse (2).
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D arm_tex : filter_linear_mipmap;
uniform int mode = 0;
uniform float ref_z = 0.0;        // Kamera-Raum-z der Drehachse
uniform float depth_range = 3.5;  // ± Meter, die das Tiefenbild fasst

// Der SubViewport speichert die Ausgabe unverändert; die Farbe wird im Spiel genauso gelesen wie die Quell-Textur.

void fragment() {
	vec2 uv = UV;
	if (mode == 0) {
		float ao = texture(arm_tex, uv).r;
		ALBEDO = texture(albedo_tex, uv).rgb * mix(1.0, ao, 0.8);
	} else if (mode == 1) {
		vec3 t = texture(normal_tex, uv).rgb * 2.0 - 1.0;
		vec3 n = normalize(TANGENT * t.x + BINORMAL * t.y + NORMAL * t.z);
		if (!FRONT_FACING) n = -n;
		ALBEDO = n * 0.5 + 0.5;
	} else {
		float d = clamp((VERTEX.z - ref_z) / depth_range * 0.5 + 0.5, 0.0, 1.0);
		ALBEDO = vec3(d);
	}
}
