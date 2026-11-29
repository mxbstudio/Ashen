## Leistungstest (Etappe 1 der Mauer): N Träger laufen im Lager hin und her und tragen Kisten.
## Sie sehen aus wie Bewohner (Körper, Kopf, Ladung, Hungerleiste, Namensschild) und denken alle 0,5 s nach
## (suchen unter 45 Plätzen den nächsten) – so viel werden die echten Träger später ungefähr kosten.
## Nach 3 s Anlauf werden 10 s lang die Bilder pro Sekunde gemessen; das Ergebnis steht oben links.
extends Node3D

const HpBar := preload("res://scripts/hp_bar.gd")
const WARMUP := 3.0
const MEASURE := 10.0

var count := 80
var _carriers: Array = []          # [Node3D, Ziel, Ladung-Mesh, Material, Hungerleiste, Denk-Timer, trägt?]
var _spots: Array[Vector3] = []    # 45 „Gebäude“-Plätze im Lager und ein paar draußen
var _t := 0.0
var _frames := 0
var _min_fps := 1000.0
var _done := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("perf_test")
	_rng.seed = 7
	for i in 45:
		_spots.append(Vector3(_rng.randf_range(-27, 27), 0, _rng.randf_range(-9, 24)))
	for i in 6:
		_spots.append(Vector3(_rng.randf_range(-20, 20), 0, _rng.randf_range(-30, -17)))   # draußen vor der Mauer
	for i in count:
		_spawn(i)
	DebugOverlay.watch("Leistungstest", "%d: Anlauf …" % count)


func _spawn(i: int) -> void:
	var n := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.45, 0.38).lerp(Color(0.6, 0.5, 0.35), _rng.randf())
	var body := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.28
	cm.height = 1.2
	cm.radial_segments = 8
	cm.rings = 2
	body.mesh = cm
	body.material_override = mat
	body.position.y = 0.6
	n.add_child(body)
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	sm.radial_segments = 8
	sm.rings = 4
	head.mesh = sm
	head.material_override = mat
	head.position.y = 1.35
	n.add_child(head)
	var load_mat := StandardMaterial3D.new()
	load_mat.albedo_color = Color(0.5, 0.32, 0.18)
	var load := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.45, 0.3, 0.3)
	load.mesh = bm
	load.material_override = load_mat
	load.position = Vector3(0, 1.0, -0.3)
	n.add_child(load)
	var bar := Node3D.new()
	bar.set_script(HpBar)
	n.add_child(bar)
	bar.setup(0.8)
	bar.scale = Vector3(0.8, 0.45, 0.8)
	bar.position.y = 1.8
	bar._fill.material_override.albedo_color = Color(0.95, 0.95, 0.95)
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.fixed_size = true
	label.pixel_size = 0.0008
	label.font_size = 26
	label.outline_size = 8
	label.position.y = 2.2
	label.text = "Träger %d" % (i + 1)
	label.visible = i % 4 == 0      # wie im Spiel: nur manche Namen sind zu sehen
	n.add_child(label)
	add_child(n)
	n.position = _spots[_rng.randi() % _spots.size()] + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
	_carriers.append([n, _pick(n.position), load, mat, bar, _rng.randf() * 0.5, _rng.randf() < 0.5])


## Nächsten Platz suchen, der nicht der aktuelle ist (absichtlich über alle Plätze – kostet wie echte Suche).
func _pick(from: Vector3) -> Vector3:
	var best := from
	var best_d := INF
	var skip := _rng.randi() % _spots.size()
	for k in _spots.size():
		if k == skip:
			continue
		var d := from.distance_squared_to(_spots[k]) * _rng.randf_range(0.5, 4.0)
		if d > 4.0 and d < best_d:
			best_d = d
			best = _spots[k]
	return best


func _process(delta: float) -> void:
	for c in _carriers:
		var n: Node3D = c[0]
		var to: Vector3 = c[1] - n.position
		to.y = 0
		var len := to.length()
		if len < 0.3:
			c[6] = not c[6]
			c[1] = _pick(n.position)
		else:
			n.position += to / len * minf(2.6 * delta, len)
			n.rotation.y = atan2(to.x, to.z)
		c[2].visible = c[6]
		c[4].set_fraction(0.3 + 0.6 * absf(sin(_t * 0.1 + n.position.x)))
		c[5] -= delta
		if c[5] <= 0.0:
			c[5] = 0.5
			_pick(n.position)      # „Nachdenken“: Kosten einer Suche
	_t += delta
	if _done or _t < WARMUP:
		return
	_frames += 1
	if delta > 0.0:
		_min_fps = minf(_min_fps, 1.0 / delta)
	var m := _t - WARMUP
	if m >= MEASURE:
		_done = true
		var avg := _frames / m
		DebugOverlay.watch("Leistungstest", "%d: Ø %d, min %d" % [count, roundi(avg), roundi(_min_fps)])
		DebugOverlay.note("Leistungstest %d Träger: Ø %d FPS, schlechtestes Bild %d FPS" % [count, roundi(avg), roundi(_min_fps)])
		get_tree().call_group("hud", "toast", "Leistungstest fertig: Ø %d FPS (oben links)" % roundi(avg), 8.0)
	else:
		DebugOverlay.watch("Leistungstest", "%d: messe %d s" % [count, ceili(MEASURE - m)])


## Alle Leistungstests beenden.
static func stop_all(tree: SceneTree) -> void:
	for n in tree.get_nodes_in_group("perf_test"):
		n.queue_free()
