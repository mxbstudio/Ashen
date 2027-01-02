## Das Gebiet vor der Mauer (22.12., Max: „mindestens ne halbe Minute laufen, bevor man einen neuen besonderen Ort sieht“):
## ein Halbkreis um das Tor, rund 25-mal so groß wie vorher. Entwurf: Projektordner look/karte/gross/.
## - plan() würfelt je Lauf alles aus (Run.world_seed): Bäume, Felsen, kleine Funde. Die Wegmarken (wegmarken.gd) stehen
##   fest auf zwei Ringen, TRAILS verbindet sie mit dem Tor (baumfreie, ausgetretene Pfade).
## - Als Knoten gibt es Felsen, Pilze und Funde nur rund um den Helden (_load), ebenso die Bodenkacheln; Bäume zeichnet
##   forest.gd genauso. Was verändert wurde (abgebaut, geplündert), merkt sich _state – nur das kommt in den Spielstand.
class_name Outland
extends Node3D

const World := preload("res://scripts/world.gd")
const RockScript := preload("res://scripts/rock_node.gd")
const FoodScript := preload("res://scripts/resource_node.gd")

const CENTER := Vector2(0, -12)    # das Tor (x, z)
const RADIUS := 405.0              # so weit reicht die Karte
const EDGE := 12.0                 # am Rand wird der Wald so tief undurchdringlich dicht
const BOSS_POS := Vector3(-99, 0, -381)
const STONE_RING := 12.0           # Steinkreis der Boss-Arena
const FORK := Vector2(0, -38)      # hinter der Torschlucht teilen sich die Pfade
const TRAILS := [["", "oak"], ["", "stones"], ["", "sisters"], ["", "watch"], ["oak", "chimneys"], ["stones", "ribs"],
		["stones", "pyre"], ["sisters", "stelae"], ["sisters", "ore"], ["watch", "crowtree"]]
const TRAIL_HALF := 2.6            # halbe Breite der baumfreien Schneise
const SPACING := 4.0               # Raster der Bäume
const FIND_TRAIL := 38.0           # m zwischen zwei Funden an einem Pfad (gut 6 s zu Fuß; manche fallen weg)
const FIND_WOODS := 62.0           # … und abseits im Wald
## Funde: Anteil, Bild (assets/look/wegmarken/), Bildbreite, Beute [Ware, Menge] zur Auswahl
const FINDS := {
	"food": [0.34, "", 0.0, []],
	"rock": [0.14, "", 0.0, []],
	"camp": [0.22, "pyre", 2.4, [["bretter", 3], ["werkzeug", 1], ["pfeile", 30], ["leder", 2]]],
	"carcass": [0.12, "ribs", 3.6, [["haeute", 2]]],
	"grave": [0.18, "stelae", 3.4, [["speere", 1], ["eisen", 2], ["pfeile", 20]]],
}
const BATTLEFIELD := 0.11          # Bonereach: Anteil der Baumplätze mit Gerippe oder Speer
const AMBUSH := 0.35               # so oft lauert an einem Grab etwas
const CELL := 32.0                 # Raster der Fundstellen
const TILE := 16.0                 # Bodenkachel
const STEP := 5.0                  # so weit läuft der Held, bis nachgeladen wird
const PX := 2.0                    # Raster der Freiflächen (m)

static var _trails: Array = []     # PackedVector2Array je Pfad (fest, für alle Läufe gleich)

var marks: Wegmarken
var _free := PackedByteArray()     # 1 = hier wächst nichts
var _fw := int(2.0 * (RADIUS + EDGE) / PX)
var _specs := []                   # {k: Art, p: Ort, …}
var _cells := {}                   # Vector2i -> Array[int]
var _nodes := {}                   # Nummer -> Node3D (gerade geladen)
var _state := {}                   # Nummer -> [Zustand des Knotens, Zeitpunkt]
var _tiles := {}                   # Vector2i -> MeshInstance3D
var _tile := PlaneMesh.new()
var _ground: ShaderMaterial
var _clock := 0.0
var _focus := Vector3.INF
var _r := 0.0
var _player: Node3D


