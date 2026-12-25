## Heimweg-Schrein an jeder Wegmarke (22.12., Max): einmal am Tag kniet der Held hier nieder und steht am Lagerfeuer
## (player.pray, Knopf „Kneel“ in ui/gather_button.gd). Weggehen oder ein Treffer bricht ab und verbraucht nichts.
class_name HomeShrine
extends Ort

var prayed_day := -1
var _ember: Node3D
var _fort: Node


func _ready() -> void:
	super._ready()
	label = "Kneel – return to the fire"
	seconds = Config.pray_seconds
	usable = func() -> bool: return _today() != prayed_day
	begun = func() -> void: prayed_day = _today()
	stopped = func() -> void: prayed_day = -1
	done = func(hero: Node3D) -> void: hero.go_home()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(position.x * 7.0 + position.z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in [[Vector2(0, 0), 0.42, 0.75], [Vector2(-0.7, -0.35), 0.34, 1.7], [Vector2(0.0, -0.85), 0.36, 2.2],
			[Vector2(0.75, -0.4), 0.3, 1.35]]:
		var rim := PackedVector2Array()
		var off := rng.randf() * TAU
		for e in 6:
			rim.append(c[0] + Vector2.from_angle(off + TAU * e / 6.0) * c[1] * rng.randf_range(0.88, 1.1))
		Basalt.column(st, rim, c[2], rng)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Basalt.material()
	mi.rotation.y = deg_to_rad(Tusche.yaw)   # Schale zur Kamera
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.9
	cyl.height = 2.0
	cs.shape = cyl
	cs.position.y = 1.0
	body.add_child(cs)
	add_child(body)
	_ember = Wegmarken.glow(Vector3(0, 0.95, 0), Color(1.0, 0.5, 0.18), 1.7, 0.8)
	add_child(_ember)


func _process(_delta: float) -> void:
	_ember.visible = ready_now()   # heute schon benutzt: die Glut ist erloschen


func _today() -> int:
	if _fort == null:
		_fort = get_tree().get_first_node_in_group("fortress")
	return _fort.day if _fort else prayed_day
