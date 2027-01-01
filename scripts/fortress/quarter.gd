## Zusammengewachsene Häuser (30.12., Max: „automatisch neue Formen, Durchgänge und Höfe“). Alles folgt nur aus der Lage:
## Wand an Wand werden Dach und Hausrat an der gemeinsamen Wand abgeschnitten, eine Lücke wird zum Torhaus, die verbaute
## Tür einer Ecke zum Treppenturm, ein von drei Seiten umbauter Platz zum Hof mit Mauer und Bogentor. fort = die Festung.
class_name Quarter
extends RefCounted

const TOUCH := 0.06                # m – so genau stehen zwei Häuser Wand an Wand
const CORNER := 1.0                # m – so viel einer Türseite darf ein Nachbar verdecken (an der Ecke, neben der Tür)
const GATE := 2.5                  # m – so breit rastet ein Durchgang ein, und so viel bleibt vor jeder Haustür frei …
const GATE_MAX := 3.1              # … und bis hierhin wird aus einer Lücke ein Torhaus
const OPEN_FRONT := ["kitchen", "infirmary"]   # Tische und Betten stehen vor der Tür: kein Haus davor
const CELL := 0.5                  # m – Feld für Höfe und Ausgänge
const YARD_MIN := 14.0             # m² – ab hier ist es ein Hof …
const YARD_TREE := 26.0            # … und ab hier mit Baum statt Brunnen
const YARD_REACH := 18             # Felder: so weit weg darf die Mauer gegenüber stehen
const SIDES := [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]

var fort: Fortress
var walls: Array = []              # [x0, z0, x1, z1]: Hofmauern, Treppentürme, Hofbäume (fest, construction._solid)
var _root: Node3D
var _for := 0                      # Prüfsumme der Häuser, für die alles steht
var _run := 0


func _init(host: Fortress) -> void:
	fort = host


## Alle Gebäude und Flügel im Dorf als [Mauern, Tür nach +x, Gebäude, wächst mit].
func plots() -> Array:
	return fort.construction.parts().filter(func(b): return b.kind != "gatework" and Hex.is_inside(b.position)).map(
			func(b): return [BuildingData.walls(b.position, b.faces), b.faces, b, b.kind in BuildingData.JOINS])


## Abstand zweier Mauern in x und z (negativ = so weit überlappen sie sich in dieser Richtung).
static func gap(a: Rect2, b: Rect2) -> Vector2:
	return (a.position - b.end).max(b.position - a.end)


## Stehen sie Wand an Wand?
static func _joined(a: Rect2, b: Rect2) -> bool:
	var g := gap(a, b)
	return absf(maxf(g.x, g.y)) < TOUCH and minf(g.x, g.y) < -CORNER + TOUCH


## Wo man das Haus h betritt: [Stelle, Fuß des Treppenturms oder INF]; [] = die Tür ist verbaut.
static func door(h: Array, all: Array, kind: String) -> Array:
	var r: Rect2 = h[0]
	var k := 0 if h[1] else 1
	var hidden := 0.0
	var n: Array = []
	for o in all:
		var g := gap(r, o[0])
		if o[0] != r and absf(o[0].position[k] - r.end[k]) < TOUCH and g[1 - k] < -TOUCH:
			hidden -= g[1 - k]
			n.append(o)
	if hidden < CORNER + TOUCH:
		return [r.get_center() + (Vector2.RIGHT if h[1] else Vector2.DOWN) * (r.size[k] / 2.0 + 0.6), Vector2.INF]
	if h[1] or n.size() > 1 or not n[0][1] or kind in OPEN_FRONT:
		return []
	var c := Vector2(n[0][0].end.x, r.end.y)   # die Ecke, in der beide Häuser zusammenstoßen
	if c.x > r.end.x + TOUCH or all.any(func(o): return o[0].intersects(Rect2(c + Vector2.ONE * 0.1, Vector2.ONE * 1.4))):
		return []
	return [c + Vector2.ONE * 1.35, c]


