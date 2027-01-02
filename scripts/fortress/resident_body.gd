## Figur und Ausrüstung eines Bewohners (aus resident.gd ausgelagert, 20.12.): Bewegung und Arbeits-Animation
## der Figur, Karren beim Tragen, Wachausrüstung (Helm, Schild, Wams) nehmen, zeigen, zurückgeben. me = der Bewohner.
class_name ResidentBody
extends RefCounted

var _wgear_meshes := {}
var _cart: Node3D                   # Karren seines Gebäudes (nur beim Tragen sichtbar, 15.12.)
var _sheaf: MeshInstance3D          # Garbe auf den Armen (erst gebaut, wenn er Getreide trägt)
var _last_pos := Vector3.ZERO
var _look := ""                     # Körper, den die Figur gerade trägt
var _rank := 0                      # gezeigte Stufe (Resident.rank)
var _badge: MeshInstance3D          # ihr Aufsatz (Kragen, Glutanhänger)
var _plate: MeshInstance3D          # Rüstung der Iron Guard
var _umriss: Umriss                 # Randlicht + Umriss, wenn er verdeckt steht

var me: Resident

var _cart_load_mesh: MeshInstance3D


func _init(host: Resident) -> void:
	me = host


## Hat sein Gebäude einen Karren? (Wunsch Max, 15.12.)
func _has_cart() -> bool:
	return me.job != null and is_instance_valid(me.job) and me.job.get("cart") == true


## Einfacher Handkarren vor dem Bewohner (Kasten, zwei Räder, Ladung).
func _build_cart() -> void:
	_cart = Node3D.new()
	_cart.position = Vector3(0, 0, 1.0)
	me.add_child(_cart)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.4, 0.28, 0.16)
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.35, 1.1)
	box.mesh = bm
	box.material_override = wood
	box.position.y = 0.45
	_cart.add_child(box)
	for side in [-1, 1]:
		var w := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.28
		cm.bottom_radius = 0.28
		cm.height = 0.08
		cm.radial_segments = 10
		w.mesh = cm
		w.material_override = wood
		w.rotation.z = PI / 2.0
		w.position = Vector3(side * 0.5, 0.28, 0)
		_cart.add_child(w)
	_cart_load_mesh = MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.75, 0.3, 0.95)
	_cart_load_mesh.mesh = lm
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.55, 0.45, 0.3)
	_cart_load_mesh.material_override = lmat
	_cart_load_mesh.position.y = 0.75
	_cart.add_child(_cart_load_mesh)
	_cart.visible = false


## Getreide trägt er als Garbe auf den Armen (23.12., Max: einbringen), alles andere als Kiste auf dem Rücken.
func show_sheaf(on: bool) -> void:
	if _sheaf == null and on:
		_sheaf = MeshInstance3D.new()
		_sheaf.mesh = _sheaf_mesh()
		_sheaf.position = Vector3(0, 1.02, 0.34)
		_sheaf.rotation = Vector3(0, 0, PI / 2.0 - 0.12)
		me.add_child(_sheaf)
	if _sheaf:
		_sheaf.visible = on


static var _sheaf_shape: ArrayMesh


## Garbe: Halme, in der Mitte gebunden, oben die Ähren. Farben wie das reife Korn (getreide.gdshader).
static func _sheaf_mesh() -> ArrayMesh:
	if _sheaf_shape:
		return _sheaf_shape
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 70:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		var tone := Color(0.42, 0.32, 0.18) * rng.randf_range(0.6, 1.25)
		# [Höhe, Abstand von der Mitte, halbe Breite]
		var pts := [[-0.42, 0.13 * r, 0.006], [0.0, 0.075 * r, 0.007], [0.3, 0.15 * r, 0.007], [0.38, 0.18 * r, 0.022], [0.52, 0.23 * r, 0.004]]
		var j := rng.randf_range(-0.05, 0.05)
		for k in pts.size() - 1:
			var q := []
			for p in [pts[k], pts[k + 1]]:
				for s in [-1.0, 1.0]:
					q.append(out * p[1] + side * p[2] * s + Vector3(0, p[0] + j, 0))
			st.set_color(tone * (1.2 if k >= 2 else 0.85))
			st.set_normal((out + Vector3(0, 0.3, 0)).normalized())
			for v in [q[0], q[1], q[3], q[0], q[3], q[2]]:
				st.add_vertex(v)
	var band := CylinderMesh.new()
	band.top_radius = 0.085
	band.bottom_radius = 0.085
	band.height = 0.04
	band.radial_segments = 10
	st.set_color(Color(0.16, 0.11, 0.07))
	for v in band.get_faces():
		st.set_normal(Vector3(v.x, 0, v.z).normalized())
		st.add_vertex(v)
	_sheaf_shape = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	_sheaf_shape.surface_set_material(0, m)
	return _sheaf_shape


