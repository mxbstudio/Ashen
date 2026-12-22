## Der sichere Hain hinter dem Lager und der Bach (nur Daten, keine Logik). Alles Übrige vor der Mauer: outland.gd.
class_name ZoneDefs
extends RefCounted

## Der Hain hinter dem Lager (Süden): sicher hinter der Mauer, immer „hell“, kein Fackelpfahl.
## Bäume und Pilzstellen legt world.gd an (_back_grove, BACK_FOOD); hier nur die Daten für die Einteilung.
const GROVE := {"id": "hain", "name": "Grove behind the Camp", "center": Vector3(0, 0, 36),
		"trees": 1, "rocks": 0, "food": [Vector3.ZERO]}
const GROVE_MIN_Z := 31.0          # nur Bäume südlich davon gehören zum Hain (55. Chat: Hain 35 m näher)



# --- Bach (22. Chat: Arbeit vor der Mauer) ------------------------------------
## Im Lager fließt der Bach gerade bei x = 41 (world.STREAM_X) von der Mauer bis zum Südrand.
## Draußen entspringt er zwischen Felsen im Nordosten: Punkte (x, z) von der Mauer nach Norden.
const STREAM_IN_X := 41.0
const STREAM_IN_Z := Vector2(-10.5, 76.0)
const STREAM_OUT := [Vector2(41, -13.5), Vector2(42.5, -22), Vector2(45.6, -31), Vector2(45.8, -45),
		Vector2(44.6, -57), Vector2(46.0, -70), Vector2(46.2, -92)]
const STREAM_OUT_HALF := 1.0       # halbe Breite draußen (etwas schmaler als im Lager)


## Nächster Punkt auf dem Bach (drinnen oder draußen) zu p.
static func stream_nearest(p: Vector3) -> Vector3:
	var best := Vector3(STREAM_IN_X, 0, clampf(p.z, STREAM_IN_Z.x, STREAM_IN_Z.y))
	var bd := Vector2(best.x - p.x, best.z - p.z).length()
	var q := Vector2(p.x, p.z)
	for i in STREAM_OUT.size() - 1:
		var a: Vector2 = STREAM_OUT[i]
		var b: Vector2 = STREAM_OUT[i + 1]
		var c := Geometry2D.get_closest_point_to_segment(q, a, b)
		var d := c.distance_to(q)
		if d < bd:
			bd = d
			best = Vector3(c.x, 0, c.y)
	return best


## Abstand zum Bach draußen (vor der Mauer); groß, wenn weit weg.
static func stream_out_dist(p: Vector3) -> float:
	var q := Vector2(p.x, p.z)
	var bd := INF
	for i in STREAM_OUT.size() - 1:
		bd = minf(bd, Geometry2D.get_closest_point_to_segment(q, STREAM_OUT[i], STREAM_OUT[i + 1]).distance_to(q))
	return bd
