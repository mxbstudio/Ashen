## Ein Haus der Wohnwabe (34. Chat, Max): steht im Kreis um den Brunnen, Tür und Fenster zum Platz, der Garten
## liegt dahinter zum Weg hin. Bis zu Config.hut_places Erwachsene wohnen hier (Kinder dazu): sie schlafen besser,
## haben einen eigenen Nahrungsvorrat, und Paare bekommen hier Kinder. Ab Stufe Config.house_fine_level der Wabe
## ist es ein Fachwerkhaus (Stimmung +). Angelegt von fortress.add_homes().
extends Node3D

var built := true
var residents: Array = []          # wer hier wohnt (Erwachsene, Kinder)
var face := Vector3.FORWARD        # Blick zum Platz (Weltrichtung)
var fine := false                  # Fachwerkhaus
# --- eigener Garten (Wunsch Max): Wer hier wohnt, legt irgendwann hinter dem Haus einen Garten an.
# Darin wächst langsam Gemüse, das die Bewohner in ihrer Freizeit für den eigenen Vorrat ernten.
var garden := false
var veg := 0.0                     # reifes Gemüse im Garten
var _garden_node: Node3D
var _veg_meshes: Array[MeshInstance3D] = []
var _label: Label3D
var _house: Node3D


func _ready() -> void:
	add_to_group("huts")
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
	_build_visual()
	update_label()


## Hier schläft man (vor der Tür, am Platz).
func bed_pos() -> Vector3:
	return global_position + face * 1.1


## Mitte des Gartens: hinter dem Haus.
func garden_pos() -> Vector3:
	return global_position - face * 1.55


## Fachwerk an/aus (Ausbau der Wabe).
func set_fine(on: bool) -> void:
	if on == fine:
		return
	fine = on
	_build_visual()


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
	_garden_node.position = -face * 1.55
	_garden_node.rotation.y = atan2(face.x, face.z)
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.32, 0.24, 0.15)
	var fence := StandardMaterial3D.new()
	fence.albedo_color = Color(0.45, 0.33, 0.2)
	_garden_box(Vector3(1.4, 0.06, 0.9), Vector3(0, 0.03, 0), soil)
	for k in [-1, 1]:
		_garden_box(Vector3(0.05, 0.3, 0.95), Vector3(k * 0.72, 0.15, 0), fence)
	_garden_box(Vector3(1.5, 0.3, 0.05), Vector3(0, 0.15, -0.47), fence)
	var leaf := StandardMaterial3D.new()
	leaf.albedo_color = Color(0.4, 0.7, 0.3)
	for i in 4:
		var m := _garden_box(Vector3(0.3, 0.28, 0.3), Vector3(-0.48 + i * 0.32, 0.14, 0.0), leaf)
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
	var names := []
	for r in residents:
		if is_instance_valid(r) and not r.is_child():
			names.append(r.res_name)
	_label.text = ("Haus von " + ", ".join(names) if not names.is_empty() else "leeres Haus") \
			+ " (%d/%d)" % [names.size(), Config.hut_places]
	if garden:
		_label.text += " · Garten"


## Kleines Haus mit Satteldach (First quer zum Platz), Tür und warmem Fenster zum Platz.
## Fachwerk: höher, helle Wände mit dunklen Balken.
func _build_visual() -> void:
	if _house:
		_house.queue_free()
	_house = Node3D.new()
	add_child(_house)
	_house.rotation.y = atan2(face.x, face.z)   # lokal +z = zum Platz
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color(0.82, 0.77, 0.66) if fine else Color(0.36, 0.29, 0.22)
	var roof := StandardMaterial3D.new()
	roof.albedo_color = Color(0.3, 0.14, 0.1) if fine else Color(0.22, 0.16, 0.12)
	var beam := StandardMaterial3D.new()
	beam.albedo_color = Color(0.25, 0.17, 0.1)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1, 0.7, 0.35)
	var h := 1.9 if fine else 1.2
	_box(Vector3(1.6, h, 1.5), Vector3(0, h / 2.0, 0), wall)
	var top := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(1.9, 0.8, 1.8)
	top.mesh = pm
	top.material_override = roof
	top.position.y = h + 0.4
	_house.add_child(top)
	_box(Vector3(0.45, 0.85, 0.05), Vector3(-0.35, 0.43, 0.76), beam)   # Tür
	_box(Vector3(0.3, 0.3, 0.05), Vector3(0.38, 0.75, 0.76), glow)      # Fenster
	if fine:
		for y in [0.05, h / 2.0, h - 0.05]:
			_box(Vector3(1.64, 0.1, 1.54), Vector3(0, y, 0), beam)
		for x in [-0.8, 0.8]:
			for z in [-0.76, 0.76]:
				_box(Vector3(0.1, h, 0.06), Vector3(x, h / 2.0, z), beam)
		_box(Vector3(0.3, 0.3, 0.05), Vector3(0.38, h - 0.45, 0.76), glow)   # Fenster oben
	MeshMerge.merge(_house)


func _box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	_house.add_child(m)