## Art des Hauses für door(): Nur vor dem Haupthaus stehen Tische und Betten, nicht vor seinen Flügeln.
static func _front(o: Array) -> String:
	return "" if o[2] is Wing else o[2].kind


## Passen die Mauern eines neuen Hauses hierher? Wand an Wand oder mit Gasse, alle Türen frei, kein Hof ohne Ausgang.
## Ein Flügel (construction.growing) braucht keine eigene Tür, muss aber an seinem Betrieb stehen.
func blocker(kind: String, p: Vector3, fx: bool) -> String:
	var mine := [BuildingData.walls(p, fx), fx, null, kind in BuildingData.JOINS]
	var all := plots()
	var next := []
	var tips := []                 # nur an der Ecke versetzt
	for o in all:
		var g := gap(mine[0], o[0])
		var d := maxf(g.x, g.y)
		var k := 0 if g.x > g.y else 1
		var first: bool = o[1] if o[0].get_center()[k] < mine[0].get_center()[k] else fx   # vorn liegt +x bzw. +z
		var to_door: bool = first == (k == 0) and o[3] and mine[3] and g[1 - k] < 0.0
		if d > (GATE if to_door else BuildingData.LANE) - 0.01:
			continue
		var both: bool = mine[3] and o[3]
		if both and absf(minf(g.x, g.y)) < TOUCH:
			tips.append(o)
			continue
		if not both or not _joined(mine[0], o[0]):
			return "leave a lane to: %s%s" % [o[2].display_name(), " (or build wall to wall)" if both else ""]
		next.append(o)
	for o in tips:                 # geht, wenn ein Haus dazwischen beide verbindet
		if not next.any(func(t): return _joined(t[0], o[0])):
			return "leave a lane to: %s (or build wall to wall)" % o[2].display_name()
	all.append(mine)
	var host := fort.construction.growing
	if host and mine[3] and not next.any(func(o): return o[2] in host.parts()):
		return "a wing must stand wall to wall with its works"
	if mine[3] and host == null and door(mine, all, kind).is_empty():
		return "its door would be blocked"
	for o in next:
		if o[2] is Building and door(o, all, o[2].kind).is_empty():
			return "this would block the door of: %s" % o[2].display_name()
	if next.size() + tips.size() > 1 and _closed(all.map(func(o): return o[0]), mine[0].get_center()):
		return "the yard needs a way out"
	return ""


## Namen der Häuser, mit denen eines an dieser Stelle zusammenwächst (Bauvorschau).
func joins(kind: String, p: Vector3, fx: bool) -> String:
	if not kind in BuildingData.JOINS:
		return ""
	var r := BuildingData.walls(p, fx)
	return ", ".join(plots().filter(func(o): return o[3] and _joined(r, o[0])).map(func(o): return o[2].display_name()))


## Ist im Umkreis von 16 m ein Platz ringsum zugebaut?
static func _closed(rects: Array, c: Vector2) -> bool:
	const N := 64
	var o := (c / CELL).floor() * CELL - Vector2.ONE * N * CELL / 2.0
	var full := PackedByteArray()
	full.resize(N * N)
	for r: Rect2 in rects + [Rect2(-99, Hex.WALL_IN - 9.0, 198, 9)]:
		var a := ((r.position - o - Vector2.ONE * 0.3) / CELL - Vector2.ONE * 0.5).ceil().max(Vector2.ZERO)
		var b := ((r.end - o + Vector2.ONE * 0.3) / CELL - Vector2.ONE * 0.5).floor().min(Vector2.ONE * (N - 1))
		for z in range(int(a.y), int(b.y) + 1):
			for x in range(int(a.x), int(b.x) + 1):
				full[z * N + x] = 1
	var open := PackedInt32Array()
	for i in N:
		for q in [i, i * N, i * N + N - 1, (N - 1) * N + i]:
			if full[q] == 0:
				full[q] = 1
				open.append(q)
	while not open.is_empty():
		var q := open[-1]
		open.remove_at(open.size() - 1)
		var x := q % N
		for s in [q - 1 if x > 0 else q, q + 1 if x < N - 1 else q, q - N if q >= N else q, q + N if q < N * (N - 1) else q]:
			if full[s] == 0:
				full[s] = 1
				open.append(s)
	return full.has(0)


