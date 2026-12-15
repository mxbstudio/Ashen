## Der Wald: alle Bäume draußen sind fällbar.
## Für gute Leistung im Browser gibt es KEIN eigenes Objekt pro Baum: alle Stämme werden in einem Rutsch
## gezeichnet (MultiMesh), und hier stehen nur Listen (Ort, Holz, Nachwachs-Zeit).
## Gefällt -> der Stamm wird zum Stumpf gestaucht. Die Försterei pflanzt nach; dazu wachsen Bäume von selbst langsam
## wieder (Wunsch Max, 4.12.): jeder gefällte Baum treibt im Schnitt nach Config.tree_wild_seed s neu aus.
## Wie viel Holz ein Baum noch hat, steht nur über Bäumen, an denen gerade gehackt wird.
extends Node3D

const CELL := 4.0                  # Rastergröße für die schnelle "nächster Baum"-Suche
const LABEL_TIME := 3.0
const STUMP_WOOD := 2              # ein Stumpf gibt beim Ausrupfen so viel Holz            # s, so lange bleibt die Holz-Anzeige nach dem letzten Hieb

var _pos := PackedVector3Array()
var _height := PackedFloat32Array()
var _yaw := PackedFloat32Array()
var _wood := PackedInt32Array()
var _grow := {}                    # Försterei: Setzling -> Sekunden, bis er wieder ein Baum ist
var _grow_vis := 0.0
var _wild_t := 0.0                 # Takt für das Nachwachsen von selbst
var _grid := {}                    # Vector2i -> Array[int]
var _base := 0                     # so viele Bäume kommen aus der Karte; dahinter die Plätze der Förstereien
var _labels := {}                  # Baum -> [Label3D, Restzeit]
var _shapes: Array[CollisionShape3D] = []   # je Baum; nur stehende Bäume halten auf
var _trunks: MultiMesh
var _branches: MultiMesh
var _mat := StandardMaterial3D.new()


func _ready() -> void:
	add_to_group("forest")
	_mat.albedo_color = Color(0.22, 0.17, 0.13)


## Bäume anlegen (von world.gd aufgerufen). trees: [Position, Höhe, Drehung]
func setup(trees: Array) -> void:
	for t in trees:
		var i := _pos.size()
		_pos.append(t[0])
		_height.append(t[1])
		_yaw.append(t[2])
		_wood.append(Config.tree_wood)
		var c := _cell(t[0])
		if not _grid.has(c):
			_grid[c] = []
		_grid[c].append(i)
		_collision(t[0])
	_base = _pos.size()
	_build_multimesh()


func count() -> int:
	return _pos.size()


func tree_pos(i: int) -> Vector3:
	return _pos[i]


## Holz: voller Baum (_wood > 0) – oder ein Stumpf zum Ausrupfen (Wunsch Max, elfter Chat: zählt als 2 Holz).
## _wood: > 0 Baum, 0 Stumpf, −1 halb ausgerupft, ≤ −2 weg (die Försterei kann dort neu pflanzen).
func has_wood(i: int) -> bool:
	return i >= 0 and i < _wood.size() and (_wood[i] > 0 or is_stump(i))


func is_stump(i: int) -> bool:
	return i >= 0 and i < _wood.size() and _wood[i] <= 0 and _wood[i] > -STUMP_WOOD and not _grow.has(i)


## Nächster Baum mit Holz im Umkreis (oder -1). Volle Bäume zuerst, sonst ein Stumpf zum Ausrupfen.
func nearest(at: Vector3, radius: float, min_z := -INF) -> int:
	var t := _nearest(at, radius, min_z, false)
	return t if t >= 0 else _nearest(at, radius, min_z, true)


## Erster Baum bzw. Stumpf mit Holz im Quadrat um at (halbe Kantenlänge half) – oder -1.
func wood_in_square(at: Vector3, half: float) -> int:
	var c := _cell(at)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for i in _grid.get(Vector2i(c.x + dx, c.y + dz), []):
				if has_wood(i) and absf(_pos[i].x - at.x) < half and absf(_pos[i].z - at.z) < half:
					return i
	return -1


