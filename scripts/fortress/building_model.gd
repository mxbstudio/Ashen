## 3D-Modell eines Gebäudes (aus building.gd ausgelagert, 20.12.): Haus der Aschewelt (LOOK_3D),
## Baustelle, Felder, Kollision, Ausstattung der Wabe je Stufe. me = das Gebäude.
class_name BuildingModel
extends RefCounted

const HpBar := preload("res://scripts/hp_bar.gd")
const WorldScript := preload("res://scripts/world.gd")
const AnimalsScript := preload("res://scripts/fortress/animals.gd")

var _plot_marks: Array[MeshInstance3D] = []   # Baustelle: die Felder sind schon abgesteckt

var me: Building


func _init(host: Building) -> void:
	me = host


## Bodenfläche unter Baustellen (20. Chat: beleuchtet wie der Boden, über der Dunkelheit).
static func mat_plot() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.85, 0.65, 0.4, 0.28)
	mat.render_priority = LookProp.OVER_DARK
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


func _make_herd() -> void:
	if not me.is_stall():
		return
	if me._herd == null:
		me._herd = AnimalsScript.new()
		me.add_child(me._herd)
	var pw := pen_size()
	me._herd.area = Rect2(-pw.x + 0.3, -0.1, pw.x * 2.0 - 0.6, pw.y)   # der Pferch vor dem Stall
	me._herd.set_animals(me.animals)


## Stall: halbe Breite und Tiefe des Pferchs vor dem Stall (wächst mit der Stufe).
func pen_size() -> Vector2:
	var l := clampi(me.level, 1, Building.MAX_LEVEL)
	return [Vector2(1.8, 1.8), Vector2(2.6, 2.6), Vector2(3.3, 3.3)][l - 1]


## Das Gebäude (neu) aufbauen: Modell der Stufe, Kollision und was sonst zur Wabe gehört.
func _build_house() -> void:
	me._plot.visible = false
	if me._house:
		me._house.queue_free()
	me._sails = null
	me._house = Node3D.new()
	me.add_child(me._house)
	if BuildingData.LOOK_3D.has(me.kind):
		_build_look()
	if me.kind == "farm":
		_build_fields()
	_build_bodies()
	me.staff._build_seats()
	MeshMerge.merge(me._house)


func _build_look() -> void:
	var file := BuildingData.look_file(me.kind, clampi(me.level, 1, Building.MAX_LEVEL + int(me.path != "")), me.path, BuildingData.tall(me.global_position))
	me.look = LookProp.building(file, BuildingData.faces_x(me.kind, me.global_position))
	me._house.add_child(me.look)
	var mi: MeshInstance3D = me.look.get_child(0)
	if mi.mesh.has_meta("fluegel"):   # Windmühle der Bäckerei
		var hub := Node3D.new()
		hub.transform = Transform3D(mi.basis, mi.basis * (mi.mesh.get_meta("fluegel") as Vector3))
		me.look.add_child(hub)
		me._sails = LookProp.building("fluegel")
		hub.add_child(me._sails)


## Feste Körper: Haupthaus (Stall: der Schuppen hinten, Wohnwabe: der Brunnen) und bei Mine, Steinbruch und Farm ab Stufe 2 der Anbau links.
func _build_bodies() -> void:
	if me.kind == "house":
		var well := CylinderShape3D.new()
		well.radius = 0.65
		well.height = 1.4
		_body(well, Vector3(0, 0.7, 0))
	elif me.is_stall():
		_body(_box(Vector3(3.4, 2.0, 1.4)), Vector3(0, 1.0, -1.2))
	else:
		# 32. Chat: kein schmaler Spalt zur Mauer, in dem der Held festhängt
		var gap: float = WorldScript.wall_gap(me.global_position.z - 1.5)
		_body(_box(Vector3(3.4, 3.0, 3.0 + gap)), Vector3(0, 1.5, -gap / 2.0))
		if me.level > 1 and is_instance_valid(me.look) and not BuildingData.is_slim(me.kind):
			var flip: bool = me.look.get_meta("flip")
			_body(_box(Vector3(2.4, 3.0, 2.0) if flip else Vector3(2.0, 3.0, 2.4)), Vector3(-0.5, 1.5, -2.7) if flip else Vector3(-2.7, 1.5, -0.5))


static func _box(size: Vector3) -> BoxShape3D:
	var box := BoxShape3D.new()
	box.size = size
	return box


func _body(shape: Shape3D, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	var body := StaticBody3D.new()
	body.add_child(cs)
	me._house.add_child(body)


## Farm: ringsum die Felder mit Pflöcken an den äußeren Ecken (20.12., Max: flache Acker-Keile raus). Man kann hindurchlaufen.
func _build_fields() -> void:
	for m in _plot_marks:
		m.queue_free()
	_plot_marks.clear()
	if me.farming.crops:
		me.farming.crops.queue_free()
	me.farming.crops = FieldCrops.new(me.plots)
	me.add_child(me.farming.crops)
	me.farming.crops.update(me.farming.cell_state, me.farming.cell_t)
	for s in me.plots:
		var a := deg_to_rad(30.0 + 60.0 * s)
		var d := Vector3(cos(a), 0, sin(a)) * Config.yard_reach
		for k in [-1, 1]:
			var p: Vector3 = d + Vector3(-d.z, 0, d.x) * tan(PI / 6.0) * k
			Holzbau.pole(me._house, p, p + Vector3(0.04, 0.65, 0.0), 0.05)