## Türen neu bestimmen und, wenn sich ein Haus geändert hat, alles neu zusammenwachsen lassen (über mehrere Bilder).
func refresh() -> void:
	var all := plots()
	var h := hash(all.map(func(o): return [o[0], o[1], o[2].look.get_instance_id() if is_instance_valid(o[2].look) else 0]))
	if h == _for:
		return
	_for = h
	for o in all:
		if o[3]:
			var d := door(o, all, _front(o))
			o[2].door = Vector3(d[0].x, 0, d[0].y) if d else o[2].position
			o[2].tower = d[1] if d else Vector2.INF
	_run += 1
	_grow(all, _run)


func _grow(all: Array, run: int) -> void:
	var houses: Array = all.filter(func(o): return o[3] and is_instance_valid(o[2].look))
	var tops: Array = houses.map(func(o): return _whole(o[2].look).get_aabb().end.y)
	var t := Time.get_ticks_usec()
	for i in houses.size():
		if not is_instance_valid(houses[i][2].look):
			return
		if _fit(houses, tops, i) and Time.get_ticks_usec() - t > 5000:
			await fort.get_tree().process_frame
			if run != _run:
				return
			t = Time.get_ticks_usec()
	var root := Node3D.new()
	root.visible = false
	fort.add_child(root)
	var fixed: Array = houses.map(func(o): return o[0])   # was einen Hof umschließt
	var solid := []
	var links := []                # Paare von Häusern, die zusammengehören
	for i in houses.size():
		for j in range(i + 1, houses.size()):
			var g := gap(houses[i][0], houses[j][0])
			if maxf(g.x, g.y) < GATE_MAX and minf(g.x, g.y) < 0.0:
				links.append([i, j])
				if maxf(g.x, g.y) > 1.2:
					_span(root, houses, fixed, i, j, minf(tops[i], tops[j]))
	for o in houses:
		if o[2].tower != Vector2.INF:
			var c: Vector2 = o[2].tower
			var hi: float = tops[houses.find(o)]
			var tw := Lanes.lit(root, "eckturm" + ("_2" if hi > 7.0 else ""))
			tw.position = Vector3(c.x + 0.2, 0, c.y + 0.2)
			tw.scale.y = clampf((hi + 1.8) / (10.0 if hi > 7.0 else 8.2), 0.75, 1.0)
			solid.append(Rect2(c, Vector2.ONE * 0.85))
	for group in _groups(links, houses.size()):
		if group.size() > 2:
			await fort.get_tree().process_frame
			if run != _run:
				root.queue_free()
				return
			_yards(root, group.map(func(i): return houses[i][0]), fixed, all, solid)
	walls = solid.map(func(r): return [r.position.x, r.position.y, r.end.x, r.end.y])
	var body := StaticBody3D.new()   # der Held läuft auch nicht hindurch
	for r in solid:
		var box := BoxShape3D.new()
		box.size = Vector3(r.size.x, 2.4, r.size.y)
		var cs := CollisionShape3D.new()
		cs.shape = box
		cs.position = Vector3(r.get_center().x, 1.2, r.get_center().y)
		body.add_child(cs)
	root.add_child(body)
	MeshMerge.merge(root)
	root.visible = true
	if _root:
		_root.queue_free()
	_root = root


# --- Wand an Wand ------------------------------------------------------------------------------------------------