## Auf dem Platz eines Gebäudes wächst nichts nach.
func _blocked(i: int) -> bool:
	var f := get_tree().get_first_node_in_group("fortress")
	return f != null and f.on_building(_pos[i])


## 55. Chat: Der Hain ist näher ans Feuer gerückt – Bäume, die in einem älteren Spielstand jetzt auf dem Platz eines
## Gebäudes stünden, sind weg.
func clear_buildings() -> void:
	var f := get_tree().get_first_node_in_group("fortress")
	for i in _base:
		if _wood[i] > -STUMP_WOOD and f.on_building(_pos[i]):
			_wood[i] = -STUMP_WOOD
			_grow.erase(i)
			_set_visual(i)


func _nearest(at: Vector3, radius: float, min_z: float, stumps: bool) -> int:
	var best := -1
	var best_d := radius
	var c := _cell(at)
	var r := int(ceil(radius / CELL))
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var key := Vector2i(c.x + dx, c.y + dz)
			if not _grid.has(key):
				continue
			for i in _grid[key]:
				if (not is_stump(i) if stumps else _wood[i] <= 0) or _pos[i].z < min_z:
					continue
				var d := Vector2(_pos[i].x - at.x, _pos[i].z - at.z).length()
				if d < best_d:
					best_d = d
					best = i
	return best


## Ein Holz abhacken. Gibt true zurück, wenn es geklappt hat.
func take_one(i: int) -> bool:
	if not has_wood(i):
		return false
	var stump := _wood[i] <= 0
	_wood[i] -= 1
	Sfx.play_at("chop", _pos[i], 0.0, 0.12)   # 21. Chat
	_show_label(i)
	if _wood[i] <= 0:
		_set_visual(i)   # bleibt als Stumpf stehen – bzw. der Stumpf wird kleiner / ist ausgerupft
	if stump and _wood[i] <= -STUMP_WOOD and _labels.has(i):
		_labels[i][0].text = "ausgerupft"
	return true


## Försterei: den nächsten Baumstumpf (ohne Setzling) im Umkreis bepflanzen. false = keiner da.
func plant_near(at: Vector3, radius: float, speed := 1.0) -> bool:
	var best := -1
	var best_d := radius
	var c := _cell(at)
	var r := int(ceil(radius / CELL))
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var key := Vector2i(c.x + dx, c.y + dz)
			if not _grid.has(key):
				continue
			for i in _grid[key]:
				if _wood[i] > 0 or _grow.has(i) or _blocked(i):
					continue
				var d := Vector2(_pos[i].x - at.x, _pos[i].z - at.z).length()
				if d < best_d:
					best_d = d
					best = i
	if best < 0:
		return false
	_grow[best] = Config.tree_regrow / speed   # 56. Chat: mit Pflanzer schneller
	_set_visual(best)
	return true


## Försterei (Wunsch Max, 13.12.): eigene Baumplätze rund ums Gebäude. Neue Plätze bekommen gleich einen Setzling;
## Plätze, die es schon gibt (Spielstand), bleiben, wie sie sind.
func add_spots(points: Array) -> void:
	var added := []
	for p in points:
		if _spot_at(p) >= 0:
			continue
		added.append(_add_tree(p, randf_range(3.0, 4.5), randf() * TAU))
	if added.is_empty():
		return
	_resize_multimesh()
	for i in added:
		_grow[i] = Config.tree_regrow
		_set_visual(i)


func _spot_at(p: Vector3) -> int:
	for i in range(_base, _pos.size()):
		if Vector2(_pos[i].x - p.x, _pos[i].z - p.z).length() < 0.5:
			return i
	return -1


## Leerer Platz (nichts zu sehen), bis die Försterei pflanzt.
func _add_tree(p: Vector3, h: float, yaw: float) -> int:
	var i := _pos.size()
	_pos.append(p)
	_height.append(h)
	_yaw.append(yaw)
	_wood.append(-STUMP_WOOD)
	var c := _cell(p)
	if not _grid.has(c):
		_grid[c] = []
	_grid[c].append(i)
	_collision(p)
	return i


