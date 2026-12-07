## Der Lagerplatz (Etappe 3 der Mauer): hier liegt das Lager (fortress.stock) – als Kistenstapel zu sehen.
## Je Gut ein Stapel in der Farbe des Guts, eine Kiste je 5 Einheiten (höchstens 8 pro Stapel).
## Träger bringen Waren hierher und holen sie hier ab. Alles wird in einem Rutsch gezeichnet (MultiMesh).
extends Node3D

const COLS := 4                    # Stapel nebeneinander …
const ROWS := 3                    # … und hintereinander (höchstens 12 Güter zu sehen)
const PER_BOX := 5.0
const MAX_BOXES := 8               # 2 × 2 × 2 Kisten
const GAP := 0.85

var _mm: MultiMesh
var _t := 0.0
var _label: Label3D
# 27. Chat: Blender-Kiste „verkohlt“ statt Würfel (umschaltbar, Config.blender_models)
var _old_box: Mesh
var _bm_on := false


func _ready() -> void:
	add_to_group("stockpile")
	# Bretterboden
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.3, 0.22, 0.15)
	var fl := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(COLS * GAP + 0.6, 0.08, ROWS * GAP + 0.6)
	fl.mesh = bm
	fl.material_override = floor_mat
	fl.position.y = 0.04
	add_child(fl)
	# Kisten
	var box := BoxMesh.new()
	box.size = Vector3(0.34, 0.3, 0.34)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	box.material = mat
	_old_box = box
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = box
	_mm.instance_count = COLS * ROWS * MAX_BOXES
	_mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _mm
	add_child(mmi)
	_label = Label3D.new()
	_label.text = "Lagerplatz"
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.fixed_size = true
	_label.pixel_size = 0.0008
	_label.font_size = 24
	_label.outline_size = 8
	_label.modulate = Color(1, 0.85, 0.55, 0.85)
	_label.position.y = 1.6
	add_child(_label)


## Hier stellen Träger ab bzw. holen ab (etwas versetzt, damit nicht alle auf einem Punkt stehen).
func drop_spot(rng: RandomNumberGenerator = null) -> Vector3:
	var off := Vector3(0, 0, ROWS * GAP / 2.0 + 0.7)
	if rng:
		off.x = rng.randf_range(-1.2, 1.2)
	return global_position + off


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	if Config.blender_models != _bm_on:
		_bm_on = Config.blender_models
		_mm.mesh = BlenderModel.crate_mesh() if _bm_on else _old_box
	var fort := get_parent()
	if fort == null or not "stock" in fort:
		return
	var goods := []
	for id in fort.stock:
		if fort.stock[id] >= 1.0:
			goods.append([id, fort.stock[id]])
	goods.sort_custom(func(a, b): return a[1] > b[1])
	var n := 0
	for gi in mini(goods.size(), COLS * ROWS):
		var col := Goods.color_of(goods[gi][0])
		var boxes := mini(ceili(goods[gi][1] / PER_BOX), MAX_BOXES)
		var base := Vector3((gi % COLS - (COLS - 1) / 2.0) * GAP, 0.08, (gi / COLS - (ROWS - 1) / 2.0) * GAP)
		for k in boxes:
			var p := base + Vector3((k % 2 - 0.5) * 0.36, 0.15 + (k / 4) * 0.3, ((k / 2) % 2 - 0.5) * 0.36)
			var b := Basis()
			if _bm_on:   # Blender-Kiste: 0,74 × 0,55 × 0,52 m, steht auf dem Boden
				b = Basis().scaled(Vector3(0.34 / 0.74, 0.3 / 0.55, 0.34 / 0.52))
				p.y -= 0.15
			_mm.set_instance_transform(n, Transform3D(b, p))
			_mm.set_instance_color(n, col)
			n += 1
	_mm.visible_instance_count = n
