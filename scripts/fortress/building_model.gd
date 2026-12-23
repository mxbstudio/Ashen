## 3D-Modell eines Gebäudes (aus building.gd ausgelagert, 20.12.): Haus aus Klötzen oder Max' Bild (LOOK_3D),
## Baustelle, Felder, Ställe, Brunnen, Mühle, Ausstattung der Wabe je Stufe. me = das Gebäude.
class_name BuildingModel
extends RefCounted

const HpBar := preload("res://scripts/hp_bar.gd")
const WorldScript := preload("res://scripts/world.gd")
const AnimalsScript := preload("res://scripts/fortress/animals.gd")

var _plot_marks: Array[MeshInstance3D] = []   # Baustelle: die Felder sind schon abgesteckt

var me: Building


func _init(host: Building) -> void:
	me = host


func _look_model() -> void:
	for c in me._house.get_children():   # Klötze weg, Kollision, Licht und Felder ("keep") bleiben
		if not (c.has_meta("keep") or c is CollisionObject3D or c is Light3D) \
				and c.find_children("*", "CollisionObject3D", true, false).is_empty() \
				and c.find_children("*", "Light3D", true, false).is_empty():
			c.free()
	me._sails = null
	var l := 1 if me.kind == "house" else clampi(me.level, 1, Building.MAX_LEVEL)   # Wohnwabe: Stufen = mehr Häuser, Brunnen bleibt
	var file := BuildingData.look_file(me.kind, l)
	if me.is_stall() and l == 1:
		file = "rinderstall"   # 16.12. (Max): Stufe 1 ist für alle Ställe der Rinderstall
	var sz: Array = BuildingData.LOOK_SIZE.get(me.kind, [8.0, Vector3(0.3, 2.4, 0.3)])
	var w: float = sz[0] + (2.0 if l > 1 and me.kind != "altar" else 0.0)
	var c: Vector3 = sz[1]
	var flip := BuildingData.faces_x(me.kind, me.global_position)
	me.look = LookProp.model("3d/" + file, load("res://assets/look/3d/%s.res" % file), w,
			Vector2(0.5 - c.dot(LookProp.CAM.x) / w, 0.5 + c.dot(LookProp.CAM.y) / w), flip)
	me._house.add_child(me.look)
	if l > 1 and not me.is_stall():   # Anbau links (bzw. hinten, wenn gespiegelt) ist fest
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.0, 3.0, 2.4)
		shape.shape = box
		var p := Vector3(-2.7, 1.5, -0.5)
		shape.position = Vector3(p.z, p.y, p.x) if flip else p
		if flip:
			box.size = Vector3(box.size.z, box.size.y, box.size.x)
		var body := StaticBody3D.new()
		body.add_child(shape)
		me._house.add_child(body)


## Bodenfläche unter Baustellen (20. Chat: beleuchtet wie der Boden, unter der Dunkelheit).
static func mat_plot() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.85, 0.65, 0.4, 0.28)
	mat.render_priority = Material.RENDER_PRIORITY_MIN
	return mat


## Farm-Baustelle: die Felder ringsum sind schon abgesteckt (helle Flächen, verschwinden beim Fertigstellen).
func _make_plot_marks(mat: Material) -> void:
	for s in me.plots:
		var m := MeshInstance3D.new()
		m.mesh = wedge_mesh(s)
		m.material_override = mat
		m.position.y = 0.02
		me.add_child(m)
		_plot_marks.append(m)


## Fläche eines Keils der Farm (Seite s) zwischen Hof und Wegrand – flach, relativ zur Hofmitte.
static func wedge_mesh(s: int) -> ArrayMesh:
	var a := deg_to_rad(30.0 + 60.0 * s)
	var d := Vector3(cos(a), 0, sin(a))
	var t := Vector3(-d.z, 0, d.x) * tan(PI / 6.0)
	var t0 := Config.farm_yard
	var t1 := Config.yard_reach
	var v := PackedVector3Array([d * t0 - t * t0, d * t1 - t * t1, d * t1 + t * t1,
			d * t0 - t * t0, d * t1 + t * t1, d * t0 + t * t0])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	var nrm := PackedVector3Array()
	nrm.resize(6)
	nrm.fill(Vector3.UP)
	arr[Mesh.ARRAY_NORMAL] = nrm
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Baustelle: vier Gerüstpfosten, ein Querbalken und ein Fortschrittsbalken.
func _make_site() -> void:
	me._site = Node3D.new()
	me.add_child(me._site)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.5, 0.36, 0.22)
	var half := me.footprint() / 2.0
	var post_h := 2.2
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var m := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.12, post_h, 0.12)
			m.mesh = bm
			m.material_override = wood
			m.position = Vector3(sx * half.x, post_h / 2.0, sz * half.y)
			me._site.add_child(m)
	for sz in [-1, 1]:
		var b := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(half.x * 2.0 + 0.2, 0.1, 0.1)
		b.mesh = bb
		b.material_override = wood
		b.position = Vector3(0, 1.9, sz * half.y)
		me._site.add_child(b)
	me._bar = Node3D.new()
	me._bar.set_script(HpBar)
	me.add_child(me._bar)
	me._bar.setup(1.6)
	me._bar.position.y = 2.6
	me._bar._fill.material_override.albedo_color = Color(0.95, 0.75, 0.35)


