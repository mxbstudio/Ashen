// Aschekarte (ash_map.gd): Wege aus paths.gd (rot = Kies, grün = Trampelpfad) treten die Asche weg.
shader_type canvas_item;
render_mode blend_add;

void fragment() {
	vec4 m = texture(TEXTURE, UV);
	COLOR = vec4(max(smoothstep(0.1, 0.8, m.r) * 0.62, smoothstep(0.15, 0.85, m.g) * 0.5), 0.0, 0.0, 1.0);
}
