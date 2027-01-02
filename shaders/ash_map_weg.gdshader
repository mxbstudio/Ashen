// Aschekarte (ash_map.gd): Wege aus paths.gd (rot = Kies, grün = Trampelpfad) treten die Asche weg.
shader_type canvas_item;
render_mode blend_add;

void fragment() {
	vec4 m = texture(TEXTURE, UV);
	vec2 e = min(UV, 1.0 - UV) / TEXTURE_PIXEL_SIZE;   // am Kartenrand (Tor) auslaufen statt gerade abschneiden
	COLOR = vec4(max(smoothstep(0.1, 0.8, m.r) * 0.62, smoothstep(0.15, 0.85, m.g) * 0.5) * smoothstep(0.0, 2.0, min(e.x, e.y)), 0.0, 0.0, 1.0);
}
