## Von tools/impostor/bake.gd geschrieben – nicht von Hand ändern.
const RECT := Vector4(-0.091, 6.093, 6.222, 14.457)   # Zelle im Kamera-Raum: Mitte, Größe (m)
const VIEWS := 3
const GRID := Vector2(7, 1)
const KINDS := 1
const CUT := 0.80   # m – Schnitthöhe
## Stamm am Schnitt je Wuchsart und Drehung: Mitte, Halbmesser (m)
const CUTS: Array[Vector2] = [Vector2(-0.008, 0.647), Vector2(0.060, 0.663), Vector2(-0.030, 0.599)]
## Entasteter Stamm (letzte Spalte): linker Rand des Streifens in der Zelle (0…1)
const STRIPS := []
const TOPS := [15.19]   # m – Stammhöhe je Wuchsart
## Stammlinie je Wuchsart und Drehung, 9 Punkte vom Schnitt bis zur Spitze: Mitte, Halbmesser (m)
const SPINE_N := 9
const SPINE: Array[Vector2] = [Vector2(0.045, 0.498), Vector2(0.224, 0.400), Vector2(0.412, 0.342), Vector2(0.480, 0.287), Vector2(0.458, 0.234), Vector2(0.378, 0.182), Vector2(0.251, 0.131), Vector2(0.199, 0.080), Vector2(0.268, 0.030), Vector2(-0.005, 0.498), Vector2(-0.033, 0.400), Vector2(-0.050, 0.342), Vector2(0.047, 0.287), Vector2(0.170, 0.234), Vector2(0.331, 0.182), Vector2(0.573, 0.131), Vector2(0.827, 0.080), Vector2(1.068, 0.030), Vector2(-0.040, 0.498), Vector2(-0.190, 0.400), Vector2(-0.362, 0.342), Vector2(-0.526, 0.287), Vector2(-0.628, 0.234), Vector2(-0.709, 0.182), Vector2(-0.824, 0.131), Vector2(-1.026, 0.080), Vector2(-1.336, 0.030)]
## Je Wuchsart waagerechte Streifen von oben nach unten: links, rechts (0…1)
const BANDS := [
	[Vector2(0.251, 0.735), Vector2(0.210, 0.757), Vector2(0.215, 0.787), Vector2(0.156, 0.827), Vector2(0.109, 0.910), Vector2(0.098, 0.912), Vector2(0.066, 0.907), Vector2(0.080, 0.974), Vector2(0.128, 0.910), Vector2(0.005, 0.953), Vector2(0.022, 0.995), Vector2(0.066, 0.985), Vector2(0.213, 0.801), Vector2(0.359, 0.694)],
]
