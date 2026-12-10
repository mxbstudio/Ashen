// Umrisslinie (Inverted Hull): als next_pass an das Material hängen.
shader_type spatial;
render_mode cull_front, unshaded;

uniform float width = 0.035;
uniform vec3 color : source_color = vec3(0.01, 0.012, 0.015);

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = color;
}
