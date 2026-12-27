## Ein Haus der Wohnwabe (34. Chat, 27.12. enger): drei stehen im Winkel um den Brunnen (BuildingData.HOMES), später wächst
## eins nach dem anderen um ein Geschoss (floors). Je Geschoss wohnen bis zu Config.hut_places Erwachsene hier (Kinder dazu):
## sie schlafen besser, haben einen eigenen Nahrungsvorrat, und Paare bekommen hier Kinder. Ab Stufe Config.house_fine_level
## der Wabe ist es ein Fachwerkhaus (Stimmung +). Angelegt von fortress.life.add_homes().
extends Node3D

var built := true
var residents: Array = []          # wer hier wohnt (Erwachsene, Kinder)
var face := Vector3.FORWARD        # Blick zum Platz (Weltrichtung)
var fine := false                  # Fachwerkhaus
var floors := 1                    # Geschosse
var garden_at := Vector3.ZERO      # Platz des Gartens, vom Haus aus
# --- eigener Garten (Wunsch Max): Wer hier wohnt, legt irgendwann im Hof einen Garten an.
# Darin wächst langsam Gemüse, das die Bewohner in ihrer Freizeit für den eigenen Vorrat ernten.
var garden := false
var veg := 0.0                     # reifes Gemüse im Garten
var _garden_node: Node3D
var _veg_meshes: Array[MeshInstance3D] = []
var _label: Label3D
var _house: Node3D
var look: Node3D                   # das Modell (Leuchtstellen an/aus: day_night.gd)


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
	return global_position + face * 2.0


## Halbe Grundfläche (x, z) in Weltrichtung.
func half_size() -> Vector2:
	return Vector2(1.5, 1.7) if face.x > face.z else Vector2(1.7, 1.5)


func garden_pos() -> Vector3:
	return global_position + garden_at


## Wohnplätze für Erwachsene.
func places() -> int:
	return floors * Config.hut_places


## Ausbau der Wabe: ein Geschoss mehr.
func raise(n: int) -> void:
	if n != floors:
		floors = n
		_build_visual()
		update_label()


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
	_garden_node.position = garden_at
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
	_label.text = ("House of " + ", ".join(names) if not names.is_empty() else "empty house") \
			+ " (%d/%d)" % [names.size(), places()]
	if garden:
		_label.text += " · garden"


## Modell (tools/look/aschenbau.gd): drei niedrige Häuser, mit zweitem Geschoss vier hohe – das breite steht zur Kamera hin
## (BuildingData.tall). Die Tür zeigt nach links vorn (+z) oder gespiegelt nach rechts vorn (+x).
func _build_visual() -> void:
	if _house:
		_house.queue_free()
	_house = Node3D.new()
	add_child(_house)
	var n := posmod(int(floorf(position.x * 7.0 + position.z * 13.0)), 3)   # fest je Platz
	var file := 1 + n
	if floors > 1:
		file = 5 + n if BuildingData.tall(position) else 4
	look = LookProp.building("wohnhaus_%d" % file if file > 1 else "wohnhaus", face.x > face.z)
	_house.add_child(look)
	# Max: „man kann durchlaufen“ – fester Körper für den Helden, so groß wie der Sockel
	var box := BoxShape3D.new()
	box.size = Vector3(half_size().x * 2.0, 3.0, half_size().y * 2.0)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = box.size.y / 2.0
	var body := StaticBody3D.new()
	body.add_child(shape)
	_house.add_child(body)
