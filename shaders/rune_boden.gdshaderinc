// Was die Runen in den Boden brennen (Symbol, Siegel, Ring): liegt auf dem echten Gelände (world.gd) und fügt sich in das
// Höhenfeld der Asche (wie aschewelt.gdshader): Linien wandern über Wellen, glimmen in Mulden, verschwinden unter Kuppen.
#include "rune.gdshaderinc"
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform vec4 height_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float bed_depth = 0.0;
uniform sampler2D ash_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dune_tex : repeat_enable, filter_linear_mipmap;   // asche_duenen.png: RG Neigung, B Höhe
varying vec2 at;

float senke(vec2 p) {
	return texture(height_tex, (p - height_rect.xy) / height_rect.zw).r * bed_depth;
}

// xy: so weit (m) verschiebt das Relief die Linie · z: wie viel von ihr frei liegt (0 … 1) · w: Mulde (1) oder Kuppe (0)
vec4 relief(vec2 p) {
	vec3 a = texture(dune_tex, p / 21.0).rgb;
	float cover = texture(noise_tex, p * 0.31).r * 0.6 + textureLod(ash_tex, p / 4.0, 1.5).b * 0.4;
	return vec4(clamp((a.rg - 0.5) * 0.12, -0.016, 0.016), 1.0 - 0.5 * smoothstep(0.48, 0.68, cover), 1.0 - smoothstep(0.3, 0.7, a.b));
}
