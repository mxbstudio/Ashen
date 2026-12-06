## Die Zonen draußen (nur Daten, keine Logik).
## Jede Zone hat einen Platz für einen Fackelpfahl und ein paar Fundstellen in seinem Lichtkreis.
## Die Zone "Leuchtfeuer" nutzt das vorhandene Leuchtfeuer statt eines Fackelpfahls.
## Später (Etappe 2) arbeiten Bewohner nur in Zonen, die hell sind.
class_name ZoneDefs
extends RefCounted

## name: Anzeigename · torch: Platz des Fackelpfahls (null = Leuchtfeuer-Zone)
## center: Mitte der Zone · trees/rocks: so viele Bäume/Felsen liegen zusätzlich rund um die Mitte · food: Pilzstellen
const ZONES := [
	{"id": "west", "name": "Westsenke", "torch": Vector3(-17, 0, -25), "center": Vector3(-17, 0, -25),
		"trees": 6, "rocks": 2, "food": [Vector3(-15, 0, -20), Vector3(-21, 0, -21)]},
	{"id": "east", "name": "Osthain", "torch": Vector3(18, 0, -27), "center": Vector3(18, 0, -27),
		"trees": 6, "rocks": 2, "food": [Vector3(22, 0, -23), Vector3(14, 0, -23)]},
	{"id": "beacon", "name": "Leuchtfeuer", "torch": null, "center": Vector3(0, 0, -50),
		"trees": 6, "rocks": 2, "food": [Vector3(-6, 0, -54), Vector3(-5, 0, -46)]},
	{"id": "moor", "name": "Pilzmoor", "torch": Vector3(-20, 0, -62), "center": Vector3(-20, 0, -62),
		"trees": 6, "rocks": 2, "food": [Vector3(-23, 0, -66), Vector3(-16, 0, -65), Vector3(-24, 0, -59)]},
	{"id": "north", "name": "Nordwald", "torch": Vector3(19, 0, -60), "center": Vector3(19, 0, -60),
		"trees": 6, "rocks": 2, "food": [Vector3(15, 0, -56), Vector3(23, 0, -64)]},
	# 21. Chat (Wunsch Max: Karte etwas größer): vier neue Zonen in den neuen Flanken und hinter der Boss-Arena.
	# Immer HINTEN anhängen (OLD_COUNT): Bäume/Felsen/Pilzstellen werden im Spielstand nach Reihenfolge gespeichert.
	{"id": "aschfeld", "name": "Aschfeld", "torch": Vector3(-38, 0, -32), "center": Vector3(-38, 0, -32),
		"trees": 6, "rocks": 2, "food": [Vector3(-35, 0, -27), Vector3(-42, 0, -36)]},
	{"id": "kraehen", "name": "Krähenhang", "torch": Vector3(38, 0, -36), "center": Vector3(38, 0, -36),
		"trees": 7, "rocks": 1, "food": [Vector3(34, 0, -31), Vector3(42, 0, -40)]},
	{"id": "klippen", "name": "Graue Klippen", "torch": Vector3(37, 0, -82), "center": Vector3(37, 0, -82),
		"trees": 3, "rocks": 5, "food": [Vector3(33, 0, -78)]},
	{"id": "totenhain", "name": "Totenhain", "torch": Vector3(-14, 0, -104), "center": Vector3(-14, 0, -104),
		"trees": 6, "rocks": 2, "food": [Vector3(-18, 0, -99), Vector3(-10, 0, -108), Vector3(-19, 0, -108)]},
]
const OLD_COUNT := 5               # so viele Zonen gab es bis Build #210 (Reihenfolge im Spielstand)

## Der Hain hinter dem Lager (Süden): sicher hinter der Mauer, immer „hell“, kein Fackelpfahl.
## Bäume und Pilzstellen legt world.gd an (_back_grove, BACK_FOOD); hier nur die Daten für die Einteilung.
const GROVE := {"id": "hain", "name": "Hain hinter dem Lager", "torch": null, "center": Vector3(0, 0, 41),
		"trees": 1, "rocks": 0, "food": [Vector3.ZERO]}
