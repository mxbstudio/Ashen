// Runenstein: Basaltsplitter mit gemeißeltem Zeichen, eigenes Licht (Laterne von links oben, Mond als kalter Rand),
// gezeichnet über der Dunkelheit. Netz: mehrere Lagen hintereinander (COLOR.r = Tiefe 0 hinten … 1 vorn).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_disabled, shadows_disabled, fog_disabled;
#include "rune.gdshaderinc"
uniform sampler2D stein : source_color, filter_linear_mipmap, repeat_disable;
uniform float cell = 0.0;     // Platz in RuneData.ORDER
uniform float fill = 1.0;     // so weit ist die Kerbe mit Glut gefüllt
uniform float heat = 0.6;
uniform float light = 1.0;

void fragment() {
	vec2 uv = (UV + vec2(mod(cell, 3.0), floor(cell / 3.0))) / 3.0;
	vec4 s = texture(stein, uv);
	if (s.a < 0.5) {
		discard;
	}
	vec4 k = texture(kerbe, uv);
	vec3 c;
	if (COLOR.r < 0.99) {   // Bruchkante
		c = s.rgb * mix(0.08, 0.3, COLOR.r) * light;
	} else {
		vec3 n = vec3(k.rg * 2.0 - 1.0, 0.0);
		n.z = sqrt(max(1.0 - dot(n.xy, n.xy), 0.0));
		const vec3 key = vec3(-0.54, 0.63, 0.56);
		const vec3 rim = vec3(0.82, -0.12, 0.56);
		c = s.rgb * (vec3(1.0, 0.76, 0.52) * max(dot(n, key), 0.0) * 1.25 + vec3(0.36, 0.5, 0.9) * max(dot(n, rim), 0.0) * 0.75 + 0.10);
		c += vec3(1.0, 0.75, 0.5) * pow(max(dot(n, normalize(key + vec3(0, 0, 1))), 0.0), 26.0) * 0.035;
		c *= light;
		float lit = step(k.a, fill) * step(0.001, fill);
		float nz = texture(noise_tex, uv * 5.0 + vec2(TIME * 0.02, -TIME * 0.035)).r;
		float d = (k.b - 0.5) / 3.2;
		float front = exp(-abs(k.a - fill) * 26.0) * step(fill, 0.995) * step(0.001, fill);
		if (d > -0.004) {
			c = mix(c, schmelze(smoothstep(-0.004, 0.017, d), heat + front * 1.5, nz), max(lit, front));
		}
		float near = smoothstep(0.10, 0.0, k.a - fill) * step(0.001, fill);
		c += schein(max(-d, 0.0) * 1.0, heat * (0.75 + 0.5 * nz)) * near * (0.25 + 0.75 * max(n.z, 0.0));
	}
	ALBEDO = c;
	ALPHA = smoothstep(0.5, 0.8, s.a);
}