## Draußen vor der Mauer, mindestens margin vom Rand weg?
static func is_outside(p: Vector3, margin := 0.0) -> bool:
	return p.z < CENTER.y - margin and Vector2(p.x, p.z).distance_to(CENTER) < RADIUS - margin


## So weit reicht das Bild am Boden (halbe Diagonale), dazu Luft für hohe Bäume und den nächsten Schritt.
static func view_radius(from: Node) -> float:
	var vp := from.get_viewport().get_visible_rect().size
	var big: float = Config.camera_width * maxf(vp.x, vp.y) / minf(vp.x, vp.y)
	var h := Config.camera_width if vp.x > vp.y else big
	var w := big if vp.x > vp.y else Config.camera_width
	return Vector2(w, h / 0.577).length() * 0.5 + 8.0 + STEP


static func trails() -> Array:
	if _trails.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 2212
		for t in TRAILS:
			var a := FORK if t[0] == "" else _mark_at(t[0])
			var b := _mark_at(t[1])
			var n := roundi(a.distance_to(b) / 24.0)
			var side := (b - a).normalized().orthogonal()
			var pts := [a]
			for i in range(1, n):
				var q := a.lerp(b, float(i) / n) + side * rng.randf_range(-7.0, 7.0)
				pts.append(Vector2(q.x, minf(q.y, -22.0)))
			pts.append(b)
			_trails.append(PackedVector2Array(World._smooth(pts, 3)))
		_trails.append(PackedVector2Array([Vector2(0, -14), FORK, Vector2(0, -76)]))
	return _trails


static func _mark_at(kind: String) -> Vector2:
	for m in Wegmarken.MARKS:
		if m[3] == kind:
			return Vector2(m[2].x, m[2].z)
	return FORK


# --- Auswürfeln ------------------------------------------------------------------------------------------------

## Alles auswürfeln; Ergebnis: die Bäume für forest.setup [Ort, Höhe, Drehung].
func plan() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = Run.world_seed
	_free.resize(_fw * _fw / 2 + _fw)
	for t in trails():
		for i in t.size() - 1:
			_clear_line(t[i], t[i + 1], TRAIL_HALF)
	for r in Wegmarken.RIDGES:
		for i in r.size() - 1:
			_clear_line(r[i], r[i + 1], Wegmarken.RIDGE_CLEAR)
	_clear_line(Vector2(0, -12), Vector2(0, -37), 11.0)   # Platz vor dem Tor (Belagerung)
	for m in Wegmarken.MARKS:
		_clear(Vector2(m[2].x, m[2].z), STONE_RING + 2.0 if m[3] == "pyre" else 8.0)
		if m[3] == "ore":   # Erzadern rund um die Ore Scar
			for i in 7:
				var a := TAU * i / 7.0
				_spec({"k": "rock", "p": m[2] + Vector3(cos(a), 0, sin(a)) * 7.0, "r": 0.9, "ore": true})
	for d in [0.0, 5.0, 10.0]:   # auch zur Kamera hin, sonst verdecken Bäume den Eingang
		_clear(Vector2(d, d - 76.0), 8.0)
	_plan_finds(rng)
	var lg: Dictionary = Run.LAGEN.get(Run.lage, Run.LAGEN["bach"])
	var dense := FastNoiseLite.new()   # Dickichte und Lichtungen wechseln sich ab
	dense.seed = Run.world_seed
	dense.frequency = 0.02
	var thin := RandomNumberGenerator.new()   # eigener Zufall: Felsen, Funde und Nummern der Bäume bleiben, wie sie waren
	thin.seed = Run.world_seed + 1
	var trees := []
	var x := -RADIUS - EDGE + 2.0
	while x < RADIUS + EDGE - 2.0:
		var z := CENTER.y - 3.0
		while z > CENTER.y - RADIUS - EDGE + 2.0:
			var p := Vector2(x + rng.randf_range(-1.6, 1.6), z + rng.randf_range(-1.6, 1.6))
			z -= SPACING
			var out := p.distance_to(CENTER) - RADIUS + EDGE   # > 0: im dichten Rand
			if out > EDGE * 1.7 or _is_free(p) or p.y > CENTER.y - 2.5:
				continue
			if out < 0.0 and rng.randf() < clampf(lg["skip"] + 0.55 * dense.get_noise_2dv(p), 0.03, 0.92):
				continue
			var q := _off_stream(Vector3(p.x, 0, p.y))
			if out < 0.0 and rng.randf() < lg["rock"]:
				_spec({"k": "rock", "p": q, "r": rng.randf_range(0.6, 1.4)})
			elif Run.treeless():   # Bonereach: Gerippe und Speere eines alten Schlachtfelds, am Rand Fels an Fels
				if out >= 0.0:
					_spec({"k": "rock", "p": q, "r": rng.randf_range(1.4, 2.2)})
				elif rng.randf() < BATTLEFIELD:
					_spec({"k": "deko", "p": q, "img": ["ribs", rng.randf_range(2.6, 7.5)] if rng.randf() < 0.65 else ["spear", rng.randf_range(2.4, 3.2)],
							"flip": rng.randf() < 0.5})
			else:
				trees.append([q, rng.randf_range(2.5, 5.0), rng.randf() * TAU])
				if out < 0.0 and thin.randf() < 0.6 * (1.0 - lg["skip"]) or LanternRoad.keeps_free(q):
					trees[-1].append("thin")   # forest.setup lässt ihn aus
		x += SPACING
	return trees