## Vordere Dachfläche (zur Kamera hin) des Modells: [Mitte in Gebäude-Koordinaten] oder [].
## Einmal je Modell gerechnet (Meta am Modell).
func _roof_spot() -> Array:
	if me.look.has_meta("roof"):
		return me.look.get_meta("roof")
	var res := []
	var mi := me.look.get_child(0) as MeshInstance3D
	if mi and mi.mesh is ArrayMesh:
		var tr := Transform3D()
		var n: Node = mi
		while n != me and n is Node3D:
			tr = (n as Node3D).transform * tr
			n = n.get_parent()
		var cam := LookProp.CAM.z
		var top := (tr * mi.mesh.get_aabb()).end.y
		var groups := {}   # gerundete Normale → [Fläche, Schwerpunkt·Fläche]
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var cnt := idx.size() if not idx.is_empty() else v.size()
			for i in range(0, cnt - 2, 3):
				var p0 := tr * v[idx[i] if not idx.is_empty() else i]
				var p1 := tr * v[idx[i + 1] if not idx.is_empty() else i + 1]
				var p2 := tr * v[idx[i + 2] if not idx.is_empty() else i + 2]
				var c := (p1 - p0).cross(p2 - p0)
				var area := c.length() * 0.5
				if area < 0.01:
					continue
				var nn := c.normalized()
				if nn.y < 0.0:
					nn = -nn
				var mid := (p0 + p1 + p2) / 3.0
				if nn.y < 0.3 or nn.y > 0.995 or nn.dot(cam) < 0.2 or mid.y < top * 0.5:
					continue
				var key := (nn * 10.0).round()
				var g: Array = groups.get(key, [0.0, Vector3.ZERO])
				g[0] += area
				g[1] += mid * area
				groups[key] = g
		var best := -1.0
		for key in groups:
			var g: Array = groups[key]
			var sc: float = g[0] * (key as Vector3).normalized().dot(cam)
			if sc > best:
				best = sc
				var nn := (key as Vector3).normalized()
				res = [g[1] / g[0] + nn * 0.12]
	me.look.set_meta("roof", res)
	return res


func _make_herd() -> void:
	if not me.is_stall():
		return
	if me._herd == null:
		me._herd = AnimalsScript.new()
		me.add_child(me._herd)
	var pw := pen_size()
	me._herd.area = Rect2(-pw.x + 0.3, -0.1, pw.x * 2.0 - 0.6, pw.y)   # der Pferch vor dem Stall
	me._herd.set_animals(me.animals)


## Das Gebäude (neu) aufbauen: Haupthaus, was die Stufe mitbringt (Wirtshaus, Schmiede, Mühle) und die Ausstattung der
## Wabe (34. Chat, Max: „die Gebäude sollen die Wabe mit ihren Stufen immer weiter ausfüllen und schön machen“).
func _build_house() -> void:
	me._plot.visible = false
	if me._house:
		me._house.queue_free()
	me._sails = null
	me._house = Node3D.new()
	me.add_child(me._house)
	_build_main()
	if me.kind == "workshop" and me.level >= 2:
		_make_forge()   # 23. Chat: aus der Werkstatt wird eine Schmiede
	if me.kind == "bakery" and me.level >= 2:
		_make_mill()    # 29. Chat: Mühle an der Bäckerei
	_build_deco()
	if BuildingData.LOOK_3D.has(me.kind):
		_look_model()
	me.staff._build_seats()
	MeshMerge.merge(me._house)


func _build_main() -> void:
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color(0.32, 0.27, 0.22)
	var roof := StandardMaterial3D.new()
	roof.albedo_color = Color(0.2, 0.15, 0.12)
	if me.is_stall():
		_build_stall(wall, roof)
		return
	if me.kind == "fisherhut":
		_build_fisherhut(wall, roof)
	elif me.kind == "farm":
		_build_farm(wall, roof)
	elif me.kind == "charcoal":
		_build_charcoal(wall)
	elif me.kind == "mine":
		_build_mine(wall, roof)
	elif me.kind == "quarry":
		_build_quarry(wall)
	elif me.kind == "herbgarden":
		_build_herbgarden(wall)
	elif me.kind == "ashcatcher":
		_build_ashcatcher(wall)
	elif me.kind == "festground":
		_build_festground(wall)
	elif me.kind == "cemetery":
		_build_cemetery(wall)
	elif me.kind == "infirmary":
		_build_infirmary(wall, roof)
	elif me.kind == "house":
		_build_well(wall, roof)
		return
	else:
		_add_box(Vector3(3.4, 2.0, 3.0), Vector3(0, 1.0, 0), wall)
		_add_box(Vector3(3.8, 0.3, 3.4), Vector3(0, 2.2, 0), roof)
		if me.kind == "bakery" or me.kind == "smithy":
			# Backofen (Kuppel aus Stein) bzw. Esse mit Glut und Amboss, dazu ein Schornstein
			var stone := StandardMaterial3D.new()
			stone.albedo_color = Color(0.55, 0.52, 0.5)
			var ember := StandardMaterial3D.new()
			ember.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			ember.albedo_color = Color(1.0, 0.45, 0.12)
			_add_box(Vector3(0.45, 1.4, 0.45), Vector3(1.1, 2.9, -0.8), stone)
			if me.kind == "bakery":
				var dome := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.75
				sm.height = 1.1
				dome.mesh = sm
				dome.material_override = stone
				dome.position = Vector3(0, 0.3, 1.95)
				me._house.add_child(dome)
				_add_box(Vector3(0.4, 0.3, 0.1), Vector3(0, 0.3, 2.68), ember)
				var bread := StandardMaterial3D.new()
				bread.albedo_color = Color(0.75, 0.5, 0.25)
				for i in 3:
					_add_box(Vector3(0.3, 0.15, 0.2), Vector3(-1.3 + i * 0.35, 0.55, 1.8), bread)
				_add_box(Vector3(1.2, 0.08, 0.5), Vector3(-0.95, 0.45, 1.8), wall)   # Brett mit Broten
			else:
				_add_box(Vector3(1.0, 0.7, 0.8), Vector3(-0.6, 0.35, 1.9), stone)   # Esse
				_add_box(Vector3(0.6, 0.08, 0.5), Vector3(-0.6, 0.72, 1.9), ember)
				var iron := StandardMaterial3D.new()
				iron.albedo_color = Color(0.2, 0.2, 0.22)
				_add_box(Vector3(0.25, 0.45, 0.25), Vector3(0.7, 0.22, 1.9), wall)   # Klotz
				_add_box(Vector3(0.6, 0.15, 0.25), Vector3(0.7, 0.52, 1.9), iron)    # Amboss
		if me.kind == "sawmill":
			# Sägebock mit Stamm und ein Stapel Bretter
			var logs := StandardMaterial3D.new()
			logs.albedo_color = Color(0.5, 0.32, 0.18)
			var planks := StandardMaterial3D.new()
			planks.albedo_color = Color(0.75, 0.56, 0.32)
			_add_box(Vector3(0.15, 0.6, 0.15), Vector3(-1.2, 0.3, 1.9), logs)
			_add_box(Vector3(0.15, 0.6, 0.15), Vector3(0.2, 0.3, 1.9), logs)
			_add_box(Vector3(1.8, 0.3, 0.3), Vector3(-0.5, 0.75, 1.9), logs)
			for i in 4:
				_add_box(Vector3(1.2, 0.06, 0.4), Vector3(1.1, 0.04 + i * 0.07, 2.0), planks)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.4, 3, 3.0)
	shape.shape = box
	shape.position.y = 1.5
	# 32. Chat: kein schmaler Spalt zur Mauer, in dem der Held festhängt
	var gap: float = WorldScript.wall_gap(me.global_position.z - box.size.z / 2.0)
	box.size.z += gap
	shape.position.z -= gap / 2.0
	body.add_child(shape)
	me._house.add_child(body)