## Schatten „Weg 2“ (16. Chat): stehende Bäume im Umkreis als Kreise (x, z, Halbmesser) an `out` anhängen.
## Stümpfe und Setzlinge werfen keinen Schatten. Abgefragt von Lights.occluders_for().
func shadow_circles(at: Vector2, radius: float, out: Array) -> void:
	var c := Vector2i(floori(at.x / CELL), floori(at.y / CELL))
	var r := int(ceil(radius / CELL))
	var rad := Config.shadow_tree_r
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var key := Vector2i(c.x + dx, c.y + dz)
			if not _grid.has(key):
				continue
			for i in _grid[key]:
				if _wood[i] <= 0 or _grow.has(i):
					continue
				out.append(Vector3(_pos[i].x, _pos[i].z, rad))


func growing() -> int:
	return _grow.size()


func _process(delta: float) -> void:
	# Von selbst (Wunsch Max, 4.12.): gefällte Bäume treiben langsam wieder aus
	_wild_t -= delta
	if _wild_t <= 0.0:
		_wild_t = 10.0
		var p := 10.0 / maxf(Config.tree_wild_seed, 10.0)
		for i in _wood.size():
			if _wood[i] <= 0 and not _grow.has(i) and randf() < p and not _blocked(i):
				_grow[i] = Config.tree_regrow * Config.tree_wild_slow
				_set_visual(i)
	# Setzlinge wachsen (alle paar Sekunden neu zeichnen)
	if not _grow.is_empty():
		_grow_vis -= delta
		var redraw := _grow_vis <= 0.0
		if redraw:
			_grow_vis = 3.0
		for i in _grow.keys():
			_grow[i] -= delta
			if _grow[i] <= 0.0:
				_grow.erase(i)
				_wood[i] = Config.tree_wood
				_set_visual(i)
			elif redraw:
				_set_visual(i)
	# Holz-Anzeigen ausblenden, wenn eine Weile nicht mehr gehackt wurde
	for i in _labels.keys():
		_labels[i][1] -= delta
		if _labels[i][1] <= 0.0:
			_labels[i][0].queue_free()
			_labels.erase(i)


func _show_label(i: int) -> void:
	var l: Label3D
	if _labels.has(i):
		l = _labels[i][0]
	else:
		l = Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.fixed_size = true
		l.pixel_size = 0.0008
		l.font_size = 30
		l.outline_size = 8
		l.modulate = Color(1, 0.85, 0.6, 0.9)
		add_child(l)
		l.global_position = _pos[i] + Vector3(0, minf(_height[i], 4.0) + 0.4, 0)
	l.text = "Baum: %d Holz" % _wood[i] if _wood[i] > 0 else ("gefällt" if _wood[i] == 0 else "Stumpf: %d Holz" % (_wood[i] + STUMP_WOOD))
	_labels[i] = [l, LABEL_TIME]


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


func _trunk_transform(i: int) -> Transform3D:
	var p := _pos[i]
	if _wood[i] <= 0 and _grow.has(i):
		# Setzling: wächst vom Stumpf zum vollen Baum
		var k := clampf(1.0 - _grow[i] / maxf(Config.tree_regrow, 1.0), 0.0, 1.0)
		var s := lerpf(0.12, 0.9, k)
		var sb := Basis(Vector3.UP, _yaw[i]).scaled(Vector3(0.4 + 0.6 * k, _height[i] / 3.0 * s, 0.4 + 0.6 * k))
		return Transform3D(sb, p).translated_local(Vector3(0, 1.5, 0))
	if _wood[i] <= -STUMP_WOOD:
		return Transform3D(Basis().scaled(Vector3.ONE * 0.001), p)   # ausgerupft: nichts mehr zu sehen
	if _wood[i] <= 0:
		# Stumpf: kurz und etwas breiter (halb ausgerupft: kleiner und schief)
		var half := _wood[i] < 0
		var sb := Basis(Vector3.UP, _yaw[i]).scaled(Vector3(1.0, 0.09, 1.0) if half else Vector3(1.2, 0.14, 1.2))
		if half:
			sb = Basis(Vector3(1, 0, 0), 0.35) * sb
		return Transform3D(sb, p + Vector3(0, 0.15 if half else 0.2, 0))
	var b := Basis(Vector3.UP, _yaw[i]).scaled(Vector3(1, _height[i] / 3.0, 1))
	return Transform3D(b, p).translated_local(Vector3(0, 1.5, 0))


