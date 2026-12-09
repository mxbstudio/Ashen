// Gemalte Kante für Figuren (Inverted Hull): als next_pass-Material, Vorderseiten weg, Rückseiten schwarz und
// entlang der Normalen etwas nach außen geschoben. Breite in Metern (Weltmaß, nicht Bildschirm).
shader_type spatial;
render_mode cull_front, unshaded;

uniform float width = 0.035;
uniform vec4 edge_color : source_color = vec4(0.02, 0.015, 0.012, 1.0);

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = edge_color.rgb;
}