## Kleine Funde: entlang der Pfade etwa alle 8 s, dazu verstreut im Wald.
func _plan_finds(rng: RandomNumberGenerator) -> void:
	var spots: Array[Vector2] = []
	for t in trails():
		var along := FIND_TRAIL * 0.4
		for i in t.size() - 1:
			along += t[i].distance_to(t[i + 1])
			if along >= FIND_TRAIL:
				along = 0.0
				var side: Vector2 = (t[i + 1] - t[i]).normalized().orthogonal() * (1.0 if rng.randf() < 0.5 else -1.0)
				spots.append(t[i] + side * rng.randf_range(3.5, 7.0))
	var x := -RADIUS
	while x < RADIUS:
		var z := CENTER.y - 20.0
		while z > CENTER.y - RADIUS:
			spots.append(Vector2(x + rng.randf_range(-20, 20), z + rng.randf_range(-20, 20)))
			z -= FIND_WOODS
		x += FIND_WOODS
	var taken: Array[Vector2] = [CENTER]
	taken.append(Vector2(0, -76))
	for m in Wegmarken.MARKS:
		taken.append(Vector2(m[2].x, m[2].z))
	for s in spots:
		if not is_outside(Vector3(s.x, 0, s.y), 16.0) or taken.any(func(q): return q.distance_to(s) < 20.0):
			continue
		taken.append(s)
		var kind := _roll(rng)
		var d := {"k": kind, "p": _off_stream(Vector3(s.x, 0, s.y))}
		if kind == "rock":   # eine Erzader zwischen zwei Felsen
			for i in 3:
				var a := TAU * i / 3.0 + rng.randf()
				_spec({"k": "rock", "p": d["p"] + Vector3(cos(a), 0, sin(a)) * 1.9, "r": rng.randf_range(0.8, 1.2), "ore": i == 0})
		else:
			if not FINDS[kind][3].is_empty():
				d["loot"] = FINDS[kind][3][rng.randi() % FINDS[kind][3].size()]
				d["ambush"] = kind == "grave" and rng.randf() < AMBUSH
			_spec(d)
		_clear(s, 3.6)


func _roll(rng: RandomNumberGenerator) -> String:
	var k := rng.randf()
	for id in FINDS:
		k -= FINDS[id][0]
		if k <= 0.0:
			return id
	return "food"


func _spec(d: Dictionary) -> void:
	var c := Vector2i(floori(d["p"].x / CELL), floori(d["p"].z / CELL))
	if not _cells.has(c):
		_cells[c] = []
	_cells[c].append(_specs.size())
	_specs.append(d)


func _free_i(x: int, z: int) -> int:
	return z * _fw + x if x >= 0 and x < _fw and z >= 0 and z * _fw + x < _free.size() else -1


func _px(p: Vector2) -> Vector2i:
	return Vector2i(int((p.x + RADIUS + EDGE) / PX), int((CENTER.y - p.y) / PX))


func _is_free(p: Vector2) -> bool:
	var c := _px(p)
	var i := _free_i(c.x, c.y)
	return i >= 0 and _free[i] == 1