## Farm (29. Chat): Hof mit Scheunendach und Garbenstapel, ringsum die Felder (Pflöcke an den Ecken; was wächst,
## steht im Schild). Über die Felder kann man laufen (keine Kollision), der Hof ist fest.
func _build_farm(wall: Material, roof: Material) -> void:
	_add_box(Vector3(3.4, 2.2, 3.0), Vector3(0, 1.1, 0), wall)
	_add_box(Vector3(3.8, 0.4, 3.4), Vector3(0, 2.4, 0), roof)
	_add_box(Vector3(2.6, 0.45, 2.4), Vector3(0, 2.8, 0), roof)
	var sheaf := StandardMaterial3D.new()
	sheaf.albedo_color = Color(0.85, 0.7, 0.3)
	var front := (me.staff.work_spot_front() - me.global_position).normalized() * 1.85
	var side := front.cross(Vector3.UP).normalized()
	for i in 3:
		_add_box(Vector3(0.35, 0.6, 0.35), front + side * (-0.6 + i * 0.6) + Vector3(0, 0.3, 0), sheaf)
	for m in _plot_marks:
		m.queue_free()
	_plot_marks.clear()
	if me.farming.crops:
		me.farming.crops.queue_free()
	me.farming.crops = FieldCrops.new(me.plots)
	me.add_child(me.farming.crops)
	me.farming.crops.update(me.farming.cell_state, me.farming.cell_t)
	var stake := StandardMaterial3D.new()
	stake.albedo_color = Color(0.45, 0.33, 0.2)
	for s in me.plots:   # Pflöcke an den äußeren Ecken der Felder (20.12., Max: flache Acker-Keile und grüne Klötze raus)
		var a := deg_to_rad(30.0 + 60.0 * s)
		var d := Vector3(cos(a), 0, sin(a))
		var t1 := Config.yard_reach
		for k in [-1, 1]:
			_add_box(Vector3(0.1, 0.6, 0.1), d * t1 + Vector3(-d.z, 0, d.x) * t1 * tan(PI / 6.0) * k + Vector3(0, 0.3, 0),
					stake).set_meta("keep", true)


## 23. Chat: Aus der Werkstatt wird eine Schmiede – Esse mit Glut, Amboss und Schornstein.
func _make_forge() -> void:
	if me._house == null:
		return
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.55, 0.52, 0.5)
	var ember := StandardMaterial3D.new()
	ember.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember.albedo_color = Color(1.0, 0.45, 0.12)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.2, 0.2, 0.22)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.3, 0.18)
	_add_box(Vector3(0.45, 1.4, 0.45), Vector3(1.1, 2.9, -0.8), stone)       # Schornstein
	_add_box(Vector3(1.0, 0.7, 0.8), Vector3(-0.6, 0.35, 1.9), stone)        # Esse
	_add_box(Vector3(0.6, 0.08, 0.5), Vector3(-0.6, 0.72, 1.9), ember)
	_add_box(Vector3(0.25, 0.45, 0.25), Vector3(0.7, 0.22, 1.9), wood)       # Klotz
	_add_box(Vector3(0.6, 0.15, 0.25), Vector3(0.7, 0.52, 1.9), iron)        # Amboss


func _add_prism(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = size
	m.mesh = pm
	m.material_override = mat
	m.position = pos
	me._house.add_child(m)
	return m


## Stall: halbe Breite und Tiefe des Pferchs vor dem Stall (wächst mit der Stufe).
func pen_size() -> Vector2:
	var l := clampi(me.level, 1, Building.MAX_LEVEL)
	return [Vector2(1.8, 1.8), Vector2(2.6, 2.6), Vector2(3.3, 3.3)][l - 1]


## Wohnwabe: Platz mit Brunnen in der Mitte (die Häuser ringsum sind eigene Knoten, fortress.life.add_homes).
func _build_well(wall: Material, roof: Material) -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.5, 0.49, 0.47)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.12, 0.2, 0.26)
	var ring := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.6
	cm.bottom_radius = 0.65
	cm.height = 0.7
	cm.radial_segments = 10
	ring.mesh = cm
	ring.material_override = stone
	ring.position.y = 0.35
	me._house.add_child(ring)
	_add_box(Vector3(0.8, 0.05, 0.8), Vector3(0, 0.68, 0), water)
	for sx in [-1, 1]:
		_add_box(Vector3(0.12, 1.6, 0.12), Vector3(sx * 0.6, 0.8, 0), wall)
	_add_prism(Vector3(1.6, 0.5, 1.0), Vector3(0, 1.85, 0), roof)
	var gravel := StandardMaterial3D.new()
	gravel.albedo_color = Color(0.36, 0.33, 0.29)
	gravel.render_priority = Material.RENDER_PRIORITY_MIN
	var plaza := MeshInstance3D.new()
	var pc := CylinderMesh.new()
	pc.top_radius = Config.home_ring - 1.2
	pc.bottom_radius = pc.top_radius
	pc.height = 0.02
	pc.radial_segments = 12
	plaza.mesh = pc
	plaza.material_override = gravel
	plaza.position.y = 0.012
	plaza.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	me._house.add_child(plaza)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.65
	cs.height = 1.4
	shape.shape = cs
	shape.position.y = 0.7
	body.add_child(shape)
	me._house.add_child(body)


