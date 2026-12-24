// Runenstein in der Welt, gezeichnet über der Dunkelheit. Netz: mehrere Lagen hintereinander (COLOR.r = Tiefe 0 hinten … 1 vorn).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_disabled, shadows_disabled, fog_disabled;
#include "rune.gdshaderinc"

void fragment() {
	vec2 uv = feld(UV);
	vec4 s = texture(stein, uv);
	if (s.a < 0.5) {
		discard;
	}
	ALBEDO = COLOR.r < 0.99 ? s.rgb * mix(0.10, 0.35, COLOR.r) : vorderseite(uv, s.rgb, TIME);
	ALPHA = smoothstep(0.5, 0.8, s.a);
}