func _clear(p: Vector2, r: float) -> void:
	var c := _px(p)
	var n := ceili(r / PX)
	for dx in range(-n, n + 1):
		for dz in range(-n, n + 1):
			var i := _free_i(c.x + dx, c.y + dz)
			if i >= 0 and Vector2(dx, dz).length() * PX <= r:
				_free[i] = 1


func _clear_line(a: Vector2, b: Vector2, r: float) -> void:
	var n := ceili(a.distance_to(b) / PX)
	for i in n + 1:
		_clear(a.lerp(b, float(i) / maxi(n, 1)), r)


## 22. Chat: Liegt p im Bach (oder am Ufer), rückt es nach Westen ans Ufer.
func _off_stream(p: Vector3) -> Vector3:
	if p.x < 36.0 or p.x > 52.0 or p.z < -98.0 or ZoneDefs.stream_out_dist(p) >= 2.2:
		return p
	return Vector3(ZoneDefs.stream_nearest(p).x - 2.4, p.y, p.z)


# --- Aufbau und Nachladen ------------------------------------------------------------------------------------------

## ground: Material des festen Bodens; grove_food: Pilzstellen im Hain (immer geladen, dort arbeiten Sammler).
func setup(ground: ShaderMaterial, grove_food: Array) -> void:
	_ground = ground
	_tile.size = Vector2.ONE * TILE
	for p in grove_food:
		_spec({"k": "food", "p": p, "zone": "hain", "keep": true})


func _ready() -> void:
	add_to_group("outland")
	add_child(Unmaking.new())
	add_child(LanternRoad.new())
	marks = Wegmarken.new()
	add_child(marks)
	for i in 14:   # Steinkreis um die Boss-Arena
		var a := TAU * i / 14.0
		add_child(solid_rock(BOSS_POS + Vector3(cos(a), 0, sin(a)) * STONE_RING, 0.7 + 0.4 * absf(sin(i * 2.3))))
	var rim := StaticBody3D.new()   # unsichtbarer Kartenrand
	rim.add_to_group("no_detour")
	for i in 40:
		var a := PI * (i + 0.5) / 40.0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.0, 4.0, PI * RADIUS / 40.0 + 1.0)
		cs.shape = box
		cs.position = Vector3(CENTER.x + cos(a) * RADIUS, 2.0, CENTER.y - sin(a) * RADIUS)
		cs.rotation.y = a
		rim.add_child(cs)
	add_child(rim)
	for i in _specs.size():
		if _specs[i].get("keep", false):
			_load(i)


func _process(delta: float) -> void:
	_clock += delta
	if Lights.below:
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			return
	var p := _player.global_position
	var r := view_radius(self)
	if p.distance_to(_focus) < STEP and absf(r - _r) < 1.0:
		return
	_focus = p
	_r = r
	_stream_nodes()
	_stream_ground()


func _stream_nodes() -> void:
	for i in _nodes.keys():
		if not _wanted(i, 6.0):
			var st: Array = _nodes[i].state()
			if st.is_empty():
				_state.erase(i)
			else:
				_state[i] = [st, _clock]
			_nodes[i].queue_free()
			_nodes.erase(i)
	var lo := Vector2i(floori((_focus.x - _r) / CELL), floori((_focus.z - _r) / CELL))
	var hi := Vector2i(floori((_focus.x + _r) / CELL), floori((_focus.z + _r) / CELL))
	for cx in range(lo.x, hi.x + 1):
		for cz in range(lo.y, hi.y + 1):
			for i in _cells.get(Vector2i(cx, cz), []):
				if not _nodes.has(i) and _wanted(i, 0.0):
					_load(i)


## Wo test zutrifft, liegt alles wieder da wie am ersten Tag (unmaking.gd).
func renew(test: Callable) -> void:
	for i in _specs.size():
		if (_state.has(i) or _nodes.has(i)) and not _specs[i].get("keep", false) and test.call(_specs[i]["p"]):
			_state.erase(i)
			if _nodes.has(i):
				_nodes[i].queue_free()
				_nodes.erase(i)
	_focus = Vector3.INF


