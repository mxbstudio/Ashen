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
## 22.12. (große Karte, ~11 000 Bäume): gezeichnet und mit Kollision versehen werden nur die Bäume rund um den Helden.
var _slot := {}                    # Baum -> Platz im MultiMesh seiner Wuchsart
var _shapes := {}                  # Baum -> CollisionShape3D; nur stehende Bäume halten auf
var _pool: Array[CollisionShape3D] = []
var _focus := Vector3.INF
var _r := 0.0
var _player: Node3D
const VARIANTS := 4
## 22.12.: Bäume als Impostor (shaders/impostor.gdshader) – je Wuchsart eine Zeile im Atlas, 8 Drehungen.
## Viereck aus tools/impostor/bake.gd (Ausgabe „rect = …“), gebacken mit Höhe 5,6.
const IMPOSTOR_RECT := Vector4(0.000, 2.600, 3.943, 5.730)
var _trees: Array[MultiMesh] = []  # je Wuchsart
var _mats: Array[ShaderMaterial] = []   # je Wuchsart
var _stumps: MultiMesh
var _mat := StandardMaterial3D.new()


func _ready() -> void:
	add_to_group("forest")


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
	return f != null and f.construction.on_building(_pos[i])


## 55. Chat: Der Hain ist näher ans Feuer gerückt – Bäume, die in einem älteren Spielstand jetzt auf dem Platz eines
## Gebäudes stünden, sind weg.
func clear_buildings() -> void:
	var f := get_tree().get_first_node_in_group("fortress")
	for i in _base:
		if _pos[i].z > 0.0 and _wood[i] > -STUMP_WOOD and f.construction.on_building(_pos[i]):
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


## Ein Holz abhacken. Gibt true zurück, wenn es geklappt hat. sound = false: der Schlag-Klang kommt aus der Axt-Animation
## (Arbeiter, Figur.tool_hit).
func take_one(i: int, sound := true) -> bool:
	if not has_wood(i):
		return false
	var stump := _wood[i] <= 0
	_wood[i] -= 1
	if sound:
		Sfx.play_at("chop", _pos[i], 0.0, 0.12)   # 21. Chat
	_show_label(i)
	if _wood[i] <= 0:
		_set_visual(i)   # bleibt als Stumpf stehen – bzw. der Stumpf wird kleiner / ist ausgerupft
	if stump and _wood[i] <= -STUMP_WOOD and _labels.has(i):
		_labels[i][0].text = "pulled up"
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
	for i in added:
		_grow[i] = Config.tree_regrow
	_refresh_view()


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
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	var at := _player.global_position if _player else Vector3.ZERO
	for mm in _mats:
		mm.set_shader_parameter("hero", at)
	var r := Outland.view_radius(self)
	if at.distance_to(_focus) > Outland.STEP or absf(r - _r) > 1.0:
		_focus = at
		_r = r
		_refresh_view()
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
	l.text = "Tree: %d wood" % _wood[i] if _wood[i] > 0 else ("felled" if _wood[i] == 0 else "Stump: %d wood" % (_wood[i] + STUMP_WOOD))
	_labels[i] = [l, LABEL_TIME]


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


const HIDDEN := Transform3D(Vector3(0.001, 0, 0), Vector3(0, 0.001, 0), Vector3(0, 0, 0.001), Vector3.ZERO)


## Baum (Mesh 4 m hoch, Fuß im Ursprung): voll, als Setzling wachsend – oder weg, wenn nur der Stumpf steht.
func _tree_transform(i: int) -> Transform3D:
	var s := _height[i] / TreeMesh.HEIGHT * 1.05
	if _wood[i] <= 0 and _grow.has(i):
		var k := clampf(1.0 - _grow[i] / maxf(Config.tree_regrow, 1.0), 0.0, 1.0)
		s *= lerpf(0.15, 0.9, k)
	elif _wood[i] <= 0:
		return HIDDEN
	return Transform3D(Basis(Vector3.UP, _yaw[i]).scaled(Vector3.ONE * s), _pos[i])


## Stumpf (halb ausgerupft: kleiner und schief); ausgerupft oder mit Setzling: weg.
func _stump_transform(i: int) -> Transform3D:
	if _wood[i] > 0 or _grow.has(i) or _wood[i] <= -STUMP_WOOD:
		return HIDDEN
	var half := _wood[i] < 0
	var sb := Basis(Vector3.UP, _yaw[i]).scaled(Vector3(0.8, 0.5, 0.8) if half else Vector3(1.0, 0.8, 1.0))
	if half:
		sb = Basis(Vector3(1, 0, 0), 0.4) * sb
	return Transform3D(sb, _pos[i])


