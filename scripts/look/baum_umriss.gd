## Von tools/impostor/bake.gd geschrieben – nicht von Hand ändern.
const RECT := Vector4(0.014, 5.080, 6.299, 12.130)   # Zelle im Kamera-Raum: Mitte, Größe (m)
const VIEWS := 3
const GRID := Vector2(6, 4)
const KINDS := 4
const CUT := 0.80   # m – Schnitthöhe
## Stamm am Schnitt je Wuchsart und Drehung: Mitte, Halbmesser (m)
const CUTS: Array[Vector2] = [Vector2(0.004, 0.394), Vector2(-0.015, 0.381), Vector2(0.020, 0.378), Vector2(-0.057, 0.371), Vector2(0.004, 0.355), Vector2(-0.021, 0.368), Vector2(0.110, 0.493), Vector2(-0.153, 0.499), Vector2(0.052, 0.461), Vector2(-0.069, 0.339), Vector2(-0.002, 0.317), Vector2(0.027, 0.320)]
## Je Wuchsart waagerechte Streifen von oben nach unten: links, rechts (0…1)
const BANDS := [
	[Vector2(0.286, 0.760), Vector2(0.189, 0.845), Vector2(0.189, 0.840), Vector2(0.164, 0.803), Vector2(0.080, 0.925), Vector2(0.082, 0.919), Vector2(0.026, 0.900), Vector2(0.027, 0.905), Vector2(0.012, 0.858), Vector2(0.059, 0.847), Vector2(0.358, 0.795), Vector2(0.352, 0.635), Vector2(0.312, 0.692), Vector2(0.330, 0.690)],
	[Vector2(0.250, 0.785), Vector2(0.284, 0.808), Vector2(0.205, 0.765), Vector2(0.213, 0.854), Vector2(0.133, 0.927), Vector2(0.120, 0.989), Vector2(0.070, 0.974), Vector2(0.112, 0.902), Vector2(0.139, 0.848), Vector2(0.367, 0.706), Vector2(0.357, 0.644), Vector2(0.382, 0.604), Vector2(0.333, 0.682), Vector2(0.314, 0.654)],
	[Vector2(1.000, 0.000), Vector2(1.000, 0.000), Vector2(1.000, 0.000), Vector2(0.322, 0.350), Vector2(0.216, 0.849), Vector2(0.258, 0.895), Vector2(0.036, 0.840), Vector2(0.143, 0.846), Vector2(0.119, 0.862), Vector2(0.152, 0.785), Vector2(0.151, 0.717), Vector2(0.328, 0.724), Vector2(0.287, 0.665), Vector2(0.287, 0.723)],
	[Vector2(1.000, 0.000), Vector2(0.309, 0.709), Vector2(0.266, 0.703), Vector2(0.249, 0.732), Vector2(0.220, 0.836), Vector2(0.155, 0.847), Vector2(0.106, 0.895), Vector2(0.016, 0.851), Vector2(0.016, 0.861), Vector2(0.120, 0.807), Vector2(0.337, 0.748), Vector2(0.364, 0.629), Vector2(0.351, 0.658), Vector2(0.351, 0.634)],
]
