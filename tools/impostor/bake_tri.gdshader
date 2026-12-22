// Bäcker für Modelle ohne UV (Rinde dreiseitig): mode 0 Farbe, 1 Normale (Kamera-Raum), 2 Tiefe.
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://tools/impostor/tri.gdshaderinc"
uniform int mode = 0;
uniform float ref_z = 0.0;
uniform float depth_range = 3.5;

// Der SubViewport speichert die Ausgabe unverändert; die Farbe wird im Spiel genauso gelesen wie die Quell-Textur.

void vertex() { opos = VERTEX; onrm = NORMAL; vcol = COLOR.rgb; }

void fragment() {
	if (mode == 0) {
		ALBEDO = tri_albedo();
	} else if (mode == 1) {
		vec3 n = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(tri_normal(), 0.0)).xyz);
		if (!FRONT_FACING) n = -n;
		ALBEDO = n * 0.5 + 0.5;
	} else {
		ALBEDO = vec3(clamp((VERTEX.z - ref_z) / depth_range * 0.5 + 0.5, 0.0, 1.0));
	}
}