## Das Modell, wie es gebacken wurde (ohne Schnitte).
static func _whole(look: Node3D) -> Mesh:
	return look.get_meta("whole", (look.get_child(0) as MeshInstance3D).mesh)


## Schneidet am Haus i ab, was in seinen Nachbarn hineinragt. Räume als Ebenen [Normale, Abstand], drinnen = darüber.
func _fit(houses: Array, tops: Array, i: int) -> bool:
	var r: Rect2 = houses[i][0]
	var look: Node3D = houses[i][2].look
	var mi: MeshInstance3D = look.get_child(0)
	var rooms := []
	for j in houses.size():
		var o: Rect2 = houses[j][0]
		var g := gap(r, o)
		if j == i or not _joined(r, o):
			continue
		var k := 0 if g.x > g.y else 1
		var d := o.get_center() - r.get_center()
		var side := Vector3(1 - k, 0, k)
		var along := Vector3(k, 0, 1 - k)
		var half := o.size[1 - k] / 2.0 + 0.5
		rooms.append([[side * signf(d[k]), r.size[k] / 2.0 + 0.03], [along, d[1 - k] - half], [-along, -d[1 - k] - half]])
		if tops[j] < tops[i] - 0.8:
			rooms[-1].append([Vector3.DOWN, 1.2 - tops[j]])
	var h := hash(rooms)
	if h == look.get_meta("cut", hash([])):
		return false
	look.set_meta("cut", h)
	look.set_meta("whole", _whole(look))
	for mark in look.get_children().slice(1):   # Glut und Flammen an der verbauten Seite
		if mark is MeshInstance3D:
			mark.visible = not rooms.any(func(q): return q.all(func(e): return e[0].dot(mark.position) > e[1]))
	mi.mesh = _cut(look.get_meta("whole"), rooms.map(func(q): return q.map(func(e): return [mi.basis.inverse() * e[0], e[1]])))
	return true


static func _cut(mesh: Mesh, rooms: Array) -> Mesh:
	var a := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	var oc := PackedColorArray()
	for t in range(0, idx.size(), 3):
		var i := idx[t]
		var p0 := v[i]
		var p1 := v[idx[t + 1]]
		var p2 := v[idx[t + 2]]
		var hit := []              # nur diese Räume berührt das Dreieck
		for room in rooms:
			var clear := false
			for e in room:
				var normal: Vector3 = e[0]
				var dist: float = e[1]
				if normal.dot(p0) <= dist and normal.dot(p1) <= dist and normal.dot(p2) <= dist:
					clear = true
					break
			if not clear:
				hit.append(room)
		var parts := [PackedVector3Array([p0, p1, p2])]
		for room in hit:
			var kept := []
			for poly in parts:
				_carve(poly, room, kept)
			parts = kept
		for poly in parts:
			for q in range(1, poly.size() - 1):
				for w in [0, q, q + 1]:
					ov.append(poly[w])
					on.append(n[i])
					oc.append(c[i])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = ov
	arr[Mesh.ARRAY_NORMAL] = on
	arr[Mesh.ARRAY_COLOR] = oc
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	for k in mesh.get_meta_list():
		m.set_meta(k, mesh.get_meta(k))
	return m


## Vieleck minus Raum: was außerhalb liegt, kommt nach kept.
static func _carve(poly: PackedVector3Array, room: Array, kept: Array) -> void:
	if room.any(func(e): return Array(poly).all(func(q): return e[0].dot(q) <= e[1])):
		kept.append(poly)
		return
	for e in room:
		var out := PackedVector3Array()
		var rest := PackedVector3Array()
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i + 1) % poly.size()]
			var da: float = e[0].dot(a) - e[1]
			var db: float = e[0].dot(b) - e[1]
			(out if da <= 0.0 else rest).append(a)
			if (da <= 0.0) != (db <= 0.0):
				var m := a.lerp(b, da / (da - db))
				out.append(m)
				rest.append(m)
		if out.size() > 2:
			kept.append(out)
		if rest.size() < 3:
			return
		poly = rest


