## Von tools/impostor/bake.gd geschrieben – nicht von Hand ändern.
const RECT := Vector4(0.077, 5.575, 3.309, 12.670)   # Zelle im Kamera-Raum: Mitte, Größe (m)
const VIEWS := 3
const GRID := Vector2(7, 1)
const KINDS := 1
const CUT := 0.80   # m – Schnitthöhe
## Stamm am Schnitt je Wuchsart und Drehung: Mitte, Halbmesser (m)
const CUTS: Array[Vector2] = [Vector2(-0.021, 0.346), Vector2(0.064, 0.488), Vector2(0.029, 0.371)]
## Entasteter Stamm (letzte Spalte): linker Rand des Streifens in der Zelle (0…1)
const STRIPS := []
const TOPS := [13.75]   # m – Stammhöhe je Wuchsart
## Stammlinie je Wuchsart und Drehung, 9 Punkte vom Schnitt bis zur Spitze: Mitte, Halbmesser (m)
const SPINE_N := 9
const SPINE: Array[Vector2] = [Vector2(-0.018, 0.297), Vector2(-0.003, 0.239), Vector2(0.027, 0.204), Vector2(0.043, 0.171), Vector2(0.005, 0.140), Vector2(-0.163, 0.108), Vector2(-0.407, 0.078), Vector2(-0.549, 0.048), Vector2(-0.607, 0.018), Vector2(0.014, 0.297), Vector2(0.052, 0.239), Vector2(0.069, 0.204), Vector2(0.039, 0.171), Vector2(0.036, 0.140), Vector2(0.121, 0.108), Vector2(0.281, 0.078), Vector2(0.418, 0.048), Vector2(0.580, 0.018), Vector2(0.004, 0.297), Vector2(-0.048, 0.239), Vector2(-0.096, 0.204), Vector2(-0.081, 0.171), Vector2(-0.041, 0.140), Vector2(0.041, 0.108), Vector2(0.126, 0.078), Vector2(0.132, 0.048), Vector2(0.027, 0.018)]
## Je Wuchsart waagerechte Streifen von oben nach unten: links, rechts (0…1)
const BANDS := [
	[Vector2(0.192, 0.738), Vector2(0.159, 0.776), Vector2(0.100, 0.814), Vector2(0.031, 0.789), Vector2(0.079, 0.816), Vector2(0.134, 0.820), Vector2(0.123, 0.839), Vector2(0.094, 0.845), Vector2(0.077, 0.883), Vector2(0.090, 0.841), Vector2(0.082, 0.891), Vector2(0.125, 0.885), Vector2(0.102, 0.969), Vector2(0.096, 0.877)],
]
