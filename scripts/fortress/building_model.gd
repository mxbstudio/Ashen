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


## Gerüst um den Teil, an dem gebaut wird (me.yard): Pfosten, Riegel, Streben und Laufbretter. Steht dort schon ein Haus,
## geht es ringsum bis unter den First, sonst ist es der Rahmen einer neuen Baustelle.
func _make_site() -> void:
	me._site = Node3D.new()
	me.yard.add_child(me._site)
	var half: Vector2 = me.yard.footprint() / 2.0
	var mid := Vector3.ZERO
	var tall := 2.2
	if is_instance_valid(me.yard.look):
		var mi: MeshInstance3D = me.yard.look.get_child(0)
		var bb: AABB = me.yard.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
		half = Vector2(bb.size.x, bb.size.z) / 2.0 + Vector2(0.25, 0.25)
		mid = (bb.position + bb.size / 2.0) * Vector3(1, 0, 1)
		tall = maxf(bb.end.y * 0.8, 2.2)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.30, 0.25, 0.20)
	var beam := func(a: Vector3, b: Vector3, wide: float, high: float) -> void:
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(wide, high, a.distance_to(b) + 0.15)
		m.mesh = box
		m.material_override = wood
		m.basis = Basis.looking_at(b - a, Vector3.RIGHT if absf((b - a).normalized().y) > 0.9 else Vector3.UP)
		m.position = mid + (a + b) / 2.0
		me._site.add_child(m)
	var ring := [Vector3(-half.x, 0, half.y), Vector3(half.x, 0, half.y), Vector3(half.x, 0, -half.y), Vector3(-half.x, 0, -half.y)]
	var floors := maxi(roundi(tall / 2.0), 1)
	for i in 4:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		var n := maxi(roundi(a.distance_to(b) / 2.4), 1)
		for k in n:   # Pfosten, jeder anders hoch und etwas schief
			var p := a.lerp(b, float(k) / n)
			beam.call(p, p + Vector3(0.05 * sin(k * 7.0 + i), tall + 0.35 + 0.25 * sin(k * 5.0 + i * 2.0), 0.05 * cos(k * 4.0 + i)), 0.11, 0.11)
		for f in range(1, floors + 1):
			var up := Vector3.UP * (tall * f / floors - 0.15)
			beam.call(a + up, b + up, 0.07, 0.09)
			if floors > 1 and f < floors:   # Laufbretter
				var out := (a + b).normalized() * 0.22
				beam.call(a + up + out, b + up + out, 0.42, 0.05)
		if floors > 1:
			beam.call(a + Vector3.UP * 0.1, a.lerp(b, 1.0 / n) + Vector3.UP * (tall / floors), 0.06, 0.06)
	MeshMerge.merge(me._site)
	me._bar = Node3D.new()
	me._bar.set_script(HpBar)
	me.yard.add_child(me._bar)
	me._bar.setup(1.6)
	me._bar.position = mid + Vector3.UP * (tall + 0.6)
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
