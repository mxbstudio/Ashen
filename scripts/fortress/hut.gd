## Das Zuhause in einem Wohnhaus (Kind des Gebäudes, angelegt von fortress.life.open_home): je Geschoss wohnen bis zu
## Config.hut_places Erwachsene hier (Kinder dazu): sie schlafen besser, haben einen eigenen Nahrungsvorrat, und Paare
## bekommen hier Kinder. Auf der höchsten Stufe ist es ein Fachwerkhaus (Stimmung +).
class_name Hut
extends Node3D

var residents: Array = []          # wer hier wohnt (Erwachsene, Kinder)
var fine: bool:                    # Fachwerkhaus
	get: return get_parent().level >= Building.MAX_LEVEL
# --- eigener Garten (Wunsch Max): Wer hier wohnt, legt irgendwann neben der Tür einen Garten an.
# Darin wächst langsam Gemüse, das die Bewohner in ihrer Freizeit für den eigenen Vorrat ernten.
var garden := false
var veg := 0.0                     # reifes Gemüse im Garten
var _garden_node: Node3D
var _veg_meshes: Array[MeshInstance3D] = []


func _ready() -> void:
	add_to_group("huts")


## Hier schläft man (vor der Tür); dort liegt auch der Garten.
func bed_pos() -> Vector3:
	return get_parent().work_spot()


## Wohnplätze für Erwachsene.
func places() -> int:
	return mini(get_parent().level, 2) * Config.hut_places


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
	_garden_node.visible = get_parent().tower == Vector2.INF   # vor der Tür ist gebaut worden: kein Beet mehr zu sehen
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


## Der Garten liegt neben der Tür (auch nach dem Versetzen).
func place_garden() -> void:
	if _garden_node:
		_garden_node.position = Vector3(1.95, 0, 1.2) if get_parent().faces else Vector3(1.2, 0, 1.95)
		_garden_node.rotation.y = PI / 2.0 if get_parent().faces else 0.0


func _build_garden_visual() -> void:
	_garden_node = Node3D.new()
	add_child(_garden_node)
	place_garden()
	_garden_node.scale = Vector3.ONE * 0.75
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


func update_label() -> void:
	get_parent().update_label()


## Zeile im Schild des Hauses: wer hier wohnt.
func text() -> String:
	var names := []
	for r in residents:
		if is_instance_valid(r) and not r.is_child():
			names.append(r.res_name)
	return "%s (%d/%d)%s" % [", ".join(names) if not names.is_empty() else "empty", names.size(), places(), " · garden" if garden else ""]
