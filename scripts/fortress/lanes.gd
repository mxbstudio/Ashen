## Der Dorfweg (30.12., Max: „nur noch einen Weg, der gerade aufs Tor zuläuft“): ein schmaler Pfad mit Platten und Laternen
## am Rand vom Hain über das Feuer zum Tor. fort = die Festung.
class_name Lanes
extends RefCounted

## Mittellinien (x, z). Darauf baut niemand (Config.street_clear), man geht dort so schnell wie auf Kies (paths.gd),
## gezeichnet werden sie in der Aschekarte (ash_map.gd).
const STREETS := [[Vector2(0, -10.5), Vector2(0, 2.5)], [Vector2(0, 8), Vector2(0, 38)]]
const LANTERNS := [Vector3(-1.4, 0, -7), Vector3(1.4, 0, -2.5), Vector3(-1.4, 0, 10), Vector3(1.4, 0, 15.5), Vector3(-1.4, 0, 21),
		Vector3(1.4, 0, 26.5)]
const CLEARING := Vector2(0, -10.5)   # Lichtung vor dem Tor …
const CLEARING_R := 11.0              # … hier steht kein Haus

static var _ways: Array = []       # PackedVector2Array je Weg
static var _dist := {}             # Stelle -> Abstand (die Wabenmitten werden immer wieder gefragt)

var fort: Fortress


func _init(host: Fortress) -> void:
	fort = host


static func ways() -> Array:
	if _ways.is_empty():
		_ways = STREETS.map(func(s): return PackedVector2Array(Outland.World._smooth(s, 3)))
	return _ways


## Abstand der Stelle (x, z) zum nächsten Weg.
static func dist(x: float, z: float) -> float:
	var key := Vector2i(roundi(x * 10.0), roundi(z * 10.0))
	if not _dist.has(key):
		var p := Vector2(x, z)
		var best := INF
		for w in ways():
			for i in w.size() - 1:
				best = minf(best, Geometry2D.get_closest_point_to_segment(p, w[i], w[i + 1]).distance_to(p))
		_dist[key] = best
	return _dist[key]


## Würde ein Baum hier auf einem Weg stehen oder im Bild einen Weg bzw. das Feuer verdecken?
static func in_view(p: Vector3) -> bool:
	return [0.0, 2.1, 4.2, 6.4, 8.5, 10.6].any(func(g):
		var q := p - Vector3(g, 0, g)
		return dist(q.x, q.z) < 1.8 or q.distance_to(Fortress.FIRE_POS) < 4.0)


## Platten im Boden und Laternen am Rand (je Stück Karte ein Mesh).
func lay() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 27
	var parts := {}
	for w in ways():
		var left := 0.0
		for i in w.size() - 1:
			var len: float = w[i].distance_to(w[i + 1])
			while left < len:
				var p: Vector2 = w[i].lerp(w[i + 1], left / len)
				left += 1.5
				if rng.randf() > 0.85:
					continue
				var cell := Vector2i((p / 20.0).floor())
				if not parts.has(cell):
					parts[cell] = Node3D.new()
					fort.add_child(parts[cell])
				slab(parts[cell], p + Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3)), rng.randi() % 99)
			left -= len
	for c in parts:
		MeshMerge.merge(parts[c])
	for p in LANTERNS:
		lit(fort, "pfahl").position = p


## Leuchtet nachts immer (day_night.gd).
static func lit(parent: Node3D, file: String) -> Node3D:
	var l := LookProp.building(file)
	l.add_to_group("way_lamps")
	parent.add_child(l)
	return l


## Versunkene Bodenplatten bei p, seed bestimmt Form und Drehung.
static func slab(parent: Node3D, p: Vector2, seed: int) -> void:
	var look := LookProp.building(["pflaster", "pflaster_2", "pflaster_3"][posmod(seed, 3)])
	var mi: MeshInstance3D = look.get_child(0)
	look.remove_child(mi)
	look.free()
	mi.position = Vector3(p.x, 0.04, p.y)
	mi.rotation.y = seed * 2.4
	parent.add_child(mi)