## ---------------------------------------------------------------- Ausrüstung für Wachen (15. Chat)
## Nimmt aus dem Lager, was ihm noch fehlt und dort liegt.
func wgear_take() -> void:
	var f := me._fort()
	if f == null or me.is_child():
		return
	var took := []
	for g in GearData.WATCH:
		if not me.wgear.has(g) and f.amount(g) >= 1.0:
			f.add_good(g, -1.0)
			me.wgear[g] = true
			took.append(GearData.WATCH[g]["name"])
			if g != "schild":
				me.hp += Config.watch_helm_hp if g == "wachhelm" else Config.watch_vest_hp   # mehr Leben gleich voll dazu
	if not took.is_empty():
		me._number("puts on: " + ", ".join(took), Color(0.75, 0.85, 1.0))
		_show_wgear()


## Alles zurück ins Lager (keine Patrouille/Wache mehr).
func wgear_return() -> void:
	if me.wgear.is_empty():
		return
	var f := me._fort()
	for g in me.wgear:
		if f:
			f.add_good(g, 1.0)
	me.wgear.clear()
	me.hp = minf(me.hp, me.max_hp())
	_show_wgear()


## Gestorben: jedes Teil bleibt mit Config.watch_drop_chance liegen (Max: 60 %), sonst ist es kaputt.
func wgear_drop() -> void:
	var f := me._fort()
	var i := 0
	for g in me.wgear:
		if f and me._rng.randf() < Config.watch_drop_chance:
			f.crafting.add_gear_drop(me.global_position + Vector3(0.6 * i - 0.6, 0, 0.4), g)
		i += 1
	me.wgear.clear()


func wgear_text() -> String:
	var n := []
	for g in GearData.WATCH:
		if me.wgear.has(g):
			n.append(GearData.WATCH[g]["name"])
	return ", ".join(n)


const TOOL_SOUND := {"axt": "chop", "hacke": "pick"}


## Kinder werden erwachsen, Geübte Proven, Geschmiedete Emberforged: Körper und Aufsatz nachziehen.
func _dress() -> void:
	var look := ResidentData.look(me.res_name, me.traits, me.is_child())
	if look != _look:
		_look = look
		me.fig.wear("bewohner/" + look)
		me.fig.mat.emission_energy_multiplier = GLOW
		var id := absi(hash(me.res_name))   # gleiche Eigenschaft, trotzdem nicht derselbe: Größe und Ton des Stoffs
		me.fig.root.scale = Vector3.ONE * (0.95 + 0.1 * (id % 11) / 10.0)
		var tone := 1.05 + 0.4 * (id / 11 % 13) / 12.0
		var warm := 0.06 * (id / 143 % 7 - 3) / 3.0
		me.fig.mat.albedo_color = Color(tone + warm, tone, tone - warm)
	if me.rank() == _rank:
		return
	if _rank == 1 and me.rank() == 2:
		me._fort().message.emit("%s is Proven. By the campfire you can forge the Proven in embers (Residents menu)" % me.res_name)
	_rank = me.rank()
	if _badge:
		_badge.queue_free()
		_badge = null
	if _rank >= 2:
		_badge = me.fig.adorn("bewohner/" + ("emberforged" if _rank == 3 else "proven"))
		_badge.material_override.emission_energy_multiplier = GLOW
		_umriss.refresh()


const GLOW := 3.0   # Leuchten von Kerzen, Glutkorb und Glutrissen