func _wanted(i: int, slack: float) -> bool:
	return _specs[i].get("keep", false) or _specs[i]["p"].distance_to(_focus) < _r + slack and Unmaking.lost_at(_specs[i]["p"]) < 0.0 \
			and not Ruin.covers(_specs[i]["p"]) and not Dungeons.clearing(_specs[i]["p"])


func _load(i: int) -> void:
	var d: Dictionary = _specs[i]
	var n: Node3D
	match d["k"]:
		"rock":
			n = Node3D.new()
			n.set_script(RockScript)
			n.radius = d["r"]
			n.ore = d.get("ore", false)
		"food":
			n = Node3D.new()
			n.set_script(FoodScript)
			n.zone_id = d.get("zone", "")
		"deko":
			n = Deko.new()
			marks.prop(n, d["img"][0], d["img"][1], Vector3.ZERO, d["flip"])
		_:
			n = SmallFind.new()
			n.loot = [d["loot"][0], d["loot"][1] * (2 if Unmaking.harvest_at(d["p"]) else 1)]
			n.ambush = d["ambush"]
			marks.prop(n, FINDS[d["k"]][1], FINDS[d["k"]][2], Vector3.ZERO)
	n.position = d["p"]
	add_child(n)
	_nodes[i] = n
	if _state.has(i):
		n.restore(_state[i][0], _clock - _state[i][1])


## Fester Felsen (nur Deko).
static func solid_rock(pos: Vector3, r: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.add_child(LookProp.rock(pos, r))
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = r * 0.9
	cyl.height = 2.0
	shape.shape = cyl
	shape.position.y = 1.0
	body.add_child(shape)
	return body


## Boden jenseits des festen Stücks (world._make_ground): flache Kacheln rund um den Helden, gleicher Shader.
func _stream_ground() -> void:
	var lo := Vector2i(floori((_focus.x - _r) / TILE), floori((_focus.z - _r) / TILE))
	var hi := Vector2i(floori((_focus.x + _r) / TILE), floori((_focus.z + _r) / TILE))
	for c in _tiles.keys():
		if c.x < lo.x or c.x > hi.x or c.y < lo.y or c.y > hi.y:
			_tiles[c].queue_free()
			_tiles.erase(c)
	for cx in range(lo.x, hi.x + 1):
		for cz in range(lo.y, hi.y + 1):
			var c := Vector2i(cx, cz)
			var fixed: bool = cx * TILE >= -World.CAMP_HALF_X and (cx + 1) * TILE <= World.CAMP_HALF_X \
					and cz * TILE >= World.GROUND_MIN_Z
			if _tiles.has(c) or fixed or (cz * TILE >= World.WALL_Z and absf((cx + 0.5) * TILE) < World.CAMP_HALF_X):
				continue
			var g := MeshInstance3D.new()
			g.mesh = _tile
			g.material_override = _ground
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.position = Vector3((cx + 0.5) * TILE, -0.01, (cz + 0.5) * TILE)   # unter dem festen Boden, wo sie sich überlappen
			add_child(g)
			_tiles[c] = g


## Steht nur da, nichts zu merken.
class Deko extends Node3D:
	func state() -> Array:
		return []


# --- Speicherstand -------------------------------------------------------------------------------------------------

func save_data() -> Dictionary:
	var out := {}
	for i in _state:
		if not _nodes.has(i):
			out[str(i)] = [_state[i][0], _clock - _state[i][1]]
	for i in _nodes:
		var st: Array = _nodes[i].state()
		if not st.is_empty():
			out[str(i)] = [st, 0.0]
	return {"found": out, "shrines": marks.shrines.map(func(s): return s.prayed_day),
			"unmake": Unmaking.it.save_data(), "road": LanternRoad.it.save_data()}


func load_data(d: Dictionary) -> void:
	Unmaking.it.load_data(d.get("unmake", {}))
	LanternRoad.it.load_data(d.get("road", {}))
	for k in d.get("found", {}):
		var i := int(k)
		if i < _specs.size():
			_state[i] = [d["found"][k][0], _clock - float(d["found"][k][1])]
			if _nodes.has(i):
				_nodes[i].restore(_state[i][0], float(d["found"][k][1]))
	var days: Array = d.get("shrines", [])
	for i in mini(days.size(), marks.shrines.size()):
		marks.shrines[i].prayed_day = int(days[i])