# --- Ausstattung der Wabe je Stufe (34. Chat) -------------------------------------------------------------
## Was rund um das Haupthaus dazukommt: je Stufe 2 Stücke mehr (Stufe 2: 2, Stufe 3: 4), dazu ab Stufe 3 ein
## niedriger Zaun am Wabenrand (offen zur Vorderseite) und eine Laterne. Die Stücke stehen auf festen Plätzen
## Richtung der Wabenecken; Plätze vor dem Haus, in der Mauer, außerhalb des Lagers oder im Haupthaus bleiben frei.
const DECO := {
	"woodcutter": ["logs", "stump", "logs", "shed"], "gatherer": ["baskets", "mushbed", "mushbed", "shed"],
	"storehouse": ["crates", "barrels", "sacks", "crates"], "kitchen": ["barrels", "woodpile", "sacks", "bench"],
	"sawmill": ["boards", "logs", "boards", "shed"],
	"charcoal": ["woodpile", "coal", "logs", "shed"], "mine": ["ore", "cart", "ore", "boards"],
	"quarry": ["stones", "stones", "cart", "boards"],
	"workshop": ["boards", "crates", "barrels", "rack"], "bakery": ["sacks", "woodpile", "sacks", "bench"],
	"cattle": ["hay", "trough", "hay", "shed"], "pigsty": ["trough", "mud", "hay", "shed"],
	"henhouse": ["hay", "coop", "trough", "coop"], "sheepfold": ["hay", "trough", "hay", "shed"],
	"herbgarden": ["bed", "bed", "bed", "baskets"], "ashcatcher": ["barrels", "rack", "barrels", "shed"], "cemetery": ["tree", "bench", "tree", "bed"],
	"festground": ["bench", "barrels", "bench", "tree"],
	"infirmary": ["bed", "bench", "rack", "barrels"],
	"farm": [], "house": [], "altar": [],


}

const DECO_ANGLES := [0.0, 60.0, 120.0, 180.0, 240.0, 300.0]


## Freie Plätze für die Ausstattung (Winkel in Grad), vom Hauseingang aus gesehen erst die Seiten, dann hinten.
func _deco_slots() -> Array:
	var c := me.global_position
	var fr := me.staff.work_spot_front() - me.global_position
	var front := rad_to_deg(atan2(fr.z, fr.x))
	var hs := me.footprint() / 2.0 + Vector2(0.9, 0.9)
	var out := []
	for a in DECO_ANGLES:
		var p := Hex.spot(c, a, Config.deco_ring)
		var o := p - me.global_position
		if absf(angle_difference(deg_to_rad(a), deg_to_rad(front))) < deg_to_rad(40.0):
			continue                   # vor dem Haus bleibt frei (Arbeitsplatz, Eingang)
		if absf(o.x) < hs.x and absf(o.z) < hs.y:
			continue                   # im Haupthaus
		if not Hex.on_side(c, p, 1.0) or not me.get_parent().construction.is_free_ground(p, 0.8):
			continue
		out.append(a)
	out.sort_custom(func(x, y): return absf(angle_difference(deg_to_rad(x), deg_to_rad(front))) > absf(angle_difference(deg_to_rad(y), deg_to_rad(front))))
	return out


func _build_deco() -> void:
	if me.level < 2 or not DECO.has(me.kind) or BuildingData.LOOK_3D.has(me.kind) or not me.get_parent() is Fortress:
		return
	var list: Array = DECO[me.kind]
	var n := mini(2 * (me.level - 1), list.size())
	var slots := _deco_slots()
	var c := me.global_position
	for i in mini(n, slots.size()):
		var p: Vector3 = Hex.spot(c, slots[i], Config.deco_ring) - me.global_position
		_prop(list[i], p, deg_to_rad(slots[i]))
	if me.level >= 3 and me.kind != "farm" and me.kind != "house":
		_fence(c)
		var post := StandardMaterial3D.new()
		post.albedo_color = Color(0.3, 0.22, 0.15)
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color(1.0, 0.72, 0.35)
		var lp := (me.staff.work_spot_front() - me.global_position).normalized() * 2.2
		lp += Vector3(-lp.z, 0, lp.x).normalized() * 1.6
		_add_box(Vector3(0.1, 1.8, 0.1), lp + Vector3(0, 0.9, 0), post)
		_add_box(Vector3(0.24, 0.3, 0.24), lp + Vector3(0, 1.85, 0), glow)


## Niedriger Zaun innen am Wabenrand (Stufe 3) – nicht zur Vorderseite, nicht an der Mauer.
func _fence(c: Vector3) -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.42, 0.31, 0.2)
	var fr := me.staff.work_spot_front() - me.global_position
	var front := atan2(fr.z, fr.x)
	var inset := Config.yard_reach - 0.1
	for i in 6:
		var a := deg_to_rad(30.0 + 60.0 * i)
		if absf(angle_difference(a, front)) < deg_to_rad(35.0):
			continue
		var d := Vector3(cos(a), 0, sin(a))
		var t := Vector3(-d.z, 0, d.x)
		var half := inset * tan(PI / 6.0) * 0.8
		var mid := c + d * inset
		var p0 := mid - t * half
		var p1 := mid + t * half
		if not Hex.on_side(c, p0, 0.5) or not Hex.on_side(c, p1, 0.5):
			continue
		if not me.get_parent().construction.is_free_ground(mid, 0.5):
			continue
		var m := mid - me.global_position
		var rail := _add_box(Vector3(half * 2.0, 0.08, 0.06), m + Vector3(0, 0.45, 0), wood)
		rail.rotation.y = -a + PI / 2.0
		var rail2 := _add_box(Vector3(half * 2.0, 0.08, 0.06), m + Vector3(0, 0.22, 0), wood)
		rail2.rotation.y = rail.rotation.y
		for k in 4:
			_add_box(Vector3(0.09, 0.6, 0.09), (p0 - me.global_position).lerp(p1 - me.global_position, k / 3.0) + Vector3(0, 0.3, 0), wood)


