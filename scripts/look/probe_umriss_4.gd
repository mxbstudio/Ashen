## Von tools/impostor/bake.gd geschrieben – nicht von Hand ändern.
const RECT := Vector4(0.224, 2.826, 8.659, 7.354)   # Zelle im Kamera-Raum: Mitte, Größe (m)
const VIEWS := 3
const GRID := Vector2(7, 1)
const KINDS := 1
const CUT := 0.80   # m – Schnitthöhe
## Stamm am Schnitt je Wuchsart und Drehung: Mitte, Halbmesser (m)
const CUTS: Array[Vector2] = [Vector2(-0.095, 0.473), Vector2(0.119, 1.025), Vector2(0.237, 0.619)]
## Entasteter Stamm (letzte Spalte): linker Rand des Streifens in der Zelle (0…1)
const STRIPS := []
const TOPS := [4.49]   # m – Stammhöhe je Wuchsart
## Stammlinie je Wuchsart und Drehung, 9 Punkte vom Schnitt bis zur Spitze: Mitte, Halbmesser (m)
const SPINE_N := 9
const SPINE: Array[Vector2] = [Vector2(-0.187, 0.379), Vector2(-0.348, 0.334), Vector2(-0.526, 0.302), Vector2(-0.700, 0.272), Vector2(-0.869, 0.232), Vector2(-1.060, 0.164), Vector2(-1.629, 0.105), Vector2(-2.296, 0.066), Vector2(-2.838, 0.025), Vector2(-0.248, 0.379), Vector2(-0.324, 0.334), Vector2(-0.264, 0.302), Vector2(-0.008, 0.272), Vector2(0.591, 0.232), Vector2(1.797, 0.164), Vector2(2.931, 0.105), Vector2(3.381, 0.066), Vector2(3.211, 0.025), Vector2(0.435, 0.379), Vector2(0.672, 0.334), Vector2(0.791, 0.302), Vector2(0.708, 0.272), Vector2(0.278, 0.232), Vector2(-0.737, 0.164), Vector2(-1.302, 0.105), Vector2(-1.085, 0.066), Vector2(-0.372, 0.025)]
## Je Wuchsart waagerechte Streifen von oben nach unten: links, rechts (0…1)
const BANDS := [
	[Vector2(0.221, 0.493), Vector2(0.197, 0.510), Vector2(0.112, 0.513), Vector2(0.091, 0.906), Vector2(0.103, 0.959), Vector2(0.275, 0.964), Vector2(0.105, 0.985), Vector2(0.010, 0.993), Vector2(0.001, 0.982), Vector2(0.027, 0.718), Vector2(0.263, 0.755), Vector2(0.296, 0.715), Vector2(0.297, 0.607), Vector2(0.378, 0.527)],
]
