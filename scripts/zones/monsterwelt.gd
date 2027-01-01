## Hinter dem Portal (1.1., Max: „Portal in die Monsterwelt und Endboss“): eine Lichtung im kalten Dunst. Ringsum steht die Welle, die sonst
## ans Tor käme, erstarrt und Auge an Auge, und sieht dem Kampf zu. Das große Portal hinten führt zum Dorffeuer: Dorthin wollen sie.
## Fällt der Endboss, reißt das Portal zu, und die Armee zerfällt von innen nach außen. Aufgerufen von zones/gruft.gd.
class_name Monsterwelt
extends Node3D

signal fallen(where: Vector3)

const RADIUS := 10.5
const START := Vector3(4.6, 0, 4.6)
const GATE := Vector3(-6.1, 0, -6.1)

var id := ""
var hero: Node3D
var boss: EnemyBase
var flood: Flut
var host: Host
var _gate := Glutportal.new()
var _chosen: Array[Node3D] = []
var _sky: Flock


func _ready() -> void:
	var d: Dictionary = Dungeons.DEFS[id]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	st.set_tangent(Plane(1, 0, 0, 1))
	for c in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]:
		st.add_vertex(Vector3(c[0], 0, c[1]) * 45.0)
	var plane := st.commit()
	if d.get("flood", false):
		flood = Flut.new(null, hero)
		add_child(flood)
		flood.surface(plane)
	else:
		var ground := MeshInstance3D.new()
		ground.mesh = plane
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.1, 0.1, 0.1)
		m.roughness = 1.0
		ground.material_override = m
		add_child(ground)
	var wall := StaticBody3D.new()
	add_child(wall)
	for i in 28:
		var a := TAU * i / 28.0
		var c := CollisionShape3D.new()
		c.shape = BoxShape3D.new()
		c.shape.size = Vector3(1.0, 5.0, 2.8)
		c.position = Vector3(cos(a), 0, sin(a)) * (RADIUS + 0.5) + Vector3(0, 2.5, 0)
		c.rotation.y = -a
		wall.add_child(c)
	_gate.position = GATE
	_gate.scale = Vector3.ONE * 1.7
	add_child(_gate)
	_gate.set_open(1.0, 1.0)
	host = Host.new()
	add_child(host)
	if d["chosen"] != "":
		for a in [-2.0, -1.15, -0.45, 0.35, 1.1, 2.75, 3.6]:   # sie überragen die Menge; 0 = zur Kamera
			var n := Node3D.new()
			n.position = Vector3.RIGHT.rotated(Vector3.UP, -a - PI / 4.0) * (RADIUS + 2.1)
			n.rotation.y = atan2(-n.position.x, -n.position.z)
			add_child(n)
			Figur.enemy(n, d["chosen"], 1.6, 1.75, {"idle": "Idle_Shield"} if d["chosen"] == "schild" else {})
			n.set_meta("tall", 4.6)
			n.add_to_group("thief")        # für den Dunst eine Figur (ash_map.gd)
			_chosen.append(n)
	else:
		_sky = Flock.new(150)
		_sky.wheel(Vector3(0, 7.0, 0), 13.0)
		add_child(_sky)
	boss = d["boss"].new()
	boss.player = hero
	boss.set_meta("gruft", true)
	boss.set_meta("tall", 4.0)
	boss.again = true
	boss.world = self
	boss.siege_marked = true       # im Dunst immer zu sehen
	get_tree().current_scene.get_node("Enemies").add_child(boss)
	boss.add_to_group("boss")
	boss.global_position = global_position + Vector3(-2.2, 0, -2.2)
	boss.model.rotation.y = PI * 0.25
	boss.set_physics_process(false)
	boss.died.connect(_on_fallen)
	get_tree().create_timer(1.1).timeout.connect(func() -> void:
		if is_instance_valid(boss):
			boss.set_physics_process(true)
			get_tree().call_group("moments", "boss", boss, d["rank"]))


## Aus der vordersten Reihe lösen sich n und greifen an.
func step_out(n: int, script: Script) -> void:
	for p in host.take(n, to_local(hero.global_position)):
		var e: EnemyBase = script.new()
		e.player = hero
		e.set_meta("gruft", true)
		get_tree().current_scene.get_node("Enemies").add_child(e)
		e.xp = 0
		e.global_position = to_global(p.limit_length(RADIUS - 1.0))
		e.rise()


## Ein Schlag des Endbosses auf den Boden: roter Kreis, nach secs trifft es dort jeden.
func strike(by: EnemyBase, at: Vector3, r: float, secs: float, damage: float, then := Callable()) -> void:
	var w := by.make_warning()
	w.global_position = inside(at, 0.5) * Vector3(1, 0, 1) + Vector3(0, 0.05, 0)
	w.visible = true
	var tw := w.create_tween()
	tw.tween_method(func(k: float) -> void: by.show_warning(w, r, k), 0.0, 1.0, secs)
	tw.tween_callback(func() -> void:
		if by.is_alive():
			var d := hero.global_position - w.global_position
			if damage > 0.0 and Vector2(d.x, d.z).length() < r:
				by.hurt_player(damage)
			if then.is_valid():
				then.call(w.global_position)
		w.queue_free())


func inside(p: Vector3, margin := 1.0) -> Vector3:
	var q := to_local(p) * Vector3(1, 0, 1)
	return to_global(q.limit_length(RADIUS - margin))