## Ein Stück Ausstattung an der Stelle p (relativ), zur Wabenmitte gedreht (a = Richtung von der Mitte, Bogenmaß).
func _prop(kind_p: String, p: Vector3, a: float) -> void:
	var rot := -a + PI / 2.0
	var mats := _prop_mats()
	var parts := []                  # [Größe, Lage (gedreht), Material]
	match kind_p:
		"logs", "woodpile":
			for i in 3:
				parts.append([Vector3(1.4, 0.24, 0.24), Vector3(0, 0.12 + i * 0.22, (i % 2) * 0.1), mats["log"]])
			if kind_p == "woodpile":
				parts.append([Vector3(1.4, 0.24, 0.24), Vector3(0, 0.12, 0.3), mats["log"]])
		"stump":
			parts.append([Vector3(0.5, 0.45, 0.5), Vector3(0, 0.22, 0), mats["log"]])
			parts.append([Vector3(0.08, 0.6, 0.08), Vector3(0.1, 0.6, 0), mats["dark"]])
			parts.append([Vector3(0.35, 0.18, 0.06), Vector3(0.1, 0.85, 0), mats["iron"]])
		"boards":
			for i in 5:
				parts.append([Vector3(1.5, 0.06, 0.45), Vector3(0, 0.04 + i * 0.07, 0), mats["plank"]])
		"stones", "ore":
			var m: Material = mats["stone"] if kind_p == "stones" else mats["ore"]
			parts.append([Vector3(0.6, 0.45, 0.55), Vector3(-0.35, 0.22, 0), m])
			parts.append([Vector3(0.55, 0.4, 0.5), Vector3(0.35, 0.2, 0.05), m])
			parts.append([Vector3(0.5, 0.35, 0.45), Vector3(0, 0.62, 0), m])
		"coal":
			parts.append([Vector3(1.0, 0.35, 0.8), Vector3(0, 0.17, 0), mats["coal"]])
			parts.append([Vector3(0.6, 0.25, 0.5), Vector3(0, 0.45, 0), mats["coal"]])
		"crates":
			parts.append([Vector3(0.7, 0.6, 0.7), Vector3(-0.4, 0.3, 0), mats["plank"]])
			parts.append([Vector3(0.6, 0.5, 0.6), Vector3(0.4, 0.25, 0.1), mats["plank"]])
			parts.append([Vector3(0.55, 0.45, 0.55), Vector3(-0.35, 0.83, 0), mats["plank"]])
		"barrels":
			for i in 3:
				parts.append([Vector3(0.5, 0.7, 0.5), Vector3(-0.6 + i * 0.6, 0.35, (i % 2) * 0.25), mats["barrel"]])
		"sacks", "baskets":
			var m2: Material = mats["sack"] if kind_p == "sacks" else mats["basket"]
			for i in 3:
				parts.append([Vector3(0.45, 0.5, 0.4), Vector3(-0.5 + i * 0.5, 0.25, (i % 2) * 0.2), m2])
		"shed":
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					parts.append([Vector3(0.1, 1.5, 0.1), Vector3(sx * 0.7, 0.75, sz * 0.55), mats["log"]])
			parts.append([Vector3(1.7, 0.12, 1.4), Vector3(0, 1.55, 0), mats["roof"]])
			parts.append([Vector3(1.2, 0.5, 0.8), Vector3(0, 0.25, 0), mats["log"]])
		"tree":
			parts.append([Vector3(0.2, 1.4, 0.2), Vector3(0, 0.7, 0), mats["log"]])
			parts.append([Vector3(1.1, 0.9, 1.1), Vector3(0, 1.7, 0), mats["leaf"]])
			parts.append([Vector3(0.7, 0.6, 0.7), Vector3(0, 2.3, 0), mats["leaf"]])
		"bed", "mushbed":
			parts.append([Vector3(1.5, 0.12, 0.9), Vector3(0, 0.06, 0), mats["soil"]])
			for i in 3:
				parts.append([Vector3(0.3, 0.3, 0.3), Vector3(-0.5 + i * 0.5, 0.25, 0), mats["glow" if kind_p == "mushbed" else "herb"]])
		"bench":
			parts.append([Vector3(1.4, 0.08, 0.6), Vector3(0, 0.7, 0), mats["plank"]])
			parts.append([Vector3(0.1, 0.7, 0.1), Vector3(0, 0.35, 0), mats["log"]])
			for s in [-1, 1]:
				parts.append([Vector3(1.4, 0.07, 0.25), Vector3(0, 0.4, s * 0.55), mats["plank"]])
		"cart":
			parts.append([Vector3(1.4, 0.4, 0.8), Vector3(0, 0.55, 0), mats["plank"]])
			for s in [-1, 1]:
				parts.append([Vector3(0.5, 0.5, 0.08), Vector3(0, 0.3, s * 0.45), mats["dark"]])
			parts.append([Vector3(0.8, 0.06, 0.06), Vector3(1.0, 0.5, 0), mats["log"]])
		"hay":
			parts.append([Vector3(0.9, 0.5, 0.6), Vector3(-0.3, 0.25, 0), mats["hay"]])
			parts.append([Vector3(0.9, 0.5, 0.6), Vector3(0.4, 0.25, 0.1), mats["hay"]])
			parts.append([Vector3(0.9, 0.5, 0.6), Vector3(0, 0.75, 0.05), mats["hay"]])
		"trough":
			parts.append([Vector3(1.4, 0.35, 0.5), Vector3(0, 0.18, 0), mats["log"]])
			parts.append([Vector3(1.2, 0.03, 0.35), Vector3(0, 0.34, 0), mats["water"]])
		"mud":
			parts.append([Vector3(1.6, 0.03, 1.1), Vector3(0, 0.015, 0), mats["mud"]])
		"coop":
			parts.append([Vector3(0.8, 0.6, 0.6), Vector3(0, 0.45, 0), mats["log"]])
			parts.append([Vector3(1.0, 0.1, 0.8), Vector3(0, 0.8, 0), mats["roof"]])
			parts.append([Vector3(0.08, 0.3, 0.08), Vector3(0, 0.15, 0), mats["dark"]])
		"rack", "hides":
			for s in [-1, 1]:
				parts.append([Vector3(0.08, 1.3, 0.08), Vector3(s * 0.65, 0.65, 0), mats["log"]])
			parts.append([Vector3(1.4, 0.07, 0.07), Vector3(0, 1.25, 0), mats["log"]])
			parts.append([Vector3(0.5, 0.7, 0.04), Vector3(-0.3, 0.85, 0), mats["hide"]])
			parts.append([Vector3(0.45, 0.6, 0.04), Vector3(0.32, 0.9, 0), mats["hide" if kind_p == "hides" else "plank"]])
		"target":
			parts.append([Vector3(0.75, 0.75, 0.1), Vector3(0, 0.85, 0), mats["sack"]])
			parts.append([Vector3(0.35, 0.35, 0.12), Vector3(0, 0.85, 0), mats["red"]])
			parts.append([Vector3(0.08, 0.6, 0.08), Vector3(0, 0.3, 0.1), mats["log"]])
		"reeds":
			for i in 5:
				parts.append([Vector3(0.06, 0.9 + (i % 3) * 0.2, 0.06), Vector3(-0.4 + i * 0.2, 0.5, (i % 2) * 0.2), mats["herb"]])
		"boat":
			parts.append([Vector3(1.4, 0.25, 0.55), Vector3(0, 0.13, 0), mats["plank"]])
			parts.append([Vector3(1.0, 0.05, 0.4), Vector3(0, 0.27, 0), mats["dark"]])
	var basis := Basis(Vector3.UP, rot)
	for pt in parts:
		var m3 := _add_box(pt[0], p + basis * pt[1], pt[2])
		m3.rotation.y = rot


