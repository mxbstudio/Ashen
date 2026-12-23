## Figur und Ausrüstung eines Bewohners (aus resident.gd ausgelagert, 20.12.): Bewegung und Arbeits-Animation
## der Figur, Karren beim Tragen, Wachausrüstung (Helm, Schild, Wams) nehmen, zeigen, zurückgeben. me = der Bewohner.
class_name ResidentBody
extends RefCounted

var _wgear_meshes := {}
var _cart: Node3D                   # Karren seines Gebäudes (nur beim Tragen sichtbar, 15.12.)
var _last_pos := Vector3.ZERO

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


## Figur beim ersten Bild bauen (erst dann steht der Name fest: Frau oder Mann), dann Tempo an die Animation geben.
func _fig_step(delta: float) -> void:
	if me.fig == null:
		me.fig = Figur.make(me, "Female_Peasant" if ResidentData.is_woman(me.res_name) else "Male_Peasant")
		for mi: MeshInstance3D in me.fig.root.find_children("*", "MeshInstance3D", true, false):
			mi.material_overlay = Lights.rim_material()   # 39. Chat: Randlicht (lesbarer)
		for g in [["wachhelm", "Head", Vector3(0, 0.12, 0)], ["schild", "lowerarm_l", Vector3(0, 0.12, 0)],
				["lederwams", "spine_02", Vector3(0, 0.05, 0)]]:
			var m: Node3D = _wgear_meshes[g[0]]
			me.remove_child(m)
			m.transform = Transform3D(Basis(), g[2])
			me.fig.attach(g[1], m)
		_last_pos = me.global_position
	me.fig.skin_mat.albedo_color = Color(1, 0.6, 0.55) if me._flash > 0.0 else Figur.SKIN
	var w := _work_anim()
	me.visible = not (w[0] != "" and me.state == Resident.State.HOME and me.job.staff.inside_work(me))   # 52. Chat: arbeitet drinnen
	me.fig.work(w[0], w[1])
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
	if me.on_break or me._fleeing:
		return ["", ""]
	if me._chop != "":
		return [me._chop if me._chop.begins_with("Hieb") else "", "axt"]
	match me.state:
		Resident.State.LIFE:
			if me.routine._seat_b and me._path.is_empty():
				return ["Sitting_Idle", ""]   # 52. Chat: Gäste sitzen am Tisch im Wirtshaus
		Resident.State.HOME:
			if _at_work_place() and me.on_shift() and me.job.built and not me.job.resting:
				return me.job.staff.work_anim(me)   # 56. Chat: Helfer mit eigener Bewegung
		Resident.State.WORK:
			if me._gather_t > 0.0:
				return {"stone": ["TreeChopping", "hacke"]}.get(me.wk(), ["Farm_Harvest", ""])
		Resident.State.BUILD:
			if me._gather_t > 0.0 and me._path.is_empty():
				return ["Fixing_Kneeling", "hammer"]
	return ["", ""]


## Steht er an seinem Arbeitsplatz am Gebäude?
func _at_work_place() -> bool:
	return me.job != null and is_instance_valid(me.job) and BuildingStaff.WORK_ANIM.has(me.job.kind) \
			and not BuildingData.is_outwork(me.job.kind) and Vector2(me._target.x - me.global_position.x, me._target.z - me.global_position.z).length() < 0.3


func _build_wgear_meshes() -> void:
	var helm := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.2
	hs.height = 0.2
	hs.is_hemisphere = true
	helm.mesh = hs
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(0.6, 0.62, 0.66)
	hm.metallic = 0.6
	helm.material_override = hm
	helm.position.y = 1.4
	me.add_child(helm)
	_wgear_meshes["wachhelm"] = helm
	var sh := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.26
	sc.bottom_radius = 0.26
	sc.height = 0.05
	sc.radial_segments = 10
	sh.mesh = sc
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.6, 0.45, 0.28)
	sh.material_override = sm
	sh.position = Vector3(-0.33, 0.85, 0.05)
	sh.rotation.z = PI / 2.0
	me.add_child(sh)
	_wgear_meshes["schild"] = sh
	var vest := MeshInstance3D.new()
	var vc := CylinderMesh.new()
	vc.top_radius = 0.3
	vc.bottom_radius = 0.31
	vc.height = 0.45
	vc.radial_segments = 8
	vest.mesh = vc
	var vm := StandardMaterial3D.new()
	vm.albedo_color = Color(0.45, 0.3, 0.2)
	vest.material_override = vm
	vest.position.y = 0.85
	me.add_child(vest)
	_wgear_meshes["lederwams"] = vest
	_show_wgear()


func _show_wgear() -> void:
	for g in _wgear_meshes:
		_wgear_meshes[g].visible = me.wgear.has(g)
