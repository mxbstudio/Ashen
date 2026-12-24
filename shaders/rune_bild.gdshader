// Runenstein im Menü (RuneFx.picture), gleiche Oberfläche wie in der Welt; blank = Stein ohne Zeichen.
shader_type canvas_item;
#include "rune.gdshaderinc"
uniform float dim = 1.0;
uniform bool blank = false;

void fragment() {
	vec2 uv = (UV + vec2(mod(cell, 3.0), floor(cell / 3.0))) / 3.0;
	vec4 s = texture(stein, uv);
	s.rgb = pow(s.rgb, vec3(2.2));
	if (blank) {   // glatt: die eingebackene Kerbe verschwindet
		s.rgb = vec3(0.045, 0.042, 0.042) * (0.5 + texture(noise_tex, UV * 0.8).r);
	}
	vec4 k = blank ? vec4(0.5, 0.5, 0.0, 1.0) : texture(kerbe, uv);
	vec3 c = vorderseite(uv, s, k, TIME) * dim;
	COLOR = vec4(pow(clamp(c, 0.0, 1.0), vec3(1.0 / 2.2)), smoothstep(0.45, 0.7, s.a));
}