static var _pmats := {}


## Gemeinsame Materialien der Ausstattung (einmal für alle Gebäude).
static func _prop_mats() -> Dictionary:
	if not _pmats.is_empty():
		return _pmats
	var out := _pmats
	var cols := {"log": Color(0.45, 0.3, 0.18), "dark": Color(0.22, 0.17, 0.12), "iron": Color(0.3, 0.3, 0.32),
			"plank": Color(0.66, 0.5, 0.3), "stone": Color(0.52, 0.5, 0.47), "ore": Color(0.5, 0.32, 0.24),
			"coal": Color(0.1, 0.1, 0.1), "barrel": Color(0.5, 0.32, 0.17), "sack": Color(0.75, 0.7, 0.56),
			"basket": Color(0.6, 0.46, 0.25), "roof": Color(0.2, 0.15, 0.12), "leaf": Color(0.22, 0.4, 0.2),
			"soil": Color(0.3, 0.22, 0.14), "herb": Color(0.35, 0.6, 0.3), "glow": Color(0.5, 0.9, 0.8),
			"hay": Color(0.78, 0.66, 0.32), "water": Color(0.15, 0.3, 0.4), "mud": Color(0.28, 0.2, 0.13),
			"hide": Color(0.6, 0.42, 0.28), "red": Color(0.7, 0.2, 0.15)}
	for k in cols:
		var m := StandardMaterial3D.new()
		m.albedo_color = cols[k]
		if k == "glow":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		out[k] = m
	return out


func _add_box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	me._house.add_child(m)
	return m


## Stall: Holzschuppen hinten, eingezäunter Pferch vorn (dort laufen die Tiere).
func _build_stall(wall: Material, roof: Material) -> void:
	var h := 1.7 if me.kind != "henhouse" else 1.3
	_add_box(Vector3(3.4, h, 1.4), Vector3(0, h / 2.0, -1.2), wall)
	_add_box(Vector3(3.8, 0.25, 1.8), Vector3(0, h + 0.12, -1.2), roof)
	if me.kind == "henhouse":
		var perch := StandardMaterial3D.new()
		perch.albedo_color = Color(0.55, 0.4, 0.25)
		_add_box(Vector3(0.6, 0.5, 0.06), Vector3(0.8, 0.25, -0.48), perch)   # Hühnerleiter
	var fence := StandardMaterial3D.new()
	fence.albedo_color = Color(0.48, 0.36, 0.22)
	var pw := pen_size()             # 34. Chat: jede Stufe ein größerer Pferch
	for sx in [-1, 1]:
		_add_box(Vector3(0.08, 0.6, pw.y + 0.3), Vector3(sx * pw.x, 0.3, (pw.y - 0.3) / 2.0), fence)
	_add_box(Vector3(pw.x * 2.0, 0.6, 0.08), Vector3(0, 0.3, pw.y), fence)
	if pw.x > 1.9:
		for sx in [-1, 1]:
			_add_box(Vector3(pw.x - 1.7, 0.6, 0.08), Vector3(sx * (pw.x + 1.7) / 2.0, 0.3, -0.45), fence)
	var straw := StandardMaterial3D.new()
	straw.albedo_color = Color(0.45, 0.4, 0.25) if me.kind != "pigsty" else Color(0.35, 0.27, 0.18)
	_add_box(Vector3(pw.x * 2.0 - 0.1, 0.04, pw.y + 0.3), Vector3(0, 0.02, (pw.y - 0.3) / 2.0), straw)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.4, 2.0, 1.4)
	shape.shape = box
	shape.position = Vector3(0, 1.0, -1.2)
	body.add_child(shape)
	me._house.add_child(body)


## Köhlerei: rauchender Kohlenmeiler (Erdhügel), Holzstapel und ein kleiner Unterstand.
func _build_charcoal(wall: Material) -> void:
	var earth := StandardMaterial3D.new()
	earth.albedo_color = Color(0.18, 0.16, 0.14)
	var mound := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.3
	sm.height = 1.6
	mound.mesh = sm
	mound.material_override = earth
	mound.position = Vector3(-0.3, 0.1, 0.2)
	me._house.add_child(mound)
	var smoke := StandardMaterial3D.new()
	smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke.albedo_color = Color(0.6, 0.6, 0.6, 0.35)
	for i in 3:
		_add_box(Vector3(0.3 + i * 0.15, 0.3, 0.3 + i * 0.15), Vector3(-0.3 + i * 0.1, 1.1 + i * 0.45, 0.2), smoke)
	var logs := StandardMaterial3D.new()
	logs.albedo_color = Color(0.5, 0.32, 0.18)
	for i in 3:
		_add_box(Vector3(0.22, 0.22, 1.4), Vector3(1.3, 0.12 + i * 0.22, 0.2), logs)
	_add_box(Vector3(0.8, 0.1, 0.8), Vector3(1.3, 1.4, -1.2), wall)
	for sx in [-1, 1]:
		_add_box(Vector3(0.08, 1.4, 0.08), Vector3(1.3 + sx * 0.35, 0.7, -1.2), wall)


