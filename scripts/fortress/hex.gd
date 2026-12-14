## Wabenraster: Sechsecke, eine Seite parallel zur Mauer. Zwei Größen (55. Chat, Wunsch Max):
## - klein (Config.hex_radius, 2 m von Mitte zu Mitte): drinnen im Dorf – Gebäude belegen mehrere Waben, eine freie
##   Wabenreihe dazwischen ist der Weg; später auch die Reichweitenanzeige um den Helden (ein Ring = 2 m).
## - groß (Config.pit_hex_radius, 6 m = Lichtkreis): draußen vor der Mauer für Feuerstellen; die Palisaden sind die
##   Seiten dieser Sechsecke. Die Spalte x = 0 geht durchs Tor, in einem Teil der Spalten liegt die Mitte genau auf der
##   Mauerseite (Randwabe, halbiert).
## Alle Lagen sind Weltpositionen (das Lager liegt im Ursprung).
class_name Hex

const WALL_IN := -10.5             # Innenseite der Mauer (world.WALL_Z + WALL_THICK / 2)
const WALL_OUT := -13.5            # Außenseite


static func radius() -> float:
	return Config.hex_radius


## Höhe einer Wabe (Seite zu Seite) = Abstand zweier Nachbarn.
static func height(R := Config.hex_radius) -> float:
	return R * sqrt(3.0)


## Nachbarn der Wabe c (Mitten).
static func ring(c: Vector3, R := Config.hex_radius) -> Array:
	var out := []
	for k in 6:
		out.append(spot(c, 30.0 + 60.0 * k, height(R)))
	return out


## Liegt p drinnen (südlich der Mauermitte)?
static func is_inside(p: Vector3) -> bool:
	return p.z > -12.0


## Mitte der Wabe, in der p liegt.
static func center(p: Vector3, R := Config.hex_radius) -> Vector3:
	var z0 := WALL_IN + height(R) / 2.0 if is_inside(p) else WALL_OUT
	var q := (2.0 / 3.0 * p.x) / R
	var r := (-p.x / 3.0 + sqrt(3.0) / 3.0 * (p.z - z0)) / R
	var s := -q - r
	var rq := roundf(q)
	var rr := roundf(r)
	var rs := roundf(s)
	if absf(rq - q) > absf(rr - r) and absf(rq - q) > absf(rs - s):
		rq = -rr - rs
	elif absf(rr - r) > absf(rs - s):
		rr = -rq - rs
	var c := Vector3(R * 1.5 * rq, 0, z0 + R * sqrt(3.0) * (rr + rq / 2.0))
	# Randwabe: die andere Hälfte liegt in der Mauer – p gehört dann zur Wabe auf seiner Seite
	if is_inside(p) != is_inside(c):
		c.z += height(R) * (1.0 if is_inside(p) else -1.0)
	return c


## Große Wabe der Feuerstellen draußen.
static func pit_center(p: Vector3) -> Vector3:
	return center(p, Config.pit_hex_radius)


## Wird die Wabe von der Mauer halbiert?
static func is_half(c: Vector3) -> bool:
	return absf(c.z - WALL_IN) < 0.1 or absf(c.z - WALL_OUT) < 0.1


## Gleicher Schlüssel für dieselbe Wabe (Mitte auf 0,1 m gerundet).
static func key(c: Vector3) -> Vector2i:
	return Vector2i(roundi(c.x * 10.0), roundi(c.z * 10.0))


## Die sechs Ecken der Wabe um c (x/z), gegen den Uhrzeiger ab Osten.
static func corners(c: Vector3, R := Config.hex_radius) -> Array:
	var out := []
	for i in 6:
		var a := TAU * i / 6.0
		out.append(Vector2(c.x, c.z) + Vector2(cos(a), sin(a)) * R)
	return out


## Liegt p auf der Seite der Mauer, zu der die Wabe c gehört (mit Abstand m zur Mauer)?
static func on_side(c: Vector3, p: Vector3, m := 0.3) -> bool:
	return p.z >= WALL_IN + m if is_inside(c) else p.z <= WALL_OUT - m


## Punkt in der Wabe: Richtung (Grad, 0 = Osten, 90 = Süden) und Abstand von der Mitte.
static func spot(c: Vector3, deg: float, d: float) -> Vector3:
	var a := deg_to_rad(deg)
	return c + Vector3(cos(a), 0, sin(a)) * d


## Alle (kleinen) Wabenmitten drinnen im Rechteck (x0, z0, x1, z1), Randwaben mitgezählt.
static func centers_in(x0: float, z0: float, x1: float, z1: float) -> Array:
	var out := []
	var R := radius()
	var H := height()
	var q0 := ceili(x0 / (1.5 * R) - 0.01)
	var q1 := floori(x1 / (1.5 * R) + 0.01)
	for q in range(q0, q1 + 1):
		var x := 1.5 * R * q
		var z := WALL_IN + (H / 2.0 if q % 2 == 0 else 0.0)
		z += maxf(0.0, ceilf((z0 - z) / H - 0.01)) * H
		while z <= z1 + 0.01:
			out.append(Vector3(x, 0, z))
			z += H
	return out
