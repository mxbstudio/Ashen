// Werkbank: glühendes Blech. Die Form des Bilds in einer Farbe, aufhellend; das Relief bleibt darunter sichtbar.
shader_type canvas_item;
render_mode blend_add;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	COLOR = vec4(tint.rgb, tint.a * texture(TEXTURE, UV).a);
}
