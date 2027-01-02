// Randlicht (39. Chat, Max: „lesbarer“): heller Saum an Figuren, damit sie sich vom dunklen Boden abheben.
// Als material_overlay an Held, Bewohner und Gegner (geteiltes Material: Lights.rim_material, Stärke aus day_night.gd).
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_back, shadows_disabled;

uniform vec3 color : source_color = vec3(0.75, 0.85, 1.0);
uniform float strength = 0.0;

void fragment() {
	float d = dot(NORMAL, VIEW);
	float f = pow(1.0 - clamp(d, 0.0, 1.0), 3.5);   // 22.12.: schmaler und heller (2,5 → 3,5)
	f *= smoothstep(-0.15, 0.1, d);                 // abgewandte Normalen an dünnem Stoff leuchteten sonst flächig weiß
	ALBEDO = color * f * strength;
}