## Eisenmine: Stolleneingang mit Holzrahmen (zur Mauer hin, in den Fels), Erzhaufen und eine Lore.
func _build_mine(wall: Material, roof: Material) -> void:
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.4, 0.38, 0.37)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.05, 0.05, 0.06)
	var ore := StandardMaterial3D.new()
	ore.albedo_color = Color(0.5, 0.35, 0.3)
	_add_box(Vector3(3.4, 1.8, 1.6), Vector3(0, 0.9, -1.0), rock)
	_add_box(Vector3(1.2, 1.3, 0.1), Vector3(0, 0.65, -0.15), dark)          # Stolleneingang
	for sx in [-1, 1]:
		_add_box(Vector3(0.18, 1.5, 0.18), Vector3(sx * 0.7, 0.75, -0.1), wall)
	_add_box(Vector3(1.7, 0.18, 0.22), Vector3(0, 1.5, -0.1), wall)
	_add_box(Vector3(1.0, 0.45, 0.8), Vector3(-1.0, 0.22, 1.0), ore)          # Erzhaufen
	_add_box(Vector3(0.7, 0.4, 0.5), Vector3(0.9, 0.35, 0.9), roof)           # Lore
	_add_box(Vector3(0.05, 0.03, 2.0), Vector3(0.75, 0.02, 0.6), wall)
	_add_box(Vector3(0.05, 0.03, 2.0), Vector3(1.05, 0.02, 0.6), wall)


## Steinbruch: Felswand an der Mauer, gehauene Blöcke, ein Mühlstein.
func _build_quarry(wall: Material) -> void:
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.5, 0.48, 0.46)
	_add_box(Vector3(3.6, 2.2, 1.4), Vector3(0, 1.1, -1.1), rock)
	_add_box(Vector3(2.4, 1.2, 0.8), Vector3(-0.4, 0.6, -0.2), rock)
	for i in 3:
		_add_box(Vector3(0.6, 0.4, 0.5), Vector3(-1.2 + i * 0.75, 0.2, 1.1), rock)
	var ms := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.55
	cm.bottom_radius = 0.55
	cm.height = 0.25
	ms.mesh = cm
	ms.material_override = rock
	ms.rotation.x = PI / 2.0
	ms.position = Vector3(1.3, 0.55, 0.6)
	me._house.add_child(ms)
	_add_box(Vector3(0.15, 1.4, 0.15), Vector3(1.6, 0.7, -0.3), wall)   # Hebebaum


## Kräutergarten: Beete mit Kräutern (Klötze, bis das Bild geladen ist).
func _build_herbgarden(wall: Material) -> void:
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.3, 0.22, 0.15)
	var herb := StandardMaterial3D.new()
	herb.albedo_color = Color(0.4, 0.75, 0.4)
	var bloom := StandardMaterial3D.new()
	bloom.albedo_color = Color(0.75, 0.6, 0.95)
	for row in 3:
		var z := -1.1 + row * 1.1
		_add_box(Vector3(3.0, 0.12, 0.7), Vector3(0, 0.06, z), soil)
		for i in 5:
			_add_box(Vector3(0.3, 0.35, 0.3), Vector3(-1.2 + i * 0.6, 0.28, z), herb if (i + row) % 3 else bloom)
	for sz in [-1, 1]:
		_add_box(Vector3(3.6, 0.3, 0.06), Vector3(0, 0.15, sz * 1.75), wall)
	for sx in [-1, 1]:
		_add_box(Vector3(0.06, 0.3, 3.5), Vector3(sx * 1.8, 0.15, 0), wall)


## Aschefänger (16.12., Idee Max): vier Pfosten, zwei schräg gespannte Lederbahnen, die zur Urne in der Mitte laufen.
func _build_ashcatcher(wall: Material) -> void:
	var hide := StandardMaterial3D.new()
	hide.albedo_color = Color(0.38, 0.3, 0.24)
	var ash := StandardMaterial3D.new()
	ash.albedo_color = Color(0.45, 0.43, 0.41)
	var urn := StandardMaterial3D.new()
	urn.albedo_color = Color(0.3, 0.22, 0.18)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_add_box(Vector3(0.14, 2.4, 0.14), Vector3(sx * 1.6, 1.2, sz * 1.4), wall)
		var sheet := _add_box(Vector3(1.6, 0.05, 2.8), Vector3(sx * 0.85, 1.55, 0), hide)   # fällt zur Mitte hin ab
		sheet.rotation.z = sx * 0.45
		var dust := _add_box(Vector3(1.2, 0.03, 2.4), Vector3(sx * 0.85, 1.6, 0), ash)
		dust.rotation.z = sx * 0.45
	var pot := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.45
	cm.bottom_radius = 0.35
	cm.height = 0.9
	pot.mesh = cm
	pot.material_override = urn
	pot.position = Vector3(0, 0.45, 0)
	me._house.add_child(pot)
	_add_box(Vector3(0.7, 0.05, 0.7), Vector3(0, 0.91, 0), ash)


## Friedhof (elfter Chat): niedriger Zaun mit Tor, Kreuz in der Mitte. Die Grabsteine setzt die Festung (_update_graves).
func _build_cemetery(wall: Material) -> void:
	for side in [-1, 1]:
		_add_box(Vector3(3.8, 0.5, 0.1), Vector3(0, 0.25, side * 1.9), wall)    # Zaun vorn/hinten
		_add_box(Vector3(0.1, 0.5, 3.8), Vector3(side * 1.9, 0.25, 0), wall)    # Zaun links/rechts
	_add_box(Vector3(0.12, 1.3, 0.12), Vector3(0, 0.65, -1.5), wall)           # Kreuz
	_add_box(Vector3(0.6, 0.1, 0.1), Vector3(0, 1.0, -1.5), wall)