## Figur beim ersten Bild bauen (erst dann stehen Name und Eigenschaften fest), dann Tempo an die Animation geben.
func _fig_step(delta: float) -> void:
	if me.fig == null:
		me.fig = Figur.make(me, ResidentData.look(me.res_name, me.traits, me.is_child()))
		_umriss = Umriss.add(me.fig.root, Umriss.FOLK)
		_show_wgear()
		_last_pos = me.global_position
	_umriss.off = me.sick > 0.0
	_dress()
	if _plate == null and me.fight.iron:
		_plate = me.fig.adorn("bewohner/eisenwache")
		_umriss.refresh()
	if _plate:
		_plate.visible = me.fight.iron
	me.fig.mat.emission = Color(0.16, 0.03, 0.02) if me._flash > 0.0 else Color.BLACK
	var w := _work_anim()
	me.visible = not (w[0] != "" and me.state == Resident.State.HOME and me.job.staff.inside_work(me))   # 52. Chat: arbeitet drinnen
	me.fig.work(w[0], w[1])
	me.fig.carry(_sheaf != null and _sheaf.visible)
	me.fig.update(me.global_position.distance_to(_last_pos) / maxf(delta, 0.001))
	_last_pos = me.global_position
	# 20.12. (Max: Holzhacken klang nicht im Takt): Klang genau dann, wenn Axt/Hacke auftrifft
	if w[1] in TOOL_SOUND and me.fig.tool_hit():
		if w[0].begins_with("Hieb"):
			me._struck = true   # im Wald: Zittern, Späne und Klang macht der Baum (Resident.chop)
		elif w[0] == "TreeChopping" and me.visible:
			Sfx.play_at(TOOL_SOUND[w[1]], me.global_position, 0.0, 0.12)
	me._chop_was = me._chop
	me._chop = ""


## 50. Chat (Max: Arbeiter sieht man am Gebäude arbeiten): welche Arbeits-Animation gerade läuft [Animation, Werkzeug].
func _work_anim() -> Array:
	if me.on_break or me._fleeing or me.sick > 0.0:
		return ["", ""]
	if me.fight.iron:
		return ["Hieb_Seite" if me.fight.is_swinging() else "", "klinge"]
	if me._chop != "":
		return [me._chop if me._chop.begins_with("Hieb") else "", "axt"]
	match me.state:
		Resident.State.LIFE:
			if me.routine._seat_b and me._path.is_empty():
				return ["Sitting_Idle", ""]   # 52. Chat: Gäste sitzen am Tisch im Wirtshaus
			if me._act in ["forage", "duty_food"] and me._act_t > 0.0 and me._path.is_empty():
				return ["Farm_Pick", ""]
		Resident.State.HOME:
			if _at_work_place() and me.on_shift() and me.job.built and not me.job.resting:
				return me.job.staff.work_anim(me)   # 56. Chat: Helfer mit eigener Bewegung
		Resident.State.WORK:
			if me._gather_t > 0.0:
				return {"stone": ["TreeChopping", "hacke"]}.get(me.wk(), ["Farm_Pick", ""])
		Resident.State.BUILD:
			if me._gather_t > 0.0 and me._path.is_empty():
				return ["Fixing_Kneeling", "hammer"]
	return ["", ""]


## 23.12. (Max: realistische Bewegungen): Der Pilz verschwindet, wenn die Hand ihn greift – beim nächsten Griff ab einem
## halben Durchgang vor Ablauf der Sammelzeit (im Mittel dauert es so lange wie vorher).
func picked(t: float, need: float) -> bool:
	var grab := me.fig != null and me.fig.passed(PICK_AT)
	return grab and t >= need - PICK_LOOP * 0.5 or t >= need + PICK_LOOP


const PICK_LOOP := 2.0   # s, Farm_Pick (tools/figur/feld_backen.gd)
const PICK_AT := 0.9


## Steht er an seinem Arbeitsplatz am Gebäude?
func _at_work_place() -> bool:
	return me.job != null and is_instance_valid(me.job) and BuildingStaff.WORK_ANIM.has(me.job.kind) \
			and not BuildingData.is_outwork(me.job.kind) and Vector2(me._target.x - me.global_position.x, me._target.z - me.global_position.z).length() < 0.3


## Getragene Wachausrüstung zeigen (Aufsätze auf demselben Skelett).
func _show_wgear() -> void:
	if me.fig == null:
		return   # die Figur entsteht erst beim ersten Bild und ruft dann selbst
	for g in GearData.WATCH:
		if me.wgear.has(g) and not _wgear_meshes.has(g):
			_wgear_meshes[g] = me.fig.adorn("bewohner/" + g)
			_umriss.refresh()
		if _wgear_meshes.has(g):
			_wgear_meshes[g].visible = me.wgear.has(g)
