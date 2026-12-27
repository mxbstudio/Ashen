## Wege und Gassen im Dorf (27.12., Max: der Weg war „zu eintönig und groß“): schmale, gewundene Trampelpfade mit Platten
## und Laternen am Rand, dazu Brücken, Bögen und Leinen zwischen Häusern, die eng beieinander stehen. fort = die Festung.
class_name Lanes
extends RefCounted

## Mittellinien (x, z). Darauf baut niemand (Config.street_clear), man geht dort so schnell wie auf Kies (paths.gd),
## gezeichnet werden sie in der Aschekarte (ash_map.gd).
const STREETS := [[Vector2(0, -10.5), Vector2(-0.8, -5), Vector2(0.6, -1), Vector2(-0.5, 2.5)],
		[Vector2(-1.5, 8), Vector2(-1, 12), Vector2(1.8, 17), Vector2(1, 23), Vector2(-2, 29), Vector2(0, 38)],
		[Vector2(3, 5.5), Vector2(9, 3.6), Vector2(15, 4.6), Vector2(21, 2.5), Vector2(29, 5), Vector2(33, 14), Vector2(31, 28),
			Vector2(34, 45), Vector2(32, 62), Vector2(33, 74)],
		[Vector2(-3, 5), Vector2(-9, 6.6), Vector2(-15, 4.4), Vector2(-22, 6.5), Vector2(-30, 4), Vector2(-33, 14), Vector2(-31, 28),
			Vector2(-34, 45), Vector2(-32, 62), Vector2(-33, 74)],
		[Vector2(-31, 28), Vector2(-22, 26.5), Vector2(-12, 28.8), Vector2(-2, 29), Vector2(9, 27.2), Vector2(20, 29.2), Vector2(31, 28)]]
const LANTERNS := [Vector3(-2.6, 0, -7), Vector3(3.2, 0, -4.5), Vector3(-3.4, 0, 9), Vector3(9.5, 0, 5.4), Vector3(-15, 0, 6.1),
		Vector3(3.2, 0, 19), Vector3(22, 0, 4.2), Vector3(-27, 0, 7), Vector3(-0.6, 0, 27), Vector3(-29, 0, 27), Vector3(29.4, 0, 26.6)]
const CLEARING := Vector2(0, -10.5)   # Lichtung vor dem Tor …
const CLEARING_R := 11.0              # … hier steht kein Haus

static var _ways: Array = []       # PackedVector2Array je Weg
static var _dist := {}             # Stelle -> Abstand (die Wabenmitten werden immer wieder gefragt)

var fort: Fortress
var _links: Node3D
var _links_for := 0                # Prüfsumme der Häuser, für die sie stehen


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
				if rng.randf() > (0.8 if p.y < 30.0 else 0.4):
					continue
				var slab: MeshInstance3D = LookProp.building(["pflaster", "pflaster_2", "pflaster_3"][rng.randi() % 3]).get_child(0)
				slab.get_parent().free.call_deferred()
				slab.get_parent().remove_child(slab)
				slab.position = Vector3(p.x + rng.randf_range(-0.3, 0.3), 0.04, p.y + rng.randf_range(-0.3, 0.3))
				slab.rotation.y = rng.randf() * TAU
				var cell := Vector2i((p / 20.0).floor())
				if not parts.has(cell):
					parts[cell] = Node3D.new()
					fort.add_child(parts[cell])
				parts[cell].add_child(slab)
			left -= len
	for c in parts:
		MeshMerge.merge(parts[c])
	for p in LANTERNS:
		_lit(fort, "pfahl").position = p


## Leuchtet nachts immer (day_night.gd).
func _lit(parent: Node3D, file: String) -> Node3D:
	var l := LookProp.building(file)
	l.add_to_group("way_lamps")
	parent.add_child(l)
	return l


## Verbindungen über den Gassen: wo sich zwei Mauern auf Gassenbreite gegenüberstehen. Neu nur, wenn sich ein Haus ändert.
func link_houses() -> void:
	var walls := []                 # [x0, z0, x1, z1, Höhe, Art]
	for b in fort.buildings:
		if b.built and b.kind != "house" and BuildingData.is_slim(b.kind):
			walls.append(BuildingData.walls(b.kind, b.position)[0] + [_height(b), b.kind])
	for h in fort.huts:
		var s: Vector2 = h.half_size()
		walls.append([h.position.x - s.x, h.position.z - s.y, h.position.x + s.x, h.position.z + s.y, _height(h), "house"])
	if hash(walls) == _links_for:
		return
	_links_for = hash(walls)
	if _links:
		_links.queue_free()
	_links = Node3D.new()
	fort.add_child(_links)
	for i in walls.size():
		for j in range(i + 1, walls.size()):
			for k in 2:                 # 0 = nebeneinander (x), 1 = hintereinander (z)
				var a: Array = walls[i]
				var b: Array = walls[j]
				if a[k] > b[k]:
					a = walls[j]
					b = walls[i]
				var gap: float = b[k] - a[k + 2]
				var lo := maxf(a[1 - k], b[1 - k])
				var hi := minf(a[3 - k], b[3 - k])
				if gap > 1.2 and gap < 2.9 and hi - lo > 1.4:
					_link(k, (a[k + 2] + b[k]) / 2.0, (lo + hi) / 2.0, gap, minf(a[4], b[4]), a[5] in ["charcoal", "sawmill"] or b[5] in ["charcoal", "sawmill"])


func _link(k: int, mid: float, side: float, gap: float, low: float, simple: bool) -> void:
	var p := Vector3(side, 0, mid) if k == 1 else Vector3(mid, 0, side)
	var kinds := ["leine", "schwibbogen", "bruecke"]
	var n := posmod(int(floorf(p.x * 7.0 + p.z * 13.0)), 3 if k == 0 and low > 5.4 else 2)
	var l := _lit(_links, kinds[0 if simple else n])
	l.position = p
	l.rotation.y = k * PI / 2.0
	l.scale.x = clampf((gap + 1.1) / 2.9, 0.8, 1.35)


static func _height(b: Node3D) -> float:
	return b.look.get_child(0).mesh.get_aabb().end.y if is_instance_valid(b.look) else 3.0