# --- Durchgänge --------------------------------------------------------------------------------------------------

## Zwei Mauern stehen sich auf Gassenbreite gegenüber: Torhaus, oder ein Bogen bzw. eine Leine, wo eine Tür zur Gasse zeigt.
func _span(root: Node3D, houses: Array, fixed: Array, i: int, j: int, low: float) -> void:
	var g := gap(houses[i][0], houses[j][0])
	var k := 0 if g.x > g.y else 1
	var a: Array = houses[i] if houses[i][0].position[k] < houses[j][0].position[k] else houses[j]
	var b: Array = houses[j] if a == houses[i] else houses[i]
	var lo := maxf(a[0].position[1 - k], b[0].position[1 - k])
	var hi := minf(a[0].end[1 - k], b[0].end[1 - k])
	var r := Rect2()
	r.position[k] = a[0].end[k]
	r.size[k] = g[k]
	r.position[1 - k] = lo
	r.size[1 - k] = hi - lo
	if hi - lo < 1.4 or houses.any(func(o): return o[0].grow(-TOUCH).intersects(r)):
		return
	var at := Vector3(r.get_center().x, 0, r.get_center().y)
	if hi - lo > 2.0 and a[1] != (k == 0):
		var gate := Lanes.lit(root, "torhaus" + ("_2" if low > 7.0 else ""))
		gate.scale = Vector3(g[k] / GATE, 1, clampf((hi - lo) / 2.9, 0.75, 1.15))
		gate.position = at
		gate.rotation.y = k * PI / 2.0
		fixed.append(r)
	elif g[k] < 2.9:
		var link := Lanes.lit(root, ["leine", "schwibbogen"][0 if "sawmill" in [a[2].kind, b[2].kind] else posmod(int(floorf(at.x * 7.0 + at.z * 13.0)), 2)])
		link.position = at
		link.rotation.y = k * PI / 2.0
		link.scale.x = clampf((g[k] + 1.1) / 2.9, 0.8, 1.35)


## Häuser, die über Paare zusammenhängen, als Listen ihrer Nummern.
static func _groups(links: Array, n: int) -> Array:
	var of := range(n)
	for l in links:
		var a: int = of[l[0]]
		var b: int = of[l[1]]
		if a != b:
			for i in n:
				if of[i] == b:
					of[i] = a
	var out := {}
	for i in n:
		out.get_or_add(of[i], []).append(i)
	return out.values()


# --- Höfe --------------------------------------------------------------------------------------------------------

## Boden, der auf mindestens drei Seiten Mauern hat, wird zum Hof.
func _yards(root: Node3D, rects: Array, fixed: Array, all: Array, solid: Array) -> void:
	var box: Rect2 = rects.reduce(func(x, y): return x.merge(y))
	var o := (box.position / CELL).floor()
	var size := Vector2i((box.end / CELL).ceil() - o)
	var full := {}
	for r: Rect2 in fixed:
		if r.intersects(box):
			for x in range(roundi(r.position.x / CELL - o.x), roundi(r.end.x / CELL - o.x)):
				for z in range(roundi(r.position.y / CELL - o.y), roundi(r.end.y / CELL - o.y)):
					full[Vector2i(x, z)] = true
	var seen := {}                 # Feld -> auf so vielen Seiten steht eine Mauer
	for s in SIDES:
		for a in size[1 if s.x else 0]:
			var far := 999
			for b in size[0 if s.x else 1]:
				var c := Vector2i(b, a) if s.x else Vector2i(a, b)
				if s.x + s.y < 0:
					c = Vector2i(size.x - 1 - c.x, c.y) if s.x else Vector2i(c.x, size.y - 1 - c.y)
				far = 0 if full.has(c) else far + 1
				if far > 0 and far <= YARD_REACH:
					seen[c] = seen.get(c, 0) + 1
	var yard := {}
	for c in seen:
		if seen[c] > 2:
			yard[c] = true
	while not yard.is_empty():
		var part := {}
		var todo := [yard.keys()[0]]
		yard.erase(todo[0])
		while not todo.is_empty():
			var c: Vector2i = todo.pop_back()
			part[c] = true
			for s in SIDES:
				if yard.erase(c + s):
					todo.append(c + s)
		if part.size() * CELL * CELL >= YARD_MIN:
			_yard(root, part, o, full, all, solid)


