## Von tools/impostor/bake.gd geschrieben – nicht von Hand ändern.
const RECT := Vector4(0.023, 1.721, 2.770, 5.096)   # Zelle im Kamera-Raum: Mitte, Größe (m)
const VIEWS := 3
const GRID := Vector2(7, 1)
const KINDS := 1
const CUT := 0.80   # m – Schnitthöhe
## Stamm am Schnitt je Wuchsart und Drehung: Mitte, Halbmesser (m)
const CUTS: Array[Vector2] = [Vector2(-0.125, 0.579), Vector2(0.077, 0.794), Vector2(-0.056, 0.408)]
## Entasteter Stamm (letzte Spalte): linker Rand des Streifens in der Zelle (0…1)
const STRIPS := []
const TOPS := [4.36]   # m – Stammhöhe je Wuchsart
## Stammlinie je Wuchsart und Drehung, 9 Punkte vom Schnitt bis zur Spitze: Mitte, Halbmesser (m)
const SPINE_N := 9
const SPINE: Array[Vector2] = [Vector2(-0.037, 0.092), Vector2(-0.058, 0.077), Vector2(-0.048, 0.065), Vector2(-0.021, 0.054), Vector2(0.016, 0.044), Vector2(0.054, 0.034), Vector2(0.089, 0.025), Vector2(0.115, 0.016), Vector2(0.143, 0.007), Vector2(0.077, 0.092), Vector2(0.152, 0.077), Vector2(0.218, 0.065), Vector2(0.268, 0.054), Vector2(0.285, 0.044), Vector2(0.267, 0.034), Vector2(0.219, 0.025), Vector2(0.157, 0.016), Vector2(0.081, 0.007), Vector2(-0.040, 0.092), Vector2(-0.094, 0.077), Vector2(-0.170, 0.065), Vector2(-0.247, 0.054), Vector2(-0.301, 0.044), Vector2(-0.321, 0.034), Vector2(-0.308, 0.025), Vector2(-0.272, 0.016), Vector2(-0.224, 0.007)]
## Je Wuchsart waagerechte Streifen von oben nach unten: links, rechts (0…1)
const BANDS := [
	[Vector2(0.418, 0.587), Vector2(0.317, 0.655), Vector2(0.228, 0.728), Vector2(0.189, 0.751), Vector2(0.187, 0.767), Vector2(0.139, 0.817), Vector2(0.137, 0.831), Vector2(0.167, 0.858), Vector2(0.066, 0.929), Vector2(0.053, 0.856), Vector2(0.034, 0.977), Vector2(0.037, 0.977), Vector2(0.082, 0.918), Vector2(0.242, 0.788)],
]