func _build_infirmary(wall: Material, roof: Material) -> void:
	var plaster := StandardMaterial3D.new()
	plaster.albedo_color = Color(0.55, 0.52, 0.46)
	_add_box(Vector3(3.0, 1.8, 2.6), Vector3(0, 0.9, -0.3), plaster)
	_add_box(Vector3(3.4, 0.3, 3.0), Vector3(0, 1.95, -0.3), roof)
	_add_box(Vector3(2.2, 0.3, 2.0), Vector3(0, 2.25, -0.3), roof)
	var herb := StandardMaterial3D.new()
	herb.albedo_color = Color(0.3, 0.45, 0.22)
	for i in 4:
		_add_box(Vector3(0.14, 0.35, 0.14), Vector3(-0.9 + i * 0.6, 1.55, 1.05), herb)   # Kräuterbündel
	var linen := StandardMaterial3D.new()
	linen.albedo_color = Color(0.75, 0.72, 0.62)
	_add_box(Vector3(0.7, 0.35, 1.5), Vector3(-0.9, 0.3, 1.8), wall)                 # Liege
	_add_box(Vector3(0.6, 0.06, 1.3), Vector3(-0.9, 0.5, 1.8), linen)
	_add_box(Vector3(0.55, 0.45, 0.55), Vector3(1.0, 0.23, 1.6), wall)               # Bottich


## Festplatz (Stufe 8): Maibaum mit Wimpeln, Tische mit Bänken.
func _build_festground(wall: Material) -> void:
	_add_box(Vector3(0.18, 3.2, 0.18), Vector3(0, 1.6, 0), wall)                # Maibaum
	var colors := [Color(0.9, 0.25, 0.2), Color(0.95, 0.8, 0.25), Color(0.3, 0.55, 0.9), Color(0.4, 0.75, 0.35)]
	for i in 8:
		var m := StandardMaterial3D.new()
		m.albedo_color = colors[i % 4]
		var a := i * TAU / 8.0
		_add_box(Vector3(0.22, 0.28, 0.03), Vector3(cos(a) * 0.45, 2.7 - (i % 2) * 0.25, sin(a) * 0.45), m)
	var wreath := StandardMaterial3D.new()
	wreath.albedo_color = Color(0.3, 0.55, 0.25)
	_add_box(Vector3(0.7, 0.12, 0.7), Vector3(0, 2.95, 0), wreath)
	for sx in [-1, 1]:
		_add_box(Vector3(0.6, 0.08, 1.8), Vector3(sx * 1.2, 0.55, 0), wall)     # Tisch
		for leg in [-0.7, 0.7]:
			_add_box(Vector3(0.08, 0.5, 0.08), Vector3(sx * 1.2, 0.27, leg), wall)
		_add_box(Vector3(0.25, 0.06, 1.8), Vector3(sx * 1.65, 0.32, 0), wall)    # Bank


## Bäckerei mit Mühle (29. Chat): runder Mühlturm neben dem Haus, oben vier Flügel, die sich drehen.
func _make_mill() -> void:
	if me._house == null:
		return
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.6, 0.57, 0.52)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.32, 0.2)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.78, 0.74, 0.64)
	var tower := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.65
	cm.bottom_radius = 0.9
	cm.height = 5.2
	tower.mesh = cm
	tower.material_override = stone
	tower.position = Vector3(-1.2, 2.6, -1.0)
	me._house.add_child(tower)
	var cap := MeshInstance3D.new()
	var cc := CylinderMesh.new()
	cc.top_radius = 0.05
	cc.bottom_radius = 0.8
	cc.height = 0.9
	cap.mesh = cc
	cap.material_override = wood
	cap.position = Vector3(-1.2, 5.65, -1.0)
	me._house.add_child(cap)
	me._sails = Node3D.new()
	me._sails.position = Vector3(-1.2, 4.8, -0.25)  # Nabe an der Turmseite, Flügel über dem Dach
	me._house.add_child(me._sails)
	for i in 4:
		var arm := Node3D.new()
		arm.rotation.z = i * PI / 2.0
		me._sails.add_child(arm)
		for part in [[Vector3(0.1, 1.9, 0.08), Vector3(0, 1.0, 0), wood], [Vector3(0.5, 1.5, 0.03), Vector3(0.3, 1.15, 0), cloth]]:
			var m := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = part[0]
			m.mesh = bm
			m.material_override = part[2]
			m.position = part[1]
			arm.add_child(m)
	var sack := StandardMaterial3D.new()
	sack.albedo_color = Color(0.85, 0.82, 0.72)
	for i in 2:
		_add_box(Vector3(0.4, 0.5, 0.35), Vector3(1.4 - i * 0.5, 0.25, 1.9), sack)   # Mehlsäcke


## Fischerhütte: kleine Hütte mit Steg zum Bach (nach Osten), Netz und Reuse.
func _build_fisherhut(wall: Material, roof: Material) -> void:
	_add_box(Vector3(1.8, 1.4, 1.6), Vector3(-0.3, 0.7, 0), wall)
	_add_box(Vector3(2.2, 0.25, 2.0), Vector3(-0.3, 1.55, 0), roof)
	_add_box(Vector3(1.4, 0.2, 1.4), Vector3(-0.3, 1.8, 0), roof)
	var plank := StandardMaterial3D.new()
	plank.albedo_color = Color(0.45, 0.33, 0.22)
	_add_box(Vector3(1.8, 0.1, 0.7), Vector3(1.4, 0.15, 0.3), plank)   # Steg
	for z in [0.0, 0.6]:
		_add_box(Vector3(0.1, 0.5, 0.1), Vector3(2.2, 0.15, z), plank)
	var net := StandardMaterial3D.new()
	net.albedo_color = Color(0.6, 0.58, 0.5)
	_add_box(Vector3(0.05, 0.9, 1.0), Vector3(0.75, 0.6, -0.7), net)    # Netz zum Trocknen
	_add_box(Vector3(0.5, 0.35, 0.5), Vector3(0.9, 0.18, 0.95), plank)  # Fischkorb