func _yard(root: Node3D, part: Dictionary, o: Vector2, full: Dictionary, all: Array, solid: Array) -> void:
	var mid := Vector2.ZERO
	for c in part:
		mid += (Vector2(c) + o + Vector2.ONE * 0.5) * CELL / part.size()
		if posmod(c.x, 4) == 1 and posmod(c.y, 4) == 1:
			Lanes.slab(root, (Vector2(c) + o) * CELL, c.x + c.y * 3)
	var rects: Array = all.map(func(q): return q[0]) + solid
	var doors: Array = all.filter(func(q): return q[3]).map(func(q): return Vector2(q[2].door.x, q[2].door.z))
	var free := func(add: Array) -> bool:
		return not add.any(func(r): return doors.any(func(d): return r.grow(0.7).has_point(d))) and not _closed(rects + add, mid)
	var big := part.size() * CELL * CELL >= YARD_TREE
	var core := Rect2(mid - Vector2.ONE * (0.8 if big else 0.55), Vector2.ONE * (1.6 if big else 1.1))
	if not rects.any(func(r): return r.grow(1.2).intersects(core)) and free.call([core]):
		var deco := Lanes.lit(root, "hofbaum" if big else "brunnen")
		deco.position = Vector3(mid.x, 0, mid.y)
		deco.scale *= 1.0 if big else 0.8
		solid.append(core)
		rects.append(core)
	for s in SIDES:                 # offene Seiten: Mauer mit Bogentor
		var edge: Array = part.keys().filter(func(c): return not part.has(c + s) and not full.has(c + s))
		if edge.size() * CELL < 2.6:
			continue
		var k := 0 if s.y != 0 else 1
		var ends: Array = edge.map(func(c): return c[k])
		var from: float = (ends.min() + o[k]) * CELL
		var to: float = (ends.max() + 1 + o[k]) * CELL
		var out: Array = edge.map(func(c): return (c[1 - k] + o[1 - k] + (1 if s[1 - k] > 0 else 0)) * CELL)
		var line: float = out.max() if s[1 - k] > 0 else out.min()
		var rest := (to - from) / 2.0 - 1.1
		var pieces := []
		for e in [-1, 1] if rest > 0.4 else []:
			var r := Rect2()
			r.size[k] = rest
			r.size[1 - k] = 0.4
			var c := Vector2()
			c[k] = (from + to) / 2.0 + e * (1.1 + rest / 2.0)
			c[1 - k] = line
			r.position = c - r.size / 2.0
			pieces.append(r)
		var gate := Vector2()
		gate[k] = (from + to) / 2.0
		gate[1 - k] = line
		if rects.any(func(r): return r.intersects(Rect2(gate - Vector2.ONE * 0.6, Vector2.ONE * 1.2))) or not free.call(pieces):
			continue
		solid.append_array(pieces)
		rects.append_array(pieces)
		var arch := Lanes.lit(root, "hofmauer")
		arch.position = Vector3(gate.x, 0, gate.y)
		arch.rotation.y = k * PI / 2.0
		for r in pieces:
			var w := Lanes.lit(root, "hofmauer_2")
			w.position = Vector3(r.get_center().x, 0, r.get_center().y)
			w.rotation.y = k * PI / 2.0
			w.scale.x = rest / 1.7
