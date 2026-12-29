## Von tools/impostor/bake.gd geschrieben – nicht von Hand ändern.
const RECT := Vector4(-0.104, 5.413, 6.554, 12.865)   # Zelle im Kamera-Raum: Mitte, Größe (m)
const VIEWS := 3
const GRID := Vector2(7, 1)
const KINDS := 1
const CUT := 0.80   # m – Schnitthöhe
## Stamm am Schnitt je Wuchsart und Drehung: Mitte, Halbmesser (m)
const CUTS: Array[Vector2] = [Vector2(-0.107, 0.553), Vector2(-0.120, 0.521), Vector2(0.302, 0.987)]
## Entasteter Stamm (letzte Spalte): linker Rand des Streifens in der Zelle (0…1)
const STRIPS := []
const TOPS := [13.01]   # m – Stammhöhe je Wuchsart
## Stammlinie je Wuchsart und Drehung, 9 Punkte vom Schnitt bis zur Spitze: Mitte, Halbmesser (m)
const SPINE_N := 9
const SPINE: Array[Vector2] = [Vector2(-0.053, 0.433), Vector2(-0.069, 0.348), Vector2(-0.021, 0.297), Vector2(0.084, 0.248), Vector2(0.275, 0.202), Vector2(0.511, 0.157), Vector2(0.674, 0.113), Vector2(0.648, 0.069), Vector2(0.454, 0.026), Vector2(-0.061, 0.433), Vector2(-0.311, 0.348), Vector2(-0.654, 0.297), Vector2(-0.975, 0.248), Vector2(-1.242, 0.202), Vector2(-1.421, 0.157), Vector2(-1.515, 0.113), Vector2(-1.490, 0.069), Vector2(-1.437, 0.026), Vector2(0.113, 0.433), Vector2(0.381, 0.348), Vector2(0.676, 0.297), Vector2(0.891, 0.248), Vector2(0.967, 0.202), Vector2(0.910, 0.157), Vector2(0.842, 0.113), Vector2(0.841, 0.069), Vector2(0.983, 0.026)]
## Je Wuchsart waagerechte Streifen von oben nach unten: links, rechts (0…1)
const BANDS := [
	[Vector2(0.567, 0.666), Vector2(0.241, 0.713), Vector2(0.166, 0.787), Vector2(0.159, 0.820), Vector2(0.090, 0.832), Vector2(0.086, 0.876), Vector2(0.020, 0.873), Vector2(0.076, 0.842), Vector2(0.040, 0.993), Vector2(0.034, 0.968), Vector2(0.002, 0.908), Vector2(0.216, 0.904), Vector2(0.238, 0.754), Vector2(0.365, 0.731)],
]