func _branch_transform(i: int) -> Transform3D:
	if _wood[i] <= 0 and _grow.has(i) and _grow[i] < Config.tree_regrow * 0.5:
		var k := clampf(1.0 - _grow[i] / maxf(Config.tree_regrow, 1.0), 0.0, 1.0)
		var bb := Basis(Vector3.UP, _yaw[i]).scaled(Vector3(k, _height[i] / 3.0 * k, k))
		return Transform3D(bb, _pos[i]).translated_local(Vector3(0.3, 2.0 * k, 0)).rotated_local(Vector3(0, 0, 1), -0.9)
	if _wood[i] <= 0:
		return Transform3D(Basis().scaled(Vector3.ONE * 0.001), _pos[i])   # unsichtbar
	var b := Basis(Vector3.UP, _yaw[i]).scaled(Vector3(1, _height[i] / 3.0, 1))
	return Transform3D(b, _pos[i]).translated_local(Vector3(0.3, 2.0, 0)).rotated_local(Vector3(0, 0, 1), -0.9)


func _set_visual(i: int) -> void:
	_shapes[i].disabled = _wood[i] <= 0   # Stumpf, Setzling oder ausgerupft: man kommt durch (Max, 15.12.)
	_trunks.set_instance_transform(i, _trunk_transform(i))
	_branches.set_instance_transform(i, _branch_transform(i))


## Alle Stämme und Äste zusammen zeichnen (spart viel Leistung im Browser).
func _build_multimesh() -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.06
	trunk.bottom_radius = 0.3
	trunk.height = 3.0
	trunk.radial_segments = 5
	trunk.rings = 1
	trunk.material = _mat
	var branch := CylinderMesh.new()
	branch.top_radius = 0.03
	branch.bottom_radius = 0.1
	branch.height = 1.4
	branch.radial_segments = 4
	branch.rings = 1
	branch.material = _mat
	_trunks = _multimesh(trunk)
	_branches = _multimesh(branch)
	_resize_multimesh()


func _resize_multimesh() -> void:
	_trunks.instance_count = _pos.size()
	_branches.instance_count = _pos.size()
	for i in _pos.size():
		_set_visual(i)


func _multimesh(mesh: Mesh) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mm


func _collision(p: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = p
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.35
	cs.height = 2.0
	shape.shape = cs
	shape.position.y = 1.0
	body.add_child(shape)
	add_child(body)
	_shapes.append(shape)


# --- Speicherstand -----------------------------------------------------------------

func save_data() -> Dictionary:
	var g := {}
	for i in _grow:
		g[str(i)] = _grow[i]
	var extra := []
	for i in range(_base, _pos.size()):
		extra.append([_pos[i].x, _pos[i].z, _height[i], _yaw[i]])
	return {"wood": Array(_wood), "full": Config.tree_wood, "grow": g, "extra": extra}


func load_data(d: Dictionary) -> void:
	var w: Array = d.get("wood", [])
	var extra: Array = d.get("extra", [])
	if not extra.is_empty() and w.size() == _base + extra.size():
		for e in extra:   # Baumplätze der Förstereien
			_add_tree(Vector3(float(e[0]), 0, float(e[1])), float(e[2]), float(e[3]))
		_resize_multimesh()
	elif not extra.is_empty():
		w = w.slice(0, mini(w.size(), _base))
	if w.size() > _wood.size():
		return   # anderer Wald (nach einem Update) -> Bäume bleiben voll
	# 21. Chat: ein kleinerer gespeicherter Wald = Stand vor der größeren Karte – die neuen Bäume hängen hinten an
	var old_full := int(d.get("full", 25))   # volle Bäume eines älteren Stands bekommen das neue Holz pro Baum
	for i in w.size():
		_wood[i] = int(w[i])
		if _wood[i] >= old_full:
			_wood[i] = Config.tree_wood
	var g: Dictionary = d.get("grow", {})
	for k in g:
		var i2 := int(k)
		if i2 >= 0 and i2 < _wood.size() and _wood[i2] <= 0:
			_grow[i2] = float(g[k])
	for i3 in _wood.size():
		_set_visual(i3)
