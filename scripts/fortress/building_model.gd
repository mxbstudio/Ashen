## 3D-Modell eines Gebäudes (aus building.gd ausgelagert, 20.12.): Haus der Aschewelt (LOOK_3D),
## Baustelle, Felder, Kollision, Ausstattung der Wabe je Stufe. me = das Gebäude.
class_name BuildingModel
extends RefCounted

const HpBar := preload("res://scripts/hp_bar.gd")
const WorldScript := preload("res://scripts/world.gd")
const AnimalsScript := preload("res://scripts/fortress/animals.gd")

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
	for w in me.wings:
		if w.herd == null:
			w.herd = AnimalsScript.new()
			w.herd.area = Rect2(-2.3, -0.1, 4.6, 2.6)
			w.add_child(w.herd)
	show_herd()


## Die Tiere gleichmäßig auf den Stall und seine Flügel verteilen.
func show_herd() -> void:
	var all := me.herds()
	for i in all.size():
		var part := {}
		for sp in me.animals:
			part[sp] = (me.animals[sp] + all.size() - 1 - i) / all.size()
		all[i].set_animals(part)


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
	bodies(me, me._house, me.level > 1)
	me.staff._build_seats()
	MeshMerge.merge(me._house)


func file() -> String:
	return BuildingData.look_file(me.kind, clampi(me.level, 1, Building.MAX_LEVEL + int(me.level > Building.MAX_LEVEL)), me.path, BuildingData.tall(me.global_position),
			posmod(int(floorf(me.position.x * 7.0 + me.position.z * 13.0)), 3), me.floors)   # Wohnhaus: fest je Platz


func _build_look() -> void:
	me.look = LookProp.building(file(), me.faces)
	me._house.add_child(me.look)
	var mi: MeshInstance3D = me.look.get_child(0)
	if mi.mesh.has_meta("fluegel"):   # Windmühle der Bäckerei
		var hub := Node3D.new()
		hub.transform = Transform3D(mi.basis, mi.basis * (mi.mesh.get_meta("fluegel") as Vector3))
		me.look.add_child(hub)
		me._sails = LookProp.building("fluegel")
		hub.add_child(me._sails)


## Feste Körper von q (Haupthaus oder Flügel) unter root: das Haus (Stall: der Schuppen hinten), bei Mine, Steinbruch und
## Farm ab Stufe 2 (annex) der Anbau links.
static func bodies(q: Node3D, root: Node3D, annex: bool) -> void:
	if q.kind in BuildingData.STALLS:
		_body(root, _box(Vector3(3.4, 2.0, 1.4)), Vector3(0, 1.0, -1.2))
	else:
		# 32. Chat: kein schmaler Spalt zur Mauer, in dem der Held festhängt
		var gap: float = WorldScript.wall_gap(q.global_position.z - 1.5)
		var fp: Vector2 = q.footprint()
		_body(root, _box(Vector3(fp.x, 3.0, fp.y + gap)), Vector3(0, 1.5, -gap / 2.0))
		if annex and is_instance_valid(q.look) and not BuildingData.is_slim(q.kind):
			_body(root, _box(Vector3(2.4, 3.0, 2.0) if q.faces else Vector3(2.0, 3.0, 2.4)), Vector3(-0.5, 1.5, -2.7) if q.faces else Vector3(-2.7, 1.5, -0.5))


static func _box(size: Vector3) -> BoxShape3D:
	var box := BoxShape3D.new()
	box.size = size
	return box


static func _body(root: Node3D, shape: Shape3D, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	var body := StaticBody3D.new()
	body.add_child(cs)
	root.add_child(body)


## Farm: ringsum wächst Getreide. Man kann hindurchlaufen.
func _build_fields() -> void:
	for c in me.farming.crops:
		c.queue_free()
	me.farming.crops.assign(me.parts().map(func(q): return FieldCrops.new(me, q)))
	for c in me.farming.crops:
		me.add_child(c)
	me.farming.show_crops()
