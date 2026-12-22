// Strichkarte (22.12., Max: Welt wie Concept Art; Bild aus tools/look/maler.py): Alles innerhalb eines Pinselstrichs
// am Boden fragt dieselbe Stelle ab (seine Mitte). Ränder von Licht, Wegen und Pfützen laufen dadurch in Strichen aus.
uniform sampler2D stroke_tex : filter_nearest, repeat_enable;
const float STROKE_M = 11.0;   // Meter je Kachel

// xy = Weg zur Strichmitte in Metern, z = Zufall je Strich, w = Borsten
vec4 stroke(vec2 p) {
	vec4 s = textureLod(stroke_tex, p / STROKE_M, 0.0);
	return vec4((s.rg - 0.5) * STROKE_M * 0.25, s.ba);
}
