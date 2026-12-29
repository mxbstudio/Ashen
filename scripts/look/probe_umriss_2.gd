## Von tools/impostor/bake.gd geschrieben – nicht von Hand ändern.
const RECT := Vector4(-0.008, 5.056, 6.479, 13.093)   # Zelle im Kamera-Raum: Mitte, Größe (m)
const VIEWS := 3
const GRID := Vector2(7, 1)
const KINDS := 1
const CUT := 0.80   # m – Schnitthöhe
## Stamm am Schnitt je Wuchsart und Drehung: Mitte, Halbmesser (m)
const CUTS: Array[Vector2] = [Vector2(0.114, 1.214), Vector2(0.101, 1.482), Vector2(-0.081, 1.038)]
## Entasteter Stamm (letzte Spalte): linker Rand des Streifens in der Zelle (0…1)
const STRIPS := []
const TOPS := [5.59]   # m – Stammhöhe je Wuchsart
## Stammlinie je Wuchsart und Drehung, 9 Punkte vom Schnitt bis zur Spitze: Mitte, Halbmesser (m)
const SPINE_N := 9
const SPINE: Array[Vector2] = [Vector2(-0.113, 0.670), Vector2(-0.302, 0.603), Vector2(-0.540, 0.559), Vector2(-0.752, 0.525), Vector2(-0.835, 0.493), Vector2(-0.755, 0.463), Vector2(-0.578, 0.433), Vector2(-0.338, 0.403), Vector2(-0.159, 0.374), Vector2(0.045, 0.670), Vector2(0.122, 0.603), Vector2(0.157, 0.559), Vector2(0.121, 0.525), Vector2(-0.040, 0.493), Vector2(-0.272, 0.463), Vector2(-0.524, 0.433), Vector2(-0.781, 0.403), Vector2(-0.982, 0.374), Vector2(0.068, 0.670), Vector2(0.180, 0.603), Vector2(0.383, 0.559), Vector2(0.631, 0.525), Vector2(0.875, 0.493), Vector2(1.027, 0.463), Vector2(1.102, 0.433), Vector2(1.118, 0.403), Vector2(1.141, 0.374)]
## Je Wuchsart waagerechte Streifen von oben nach unten: links, rechts (0…1)
const BANDS := [
	[Vector2(0.480, 0.635), Vector2(0.172, 0.669), Vector2(0.135, 0.816), Vector2(0.140, 0.821), Vector2(0.099, 0.884), Vector2(0.015, 0.946), Vector2(0.009, 0.959), Vector2(0.081, 0.934), Vector2(0.040, 0.990), Vector2(0.014, 0.990), Vector2(0.016, 0.971), Vector2(0.016, 0.964), Vector2(0.127, 0.814), Vector2(0.312, 0.698)],
]
