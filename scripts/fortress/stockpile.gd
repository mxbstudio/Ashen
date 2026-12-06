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
# 26. Chat: Stilprobe Grafik – KayKit-Boden, -Kisten und ein paar Fässer (umschaltbar, Config.kaykit)
var _old_floor: MeshInstance3D
var _old_box: Mesh
var _kk_box: Mesh
var _kk_deco: Node3D
var _kk_on := false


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
	_old_floor = fl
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
	_kk_apply()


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
	if Config.kaykit != _kk_on:
		_kk_apply()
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
			if _kk_on:   # KayKit-Kiste ist 1 m groß und steht auf dem Boden
				b = Basis().scaled(Vector3(0.34, 0.3, 0.34))
				p.y -= 0.15
			_mm.set_instance_transform(n, Transform3D(b, p))
			_mm.set_instance_color(n, col)
			n += 1
	_mm.visible_instance_count = n


## 26. Chat: zwischen alten Formen und KayKit-Teilen umschalten.
func _kk_apply() -> void:
	_kk_on = Config.kaykit
	if _kk_on and _kk_deco == null:
		_kk_deco = Node3D.new()
		add_child(_kk_deco)
		var w := COLS * GAP + 0.6
		var d := ROWS * GAP + 0.6
		var fl := KayKit.make(_kk_deco, "floor_wood_large", 1.0)
		fl.root.scale = Vector3(w / 4.0, 1.0, d / 4.0)
		fl.root.position.y = 0.05
		# ein paar Fässer und Kisten am Rand (nur Schmuck)
		for it in [["barrel_large", Vector3(-w / 2 - 0.45, 0, -0.6), 0.4, 0.0], ["barrel_small", Vector3(-w / 2 - 0.4, 0, 0.35), 0.5, 0.6],
				["keg", Vector3(w / 2 + 0.5, 0, -0.5), 0.4, 1.57], ["crates_stacked", Vector3(w / 2 + 0.6, 0, 0.7), 0.45, 0.3]]:
			var k := KayKit.make(_kk_deco, it[0], it[2])
			k.root.position = it[1]
			k.root.rotation.y = it[3]
		# Kistenform aus dem Paket (Farbe je Gut kommt weiter von der Mehrfach-Zeichnung)
		var inst: Node = KayKit.scene("box_small").instantiate()
		var src: MeshInstance3D = inst.find_children("*", "MeshInstance3D", true, false)[0]
		_kk_box = src.mesh.duplicate()
		for i in _kk_box.get_surface_count():
			var m := (_kk_box.surface_get_material(i) as StandardMaterial3D).duplicate() as StandardMaterial3D
			m.vertex_color_use_as_albedo = true
			m.roughness = 1.0
			_kk_box.surface_set_material(i, m)
		inst.free()
	if _kk_deco:
		_kk_deco.visible = _kk_on
	_old_floor.visible = not _kk_on
	_mm.mesh = _kk_box if _kk_on else _old_box
	_t = 0.0