func _on_fallen(e: EnemyBase) -> void:
	for o in get_tree().get_nodes_in_group("enemies"):   # was noch kämpft, zerfällt mit
		if o.has_meta("gruft") and o != e:
			o.player = null
			o.hp = 0.0
			o._die()
	Sfx.play("stingdawn", -4.0, 0.0)
	get_tree().call_group("camera", "look", to_global(GATE), 2.6, 0.55, 0.0)
	var tw := create_tween()
	tw.tween_interval(0.5)
	tw.tween_callback(func() -> void: Sfx.play("blast", 0.0))
	tw.tween_method(func(k: float) -> void: _gate.set_open(1.0, k), 1.0, 0.0, 0.9).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		get_tree().call_group("camera", "impact", 0.7)
		ImpactFx.shockwave(self, to_global(GATE), 4.0)
		_gate.collapse()
		host.crumble(GATE)
		if _sky:
			_sky.scatter())
	for n in _chosen:
		tw.parallel().tween_callback(_topple.bind(n)).set_delay(1.0 + n.position.distance_to(GATE) / Host.FRONT)
	fallen.emit(inside(e.global_position, 2.5))


func _topple(n: Node3D) -> void:
	ImpactFx.ash(self, n.global_position + Vector3(0, 1.6, 0), 2.6)
	Sfx.play_at("dust", n.global_position, 0.0, 0.2)
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector3(1.15, 0.05, 1.15), 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(n.hide)


## Die erstarrte Armee: die Körper der Horde (enemies/horde.gd) in Ringen, ein Zeichenaufruf, ohne Rechnung je Bild. Nur die
## vorderen Reihen haben Körper, dahinter glimmen bloß noch Augen im Dunst.
class Host extends Node3D:
	const FRONT := 11.0            # m/s, so schnell läuft der Zerfall nach außen
	var _at := PackedVector3Array()
	var _meshes: Array[MultiMesh] = []
	var _mats: Array = []
	var _bodies := 0
	var _wave := -1.0              # s seit dem Zerfall
	var _from := Vector3.ZERO

	func _ready() -> void:
		Horde._make_materials()
		var body: Mesh = load("res://assets/look/gegner/horde.res")
		var idle: Array = body.get_meta("clips")["idle"]
		var yaw := PackedFloat32Array()
		var ring := RADIUS + 0.9
		while ring < RADIUS + 15.0:
			var n := int(TAU * ring / 1.05)
			for i in n:
				var p := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + randf_range(-0.2, 0.2)) / n) * (ring + randf_range(-0.25, 0.25))
				if p.distance_to(GATE) < 4.2 or p.normalized().dot(GATE.normalized()) > 0.9 and ring > RADIUS + 3.0 or randf() < 0.05:
					continue
				_at.append(p)
			ring += 1.15 if ring < RADIUS + 5.0 else 1.6
		_bodies = mini(_at.size(), Config.eco(300, 170))
		for k in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = [body, body.get_meta("eyes")][k]
			mm.instance_count = [_bodies, _at.size()][k]
			_meshes.append(mm)
			var m: ShaderMaterial = Horde._mats[k].duplicate()
			_mats.append(m)
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.custom_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 10, 80))
			add_child(mi)
			m.set_shader_parameter("veil", Vector4(global_position.x, global_position.z, RADIUS + 1.5, RADIUS + 7.0))
		Lights.mapped.append_array(_mats)
		for i in _at.size():
			var b := Basis(Vector3.UP, atan2(-_at[i].x, -_at[i].z) + randf_range(-0.2, 0.2)).scaled(Vector3.ONE * randf_range(1.0, 1.3))
			for k in 2:
				if i < _meshes[k].instance_count:
					_meshes[k].set_instance_transform(i, Transform3D(b, _at[i]))
					_meshes[k].set_instance_custom_data(i, Color(idle[0] + randi() % int(idle[1]) if k == 0 or i >= _bodies else 0, 0, 0, 0))
		for i in _bodies:          # Augen sitzen im selben Kopf
			_meshes[1].set_instance_custom_data(i, _meshes[0].get_instance_custom_data(i))

	func _exit_tree() -> void:
		for m in _mats:
			Lights.mapped.erase(m)

	func _gone(i: int, k: float) -> void:
		for mm in _meshes:
			if i < mm.instance_count:
				var c := mm.get_instance_custom_data(i)
				c.b = k
				mm.set_instance_custom_data(i, c)

	## Die n nächsten zu p lösen sich aus der Reihe. Gibt zurück, wo sie standen.
	func take(n: int, p: Vector3) -> Array:
		var near := range(mini(_bodies, 70)).filter(func(i): return _meshes[0].get_instance_custom_data(i).b == 0.0)
		near.sort_custom(func(a, b): return _at[a].distance_squared_to(p) < _at[b].distance_squared_to(p))
		var out := []
		for i in near.slice(2, 2 + n * 2):
			if out.size() < n and i % 2 == 0 or near.find(i) >= 2 + n * 2 - (n - out.size()):
				_gone(i, 1.0)
				out.append(_at[i])
		return out

	func crumble(from: Vector3) -> void:
		_from = from
		_wave = 0.0

	func _process(delta: float) -> void:
		if _wave < 0.0:
			return
		_wave += delta
		for i in _at.size():
			var t := _wave - _at[i].distance_to(_from) / FRONT - fposmod(_at[i].x * 7.13, 0.35)
			if t > 0.0 and t < 1.0:
				_gone(i, clampf(t / 0.8, 0.001, 1.0))
		if _wave > 4.5:
			queue_free()
