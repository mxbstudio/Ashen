// Runenstein: Basaltsplitter mit gemeißeltem Zeichen, eigenes Licht (Laterne von links oben, Mond als kalter Rand),
// gezeichnet über der Dunkelheit. Netz: mehrere Lagen hintereinander (COLOR.r = Tiefe 0 hinten … 1 vorn).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_disabled, shadows_disabled, fog_disabled;
#include "rune.gdshaderinc"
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
		c = vorderseite(uv, s, k, TIME);
	}
	ALBEDO = c;
	ALPHA = smoothstep(0.5, 0.8, s.a);
}
