## Haus eines Bewohners (v0.4): kleiner Bauplatz an der Mauer. Bewohner hacken in ihrer Freizeit selbst Holz
## und bauen es. Darin schlafen sie besser, haben einen eigenen Nahrungsvorrat, und Paare bekommen hier Kinder.
extends Node3D

var built := false
var claimed_by: Node3D = null      # wer gerade dafür Holz sammelt
var residents: Array = []          # wer hier wohnt (Paar, Kinder)
# --- eigener Garten (Wunsch Max): Wer ein Haus hat, legt sich irgendwann selbst einen Garten daneben an.
# Darin wächst langsam Gemüse, das die Bewohner in ihrer Freizeit für den eigenen Vorrat ernten.
var garden := false
var veg := 0.0                     # reifes Gemüse im Garten
var _garden_node: Node3D
var _veg_meshes: Array[MeshInstance3D] = []
var _label: Label3D
var _house: Node3D
var _plot: MeshInstance3D


func _ready() -> void:
	add_to_group("huts")
	_plot = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.7, 1.7)
	_plot.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 0.85, 0.6, 0.07)
	mat.render_priority = Material.RENDER_PRIORITY_MIN   # 20. Chat: unter der Dunkelheit (leuchtete sonst durch)
	_plot.material_override = mat
	_plot.position.y = 0.02
	add_child(_plot)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.fixed_size = true
	_label.pixel_size = 0.0007
	_label.font_size = 24
	_label.outline_size = 6
	_label.modulate = Color(1, 0.85, 0.65, 0.8)
	_label.position.y = 2.2
	add_child(_label)
	_label.visible = UiStyle.is_phone()   # 30. Chat (Max): am PC erst beim Drüberfahren mit der Maus
	update_label()


func is_free() -> bool:
	return not built and (claimed_by == null or not is_instance_valid(claimed_by))


## Hier schläft man (vor dem Haus, Richtung Festungsmitte).
func bed_pos() -> Vector3:
	var to_center := -global_position
	to_center.y = 0
	return global_position + to_center.normalized() * 1.1


## Mitte des Gartens: neben dem Haus, von der Lagermitte weg.
func garden_pos() -> Vector3:
	return global_position + _out_dir() * 1.8


## Richtung vom Lager weg, gerade (nach außen zur Mauer bzw. zum Hain), damit der Garten neben dem Haus liegt.
func _out_dir() -> Vector3:
	var p := position
	if absf(p.x) > absf(p.z):
		return Vector3(signf(p.x), 0, 0)
	return Vector3(0, 0, signf(p.z) if p.z != 0.0 else 1.0)


## Fläche des Gartens (x0, z0, x1, z1) – Lage relativ zur Festung (wie die Hütte selbst).
func garden_rect() -> Array:
	var c := position + _out_dir() * 1.8
	return [c.x - 0.75, c.z - 0.75, c.x + 0.75, c.z + 0.75]


## Garten anlegen (ein Bewohner hat ihn in seiner Freizeit gebaut).
func make_garden() -> void:
	if garden:
		return
	garden = true
	_build_garden_visual()
	update_label()


## Gemüse wächst (jede Sekunde von der Festung aufgerufen).
func grow_garden(dt: float) -> void:
	if not garden:
		return
	var before := int(veg)
	veg = minf(veg + dt / maxf(Config.home_garden_seconds, 1.0), Config.home_garden_max)
	if int(veg) != before:
		_update_veg()


## Ernten: bis zu n Gemüse herausnehmen. Gibt zurück, wie viel es war.
func harvest(n: float) -> float:
	var got := minf(floorf(veg), n)
	veg -= got
	_update_veg()
	return got


func _build_garden_visual() -> void:
	if _garden_node:
		return
	_garden_node = Node3D.new()
	add_child(_garden_node)
	_garden_node.position = _out_dir() * 1.8
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.32, 0.24, 0.15)
	var fence := StandardMaterial3D.new()
	fence.albedo_color = Color(0.45, 0.33, 0.2)
	_garden_box(Vector3(1.3, 0.06, 1.3), Vector3(0, 0.03, 0), soil)
	for k in [-1, 1]:
		_garden_box(Vector3(0.05, 0.35, 1.4), Vector3(k * 0.7, 0.17, 0), fence)
		_garden_box(Vector3(1.4, 0.35, 0.05), Vector3(0, 0.17, k * 0.7), fence)
	var leaf := StandardMaterial3D.new()
	leaf.albedo_color = Color(0.4, 0.7, 0.3)
	for i in 4:
		var m := _garden_box(Vector3(0.38, 0.3, 0.38), Vector3(-0.3 + (i % 2) * 0.6, 0.15, -0.3 + (i / 2) * 0.6), leaf)
		_veg_meshes.append(m)
	_update_veg()


func _garden_box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_garden_node.add_child(m)
	return m


## Je reifem Gemüse ein volles Büschel, sonst kleine Pflänzchen.
func _update_veg() -> void:
	for i in _veg_meshes.size():
		var full := i < int(veg)
		_veg_meshes[i].scale = Vector3.ONE * (1.0 if full else 0.4)


func build_for(r: Node3D) -> void:
	built = true
	claimed_by = null
	if not residents.has(r):
		residents.append(r)
	_build_visual()
	update_label()


func move_in(r: Node3D) -> void:
	if not residents.has(r):
		residents.append(r)
	update_label()


## Erwachsene, die hier wohnen (0 = leeres Haus, auch wenn noch Kinder darin leben).
func adults() -> int:
	var n := 0
	for r in residents:
		if is_instance_valid(r) and not r.is_queued_for_deletion() and not r.is_child():
			n += 1
	return n


func move_out(r: Node3D) -> void:
	residents.erase(r)
	update_label()


## 30. Chat (Max): Maus über dem Haus (nur PC, fortress._hover_step).
func set_hover(on: bool) -> void:
	if _label:
		_label.visible = on


func update_label() -> void:
	if _label == null:
		return
	if not built:
		_label.text = ""
		return
	var names := []
	for r in residents:
		if is_instance_valid(r) and not r.is_child():
			names.append(r.res_name)
	_label.text = "Haus von " + " & ".join(names) if not names.is_empty() else "leeres Haus"
	if garden:
		_label.text += " · Garten"


func _build_visual() -> void:
	if _house:
		return
	_plot.visible = false
	_house = Node3D.new()
	add_child(_house)
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color(0.36, 0.29, 0.22)
	var roof := StandardMaterial3D.new()
	roof.albedo_color = Color(0.22, 0.16, 0.12)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.5, 1.2, 1.5)
	body.mesh = bm
	body.material_override = wall
	body.position.y = 0.6
	_house.add_child(body)
	var top := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(1.8, 0.7, 1.8)
	top.mesh = pm
	top.material_override = roof
	top.position.y = 1.55
	_house.add_child(top)
	# kleines warmes Fenster
	var win := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(0.3, 0.3, 0.05)
	win.mesh = wm
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1, 0.7, 0.35)
	win.material_override = glow
	var to_center := -global_position
	to_center.y = 0
	var d := to_center.normalized()
	win.position = Vector3(d.x * 0.77, 0.7, d.z * 0.77)
	win.rotation.y = atan2(d.x, d.z)
	_house.add_child(win)