func _set_visual(i: int) -> void:
	if not _slot.has(i):
		return   # gerade nicht im Bild
	_shapes[i].set_deferred("disabled", _wood[i] <= 0)   # Stumpf, Setzling oder ausgerupft: man kommt durch (Max, 15.12.)
	_trees[i % VARIANTS].set_instance_transform(_slot[i].x, _tree_transform(i))
	_stumps.set_instance_transform(_slot[i].y, _stump_transform(i))


## Die Bäume rund um _focus den Plätzen der MultiMeshes und den Kollisionsformen zuteilen.
func _refresh_view() -> void:
	var n := PackedInt32Array()
	n.resize(VARIANTS + 1)
	var old := _shapes
	_slot = {}
	_shapes = {}
	var lo := _cell(_focus - Vector3(_r, 0, _r))
	var hi := _cell(_focus + Vector3(_r, 0, _r))
	for cx in range(lo.x, hi.x + 1):
		for cz in range(lo.y, hi.y + 1):
			for i in _grid.get(Vector2i(cx, cz), []):
				_slot[i] = Vector2i(n[i % VARIANTS], n[VARIANTS])
				n[i % VARIANTS] += 1
				n[VARIANTS] += 1
				if old.has(i):
					_shapes[i] = old[i]
					old.erase(i)
	for i in old:
		old[i].set_deferred("disabled", true)
		_pool.append(old[i])
	for v in VARIANTS + 1:
		var mm := _stumps if v == VARIANTS else _trees[v]
		if mm.instance_count < n[v]:
			mm.instance_count = n[v] + 32
		mm.visible_instance_count = n[v]
	for i in _slot:
		if not _shapes.has(i):
			_shapes[i] = _shape_at(_pos[i])
		_set_visual(i)


## Alle Bäume einer Variante und alle Stümpfe je in einem Rutsch zeichnen (spart viel Leistung im Browser).
## Baum i gehört zur Variante i % VARIANTS, seinen Platz dort vergibt _refresh_view.
func _build_multimesh() -> void:
	_mat.vertex_color_use_as_albedo = true
	_mat.roughness = 1.0
	var quad := QuadMesh.new()
	quad.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 8, 6))   # der Shader zeichnet das Viereck erst zur Kamera
	for v in VARIANTS:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/impostor.gdshader")
		m.set_shader_parameter("col_tex", preload("res://assets/look/wald/baum_farbe.webp"))
		m.set_shader_parameter("nrm_tex", preload("res://assets/look/wald/baum_normale.webp"))
		m.set_shader_parameter("dep_tex", preload("res://assets/look/wald/baum_tiefe.webp"))
		m.set_shader_parameter("rect", IMPOSTOR_RECT)
		m.set_shader_parameter("rows", float(VARIANTS))
		m.set_shader_parameter("row", float(v))
		_mats.append(m)
		_trees.append(_multimesh(quad, m))
	var sm := TreeMesh.stump()
	sm.surface_set_material(0, _mat)
	_stumps = _multimesh(sm)


func _multimesh(mesh: Mesh, mat: Material = null) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mm


func _shape_at(p: Vector3) -> CollisionShape3D:
	if not _pool.is_empty():
		var old: CollisionShape3D = _pool.pop_back()
		old.get_parent().position = p
		return old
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
	return shape


# --- Speicherstand -----------------------------------------------------------------

## Nur gefällte oder angehackte Bäume; dazu die Baumplätze der Förstereien (alle).
func save_data() -> Dictionary:
	var cut := {}
	for i in _wood.size():
		if _wood[i] != Config.tree_wood:
			cut[str(i)] = _wood[i]
	var g := {}
	for i in _grow:
		g[str(i)] = _grow[i]
	var extra := []
	for i in range(_base, _pos.size()):
		extra.append([_pos[i].x, _pos[i].z, _height[i], _yaw[i]])
	return {"cut": cut, "grow": g, "extra": extra, "base": _base}


## same = false: Stand von vor der großen Karte – nur die Baumplätze der Förstereien bleiben (voll gewachsen).
func load_data(d: Dictionary, same: bool) -> void:
	for e in d.get("extra", []):
		var i := _add_tree(Vector3(float(e[0]), 0, float(e[1])), float(e[2]), float(e[3]))
		_wood[i] = Config.tree_wood
	if same and int(d.get("base", 0)) == _base:
		for k in d.get("cut", {}):
			_wood[int(k)] = int(d["cut"][k])
		for k in d.get("grow", {}):
			_grow[int(k)] = float(d["grow"][k])
	_refresh_view()
