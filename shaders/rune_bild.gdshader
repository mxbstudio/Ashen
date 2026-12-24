// Runenstein im Menü (RuneFx.picture), gleiche Oberfläche wie in der Welt; blank = leere Fassung.
shader_type canvas_item;
#include "rune.gdshaderinc"
uniform float dim = 1.0;
uniform bool blank = false;

void fragment() {
	vec2 uv = feld(UV);
	vec4 s = texture(stein, uv);
	s.rgb = pow(s.rgb, vec3(2.2));
	vec3 c = blank ? vec3(0.012) * (0.4 + texture(noise_tex, UV * 0.8).r) : vorderseite(uv, s.rgb, TIME);
	COLOR = vec4(pow(clamp(c * dim, 0.0, 1.0), vec3(1.0 / 2.2)), smoothstep(0.45, 0.7, s.a));
}