const GROVE_MIN_Z := 36.0          # nur Bäume südlich davon gehören zum Hain


## Alle Arbeitsorte für Holzfäller und Sammler: zuerst der sichere Hain, dann die Zonen draußen.
static func all_zones() -> Array:
	return [GROVE] + ZONES


## Pilzstellen, die zu keiner Zone gehören (liegen im Dunkeln – für den Hüter selbst).
## Holz gibt es überall: jeder Baum im Wald ist fällbar.
const LOOSE_FOOD := [Vector3(9, 0, -40), Vector3(-12, 0, -44)]


## Plätze der fällbaren Bäume einer Zone: im Kreis um die Mitte (4,5–6,5 m, also im Fackellicht),
## nicht auf Pilzstellen, nicht auf dem Weg nach Norden und nicht am Kartenrand.
static func tree_spots(z: Dictionary) -> Array:
	var out := []
	var c: Vector3 = z["center"]
	var offset := float(c.x * 0.37 + c.z * 0.11)   # jede Zone etwas anders gedreht
	for i in 12:
		if out.size() >= z["trees"]:
			break
		var a := offset + TAU * i / 12.0
		var r := 4.5 if i % 2 == 0 else 6.5
		var p := c + Vector3(cos(a), 0, sin(a)) * r
		if absf(p.x) > 45.0 or p.z > -15.0 or p.z < -113.0:
			continue
		if absf(p.x - path_x(p.z)) < 2.5:
			continue
		var free := true
		for f in z["food"]:
			if p.distance_to(f) < 2.5:
				free = false
		if free:
			out.append(p)
	return out


## Plätze der extra Felsen einer Zone (Stein): zwischen den Bäumen, 5,5 m von der Mitte.
static func rock_spots(z: Dictionary) -> Array:
	var out := []
	var c: Vector3 = z["center"]
	var offset := float(c.x * 0.37 + c.z * 0.11) + TAU / 24.0
	var taken: Array = tree_spots(z) + z["food"]
	for i in 12:
		if out.size() >= z.get("rocks", 0):
			break
		var a := offset + TAU * (i * 5 % 12) / 12.0
		var p := c + Vector3(cos(a), 0, sin(a)) * 5.5
		if absf(p.x) > 45.0 or p.z > -15.0 or p.z < -113.0 or absf(p.x - path_x(p.z)) < 2.5:
			continue
		var free := true
		for q in taken + out:
			if p.distance_to(q) < 2.2:
				free = false
		if free:
			out.append(p)
	return out


## Der Weg vom Tor nach Norden schlängelt sich leicht (gleiche Formel wie in world.gd).
static func path_x(z: float) -> float:
	return sin(z * 0.08) * 5.0 if z < -37.0 else 0.0


## Alle Fackelplätze (für die Lichtungen im Wald).
static func torch_spots() -> Array:
	var out := []
	for z in ZONES:
		if z["torch"] != null:
			out.append(z["torch"])
	return out


# --- Bach (22. Chat: Arbeit vor der Mauer) ------------------------------------
## Im Lager fließt der Bach gerade bei x = 41 (world.STREAM_X) von der Mauer bis zum Südrand.
## Draußen kommt er vom Ostrand herunter: Punkte (x, z) von der Mauer nach Norden.
const STREAM_IN_X := 41.0
const STREAM_IN_Z := Vector2(-10.5, 46.0)
const STREAM_OUT := [Vector2(41, -13.5), Vector2(42.5, -22), Vector2(45.6, -31), Vector2(45.8, -45),
		Vector2(44.6, -57), Vector2(46.0, -70), Vector2(46.2, -92), Vector2(44.5, -117)]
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
