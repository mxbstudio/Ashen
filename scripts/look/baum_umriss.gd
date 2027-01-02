## Von tools/impostor/bake.gd geschrieben – nicht von Hand ändern. Alles je Baumart.
const VIEWS := 3
const GRID := Vector2(4, 2)
const CUT := 0.80   # m – Schnitthöhe
const SPINE_N := 9
## Zelle im Kamera-Raum: Mitte, Größe (m)
const RECTS: Array[Vector4] = [Vector4(-0.091, 6.093, 6.222, 14.457), Vector4(0.077, 5.575, 3.309, 12.670), Vector4(-0.008, 5.056, 6.479, 13.093), Vector4(-0.104, 5.413, 6.554, 12.865), Vector4(0.224, 2.826, 8.659, 7.354), Vector4(0.023, 1.721, 2.770, 5.096)]
const TOPS := [15.1879, 13.7498, 5.5917, 13.0128, 4.4948, 4.3555]   # m – Stammhöhe
## Entasteter Stamm (letzte Spalte): linker Rand des Streifens in der Zelle (0…1)
const STRIPS := [
	[0.2870, 0.3056, 0.1996],
	[0.1724, 0.2759, 0.2280],
	[0.2604, 0.2160, 0.2899],
	[0.2943, 0.1667, 0.3314],
	[0.0811, 0.3827, 0.2043],
	[0.2420, 0.3037, 0.1849],
]
## Stammlinie je Drehung, SPINE_N Punkte vom Schnitt bis zur Spitze: Mitte, Halbmesser (m)
const SPINE := [
	[Vector2(0.045, 0.498), Vector2(0.224, 0.400), Vector2(0.412, 0.342), Vector2(0.480, 0.287), Vector2(0.458, 0.234), Vector2(0.378, 0.182), Vector2(0.251, 0.131), Vector2(0.199, 0.080), Vector2(0.268, 0.030), Vector2(-0.005, 0.498), Vector2(-0.033, 0.400), Vector2(-0.050, 0.342), Vector2(0.047, 0.287), Vector2(0.170, 0.234), Vector2(0.331, 0.182), Vector2(0.573, 0.131), Vector2(0.827, 0.080), Vector2(1.068, 0.030), Vector2(-0.040, 0.498), Vector2(-0.190, 0.400), Vector2(-0.362, 0.342), Vector2(-0.526, 0.287), Vector2(-0.628, 0.234), Vector2(-0.709, 0.182), Vector2(-0.824, 0.131), Vector2(-1.026, 0.080), Vector2(-1.336, 0.030)],
	[Vector2(-0.018, 0.297), Vector2(-0.003, 0.239), Vector2(0.027, 0.204), Vector2(0.043, 0.171), Vector2(0.005, 0.140), Vector2(-0.163, 0.108), Vector2(-0.407, 0.078), Vector2(-0.549, 0.048), Vector2(-0.607, 0.018), Vector2(0.014, 0.297), Vector2(0.052, 0.239), Vector2(0.069, 0.204), Vector2(0.039, 0.171), Vector2(0.036, 0.140), Vector2(0.121, 0.108), Vector2(0.281, 0.078), Vector2(0.418, 0.048), Vector2(0.580, 0.018), Vector2(0.004, 0.297), Vector2(-0.048, 0.239), Vector2(-0.096, 0.204), Vector2(-0.081, 0.171), Vector2(-0.041, 0.140), Vector2(0.041, 0.108), Vector2(0.126, 0.078), Vector2(0.132, 0.048), Vector2(0.027, 0.018)],
	[Vector2(-0.113, 0.670), Vector2(-0.302, 0.603), Vector2(-0.540, 0.559), Vector2(-0.752, 0.525), Vector2(-0.835, 0.493), Vector2(-0.755, 0.463), Vector2(-0.578, 0.433), Vector2(-0.338, 0.403), Vector2(-0.159, 0.374), Vector2(0.045, 0.670), Vector2(0.122, 0.603), Vector2(0.157, 0.559), Vector2(0.121, 0.525), Vector2(-0.040, 0.493), Vector2(-0.272, 0.463), Vector2(-0.524, 0.433), Vector2(-0.781, 0.403), Vector2(-0.982, 0.374), Vector2(0.068, 0.670), Vector2(0.180, 0.603), Vector2(0.383, 0.559), Vector2(0.631, 0.525), Vector2(0.875, 0.493), Vector2(1.027, 0.463), Vector2(1.102, 0.433), Vector2(1.118, 0.403), Vector2(1.141, 0.374)],
	[Vector2(-0.053, 0.433), Vector2(-0.069, 0.348), Vector2(-0.021, 0.297), Vector2(0.084, 0.248), Vector2(0.275, 0.202), Vector2(0.511, 0.157), Vector2(0.674, 0.113), Vector2(0.648, 0.069), Vector2(0.454, 0.026), Vector2(-0.061, 0.433), Vector2(-0.311, 0.348), Vector2(-0.654, 0.297), Vector2(-0.975, 0.248), Vector2(-1.242, 0.202), Vector2(-1.421, 0.157), Vector2(-1.515, 0.113), Vector2(-1.490, 0.069), Vector2(-1.437, 0.026), Vector2(0.113, 0.433), Vector2(0.381, 0.348), Vector2(0.676, 0.297), Vector2(0.891, 0.248), Vector2(0.967, 0.202), Vector2(0.910, 0.157), Vector2(0.842, 0.113), Vector2(0.841, 0.069), Vector2(0.983, 0.026)],
	[Vector2(-0.187, 0.379), Vector2(-0.348, 0.334), Vector2(-0.526, 0.302), Vector2(-0.700, 0.272), Vector2(-0.869, 0.232), Vector2(-1.060, 0.164), Vector2(-1.629, 0.105), Vector2(-2.296, 0.066), Vector2(-2.838, 0.025), Vector2(-0.248, 0.379), Vector2(-0.324, 0.334), Vector2(-0.264, 0.302), Vector2(-0.008, 0.272), Vector2(0.591, 0.232), Vector2(1.797, 0.164), Vector2(2.931, 0.105), Vector2(3.381, 0.066), Vector2(3.211, 0.025), Vector2(0.435, 0.379), Vector2(0.672, 0.334), Vector2(0.791, 0.302), Vector2(0.708, 0.272), Vector2(0.278, 0.232), Vector2(-0.737, 0.164), Vector2(-1.302, 0.105), Vector2(-1.085, 0.066), Vector2(-0.372, 0.025)],
	[Vector2(-0.037, 0.092), Vector2(-0.058, 0.077), Vector2(-0.048, 0.065), Vector2(-0.021, 0.054), Vector2(0.016, 0.044), Vector2(0.054, 0.034), Vector2(0.089, 0.025), Vector2(0.115, 0.016), Vector2(0.143, 0.007), Vector2(0.077, 0.092), Vector2(0.152, 0.077), Vector2(0.218, 0.065), Vector2(0.268, 0.054), Vector2(0.285, 0.044), Vector2(0.267, 0.034), Vector2(0.219, 0.025), Vector2(0.157, 0.016), Vector2(0.081, 0.007), Vector2(-0.040, 0.092), Vector2(-0.094, 0.077), Vector2(-0.170, 0.065), Vector2(-0.247, 0.054), Vector2(-0.301, 0.044), Vector2(-0.321, 0.034), Vector2(-0.308, 0.025), Vector2(-0.272, 0.016), Vector2(-0.224, 0.007)],
]
## Waagerechte Streifen von oben nach unten: links, rechts (0…1)
const BANDS := [
	[Vector2(0.251, 0.735), Vector2(0.210, 0.757), Vector2(0.215, 0.787), Vector2(0.156, 0.827), Vector2(0.109, 0.910), Vector2(0.098, 0.912), Vector2(0.066, 0.907), Vector2(0.080, 0.974), Vector2(0.128, 0.910), Vector2(0.005, 0.953), Vector2(0.022, 0.995), Vector2(0.066, 0.985), Vector2(0.213, 0.801), Vector2(0.359, 0.694)],
	[Vector2(0.192, 0.738), Vector2(0.159, 0.776), Vector2(0.100, 0.814), Vector2(0.031, 0.789), Vector2(0.079, 0.816), Vector2(0.134, 0.820), Vector2(0.123, 0.839), Vector2(0.094, 0.845), Vector2(0.077, 0.883), Vector2(0.090, 0.841), Vector2(0.082, 0.891), Vector2(0.125, 0.885), Vector2(0.102, 0.969), Vector2(0.096, 0.877)],
	[Vector2(0.480, 0.635), Vector2(0.172, 0.669), Vector2(0.135, 0.816), Vector2(0.140, 0.821), Vector2(0.099, 0.884), Vector2(0.015, 0.946), Vector2(0.009, 0.959), Vector2(0.081, 0.934), Vector2(0.040, 0.990), Vector2(0.014, 0.990), Vector2(0.016, 0.971), Vector2(0.016, 0.964), Vector2(0.127, 0.814), Vector2(0.312, 0.698)],
	[Vector2(0.567, 0.666), Vector2(0.241, 0.713), Vector2(0.166, 0.787), Vector2(0.159, 0.820), Vector2(0.090, 0.832), Vector2(0.086, 0.876), Vector2(0.020, 0.873), Vector2(0.076, 0.842), Vector2(0.040, 0.993), Vector2(0.034, 0.968), Vector2(0.002, 0.908), Vector2(0.216, 0.904), Vector2(0.238, 0.754), Vector2(0.365, 0.731)],
	[Vector2(0.221, 0.493), Vector2(0.197, 0.510), Vector2(0.112, 0.513), Vector2(0.091, 0.906), Vector2(0.103, 0.959), Vector2(0.275, 0.964), Vector2(0.105, 0.985), Vector2(0.010, 0.993), Vector2(0.001, 0.982), Vector2(0.027, 0.718), Vector2(0.263, 0.755), Vector2(0.296, 0.715), Vector2(0.297, 0.607), Vector2(0.378, 0.527)],
	[Vector2(0.418, 0.587), Vector2(0.317, 0.655), Vector2(0.228, 0.728), Vector2(0.189, 0.751), Vector2(0.187, 0.767), Vector2(0.139, 0.817), Vector2(0.137, 0.831), Vector2(0.167, 0.858), Vector2(0.066, 0.929), Vector2(0.053, 0.856), Vector2(0.034, 0.977), Vector2(0.037, 0.977), Vector2(0.082, 0.918), Vector2(0.242, 0.788)],
]


## Wo im Atlas die Rinde eines Stammstücks liegt (shaders/rundholz.gdshader: strip); mid = SPINE dort, h0 bis h1 = Höhe (m).
static func bark(kind: int, view: int, mid: Vector2, h0: float, h1: float) -> Vector4:
	var r := RECTS[kind]
	var u: float = VIEWS + view % 2 * 0.5 + (mid.x - r.x) / r.z + 0.5 - STRIPS[kind][view]
	var v := view / 2 + 0.5 + r.y / r.w
	return Vector4(u / GRID.x, mid.y / r.z / GRID.x, (v - h0 * 0.8165 / r.w) / GRID.y, (v - h1 * 0.8165 / r.w) / GRID.y)
