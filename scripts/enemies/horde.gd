## Die Horde (28.12., Max: „so ne richtige Horde“): Hunderte Kriecher als ein Schwarm. Ein Knoten rechnet und zeichnet alle:
## - Weg: ein Feld aus 1-m-Zellen führt um Bäume und Felsen herum zum Tor (_build_field, einmal je Belagerung)
## - Gedränge: Nachbarn schieben sich auseinander; wo es zu eng wird, klettern sie übereinander
## - Jeder denkt nur jedes THINK-te Bild, bewegt wird er in jedem
## - Bild: zwei MultiMeshes (Körper, Augen) mit gebackenen Bewegungen (shaders/schwarm.gdshader, tools/figur/horde_backen.gd)
## siege.gd stellt sie in der Schwarm-Nacht auf (NightData „horde“), einzelne Kriecher: horde_crawler.gd.
class_name Horde
extends Node3D

const Member := preload("res://scripts/enemies/horde_crawler.gd")
const WorldScript := preload("res://scripts/world.gd")
const THINK := 4                   # jeder denkt jedes vierte Bild
const FIELD := Rect2i(-46, -78, 92, 65)   # x, z der Zellen (1 m) vor der Mauer
const TIGHT := 0.88                # m – näher kommen sich zwei nicht freiwillig
const RING := 1.4                  # m – so viel Platz bleibt rund um den Helden
const LEAP_FROM := 0.27            # s – der Biss-Sprung beginnt mitten im Ausholen …
const LEAP_HIT := 0.35             # … und trifft so viel später
const FPS := 30.0

static var pressed := false        # der Held steckt mitten darin: er bekommt seinen Umriss (look/umriss.gd)
var aggro: float = Config.horde_aggro   # m – so nah am Helden lassen sie vom Tor ab
var waiting := false               # eine Welle sammelt sich noch im Dunkeln
var _all: Array[Member] = []
var _dying_now: Array[Member] = []
var _gate: Node3D
var _hero: Node3D
var _next := PackedInt32Array()    # Zelle -> nächste Zelle auf dem Weg zum Tor (−1 = Hindernis)
var _head := PackedInt32Array()    # Gedränge: Zelle -> erster Kriecher darin …
var _link := PackedInt32Array()    # … -> der nächste
var _tick := 0
var _ending := false
var _prey: Array = []              # wen sie beißen: [Knoten, Stelle, Reichweite]
var _at_gate := 0                  # so viele hämmern gerade ans Tor
var _hammer := 0                   # … (zählt für die laufende Runde)
var _biting := 0                   # so viele springen gerade den Helden an
var _clips: Dictionary
var _buf := PackedFloat32Array()
var _meshes: Array[MultiMesh] = []
static var _mats: Array[ShaderMaterial] = []


func setup(gate: Node3D, hero: Node3D) -> void:
	_gate = gate
	_hero = hero
	_head.resize(FIELD.size.x * FIELD.size.y)
	var body: Mesh = load("res://assets/look/gegner/horde.res")
	_clips = body.get_meta("clips")
	_make_materials()
	for k in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = [body, body.get_meta("eyes")][k]
		mm.instance_count = Config.horde_max + 60   # dazu, wer gerade zerfällt
		mm.visible_instance_count = 0
		_meshes.append(mm)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _mats[k]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 20, 400))
		add_child(mi)
	_buf.resize(_meshes[0].instance_count * 16)
	_build_field()


static func _make_materials() -> void:
	if not _mats.is_empty():
		return
	var src: Shader = preload("res://shaders/schwarm.gdshader")
	var eyes := Shader.new()
	eyes.code = "#define EYES\n" + src.code
	for s in [src, eyes]:
		var m := ShaderMaterial.new()
		m.shader = s
		m.render_priority = Material.RENDER_PRIORITY_MIN + 3 + _mats.size()   # nach der Aschewelt, Augen zuletzt
		m.set_shader_parameter("bones_tex", preload("res://assets/look/gegner/horde_bewegung.res"))
		_mats.append(m)
	for t in [["color_tex", "farbe"], ["normal_tex", "normal"], ["orm_tex", "orm"], ["glow_tex", "glut"]]:
		_mats[0].set_shader_parameter(t[0], load("res://assets/look/gegner/horde_%s.png" % t[1]))
	_mats[0].set_shader_parameter("noise_tex", preload("res://assets/look/rausch.png"))
	Lights.mapped.append_array(_mats)


func _exit_tree() -> void:
	pressed = false


func add(m: Member, pos: Vector3) -> void:
	m.horde = self
	m.at = Vector2(pos.x, pos.z)
	m.yaw = atan2(_gate.global_position.x - pos.x, _gate.global_position.z - pos.z)
	waiting = true
	_all.append(m)


func charge() -> void:
	waiting = false
	for m in _all:
		m.waits = false


func release(m: Member) -> void:
	m.remove_from_group("enemies")
	_all.erase(m)


func count() -> int:
	return _all.size()


## Kann hier einer stehen (Weg zum Tor bekannt)?
func open_at(p: Vector3) -> bool:
	return not _next.is_empty() and _next[_cell(Vector2(p.x, p.z))] >= 0


## Das Tor ist gefallen: die Vordersten brechen als richtige Kriecher ins Lager ein, der Rest bleibt vor der Mauer.
func break_in(n: int) -> Array:
	var g := Vector2(_gate.global_position.x, _gate.global_position.z)
	_all.sort_custom(func(a, b): return a.at.distance_squared_to(g) < b.at.distance_squared_to(g))
	return _all.filter(func(m): return m.is_alive()).slice(0, n).map(func(m): return m.embody())   # Tote räumt erst das nächste Bild weg


## Belagerung vorbei: Wer noch lebt, wird zu Asche, einer nach dem anderen. Danach räumt sie sich selbst weg.
func finish() -> void:
	_ending = true
	for m in _all.duplicate():
		release(m)
		m.hp = 0.0
		m._dying = EnemyBase.DISSOLVE_TIME + randf() * 1.6
		m.play("die")
		_dying_now.append(m)


# --- Weg zum Tor ----------------------------------------------------------------------------------------

func _cell(p: Vector2) -> int:
	return clampi(floori(p.x) - FIELD.position.x, 0, FIELD.size.x - 1) \
			+ clampi(floori(p.y) - FIELD.position.y, 0, FIELD.size.y - 1) * FIELD.size.x


func _center(c: int) -> Vector2:
	return Vector2(c % FIELD.size.x + FIELD.position.x + 0.5, c / FIELD.size.x + FIELD.position.y + 0.5)


## Hindernisse abtasten (über mehrere Bilder verteilt), dann vom Tor aus rückwärts den kürzesten Weg in jede Zelle tragen.
func _build_field() -> void:
	var w := FIELD.size.x
	var n := w * FIELD.size.y
	var next := PackedInt32Array()
	next.resize(n)
	next.fill(-2)                  # noch nicht erreicht
	var wall := _gate.global_position.z - WorldScript.WALL_THICK / 2.0
	for t: Vector3 in _trees():
		next[_cell(Vector2(t.x, t.y))] = -1
	var ball := SphereShape3D.new()
	ball.radius = 0.4
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = 1
	for c in n:
		if c % (w * 5) == 0:
			await get_tree().physics_frame
		var p := _center(c)
		q.transform.origin = Vector3(p.x, 0.8, p.y)
		if p.y > wall or not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			next[c] = -1
	var open := PackedInt32Array()
	for x in range(-2, 2):
		var c := _cell(Vector2(_gate.global_position.x + x + 0.5, wall - 0.5))
		next[c] = c
		open.append(c)
	var i := 0
	while i < open.size():         # Breitensuche; gerade Schritte zuerst, dann schräge
		var c := open[i]
		i += 1
		for d: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
			var x := c % w + d.x
			var y := c / w + d.y
			if x < 0 or y < 0 or x >= w or y >= FIELD.size.y:
				continue
			var k := x + y * w
			if next[k] == -2 and (d.x * d.y == 0 or next[c + d.x] != -1 and next[c + d.y * w] != -1):   # nie schräg um eine Ecke
				next[k] = c
				open.append(k)
	_next = next


func _trees() -> Array:
	var out := []
	var forest := get_tree().get_first_node_in_group("forest")
	if forest:
		forest.shadow_circles(Vector2(FIELD.get_center()), FIELD.size.x / 2.0, out)
	return out


# --- Rechnen --------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_tick += 1
	if _tick % THINK == 0:
		_at_gate = _hammer
		_hammer = 0
	if _tick % 12 == 0:
		_find_prey()
	_all = _all.filter(func(m): return not _fallen(m))
	_crowd()
	var g := Vector2(_gate.global_position.x, _gate.global_position.z - WorldScript.WALL_THICK / 2.0)
	_biting = 0
	for m in _all:
		if m.bite_t > 0.0 and m.victim == _hero:
			_biting += 1
	for i in _all.size():
		var m := _all[i]
		if m.hp <= 0.0:
			continue
		if m._stop > 0.0:
			m._stop -= delta
			continue
		if (i + _tick) % THINK == 0:
			_think(m, i, g, delta * THINK)
			if m.hp <= 0.0:
				continue
		var step := (m.vel + Vector2(m._knock.x, m._knock.z)) * delta
		m._knock = m._knock.move_toward(Vector3.ZERO, 25.0 * delta)
		if not _next.is_empty() and step != Vector2.ZERO and _next[_cell(m.at + step)] == -1 and _next[_cell(m.at)] != -1:   # Hindernis: daran entlang
			m.narrow = 1.0
			if _next[_cell(m.at + Vector2(step.x, 0.0))] != -1:
				step.y = 0.0
			elif _next[_cell(m.at + Vector2(0.0, step.y))] != -1:
				step.x = 0.0
			else:
				step = Vector2.ZERO
		m.at += step
		m.at.y = minf(m.at.y, g.y - 0.3)
		m.global_position = Vector3(m.at.x, m.lift, m.at.y)
	for m in _dying_now:
		if m._stop > 0.0:
			m._stop -= delta
			continue
		m._dying -= delta
		m.at += Vector2(m._fling.x, m._fling.z) * delta
		m._fling *= exp(-4.5 * delta)
	if _tick % 12 == 0:
		for m in _dying_now:
			if m._dying <= 0.0:
				if Run.treeless() and randi() % 6 == 0:   # Bonereach: die übrigen zertreten die Nachkommenden
					Remains.lay(get_parent(), m.global_position, "crawler")
				m.queue_free()
		_dying_now = _dying_now.filter(func(m): return m._dying > 0.0)
		if _ending and _dying_now.is_empty():
			queue_free()


## Erschlagen (EnemyBase._die lief schon): ab jetzt nur noch Bild.
func _fallen(m: Member) -> bool:
	if m._dying < 0.0:
		return false
	_dying_now.append(m)
	return true


## Beute ist nur, wer draußen steht; an die Schützen auf dem Steg kommen sie nicht heran.
func _find_prey() -> void:
	_prey.clear()
	pressed = _all.filter(func(m): return m.at.distance_squared_to(Vector2(_hero.global_position.x, _hero.global_position.z)) < 9.0).size() > 5
	if is_instance_valid(_hero) and _hero.is_alive() and _hero.runes.hidden <= 0.0 and _hero.global_position.z < _gate.global_position.z:
		_prey.append([_hero, Vector2(_hero.global_position.x, _hero.global_position.z), aggro])
	for group in ["prey", "converts", "iron"]:
		for r in get_tree().get_nodes_in_group(group):
			if r.is_alive() and r.global_position.z < _gate.global_position.z - 3.5 and (group != "prey" or r.is_exposed()):
				_prey.append([r, Vector2(r.global_position.x, r.global_position.z), Config.convert_aggro])


## Wer steht in welcher Zelle?
func _crowd() -> void:
	_head.fill(-1)
	_link.resize(_all.size())
	for i in _all.size():
		var c := _cell(_all[i].at)
		_link[i] = _head[c]
		_head[c] = i


func _think(m: Member, i: int, g: Vector2, dt: float) -> void:
	if m._burn_time > 0.0:
		m._burn_time -= dt
		m._burn_tick += dt
		if m._burn_tick >= 0.5:
			m._burn_tick = 0.0
			m.take_damage(m._burn_dps * 0.5)
			if m.hp <= 0.0:
				return
	m._stagger_t -= dt
	m._mark_t -= dt
	m._slow_t -= dt
	m._root_t -= dt
	m._fear_t -= dt
	m._flash = maxf(m._flash - dt, 0.0)
	m.bite_cd -= dt
	m.narrow -= dt
	m.born = maxf(m.born - dt, 0.0)

	# Wohin?
	var want := Vector2.ZERO
	var goal: Node3D = null
	var to := Vector2.ZERO
	var d := INF
	for p in _prey:
		var v: Vector2 = p[1] - m.at
		var l := v.length()
		if l < p[2] and l < d and is_instance_valid(p[0]):
			d = l
			to = v
			goal = p[0]
	var pushing := false           # drängt an Tor oder Beute: hier türmen sie sich
	if m.bite_t > 0.0:
		m.bite_t -= dt
		want = to.normalized() * m.speed * (1.3 if d > 0.8 else 0.0)
		if m.bite_t <= 0.0:
			if goal == m.victim and d < RING + 0.4 and is_instance_valid(m.victim) and m.victim.is_alive():
				m.bite()
			m.victim = null
	elif m._fear_t > 0.0 and is_instance_valid(_hero):
		want = (m.at - Vector2(_hero.global_position.x, _hero.global_position.z)).normalized() * m.speed * 1.2
	elif goal:
		pushing = d < 3.0
		want = to / maxf(d, 0.01)
		if d < 3.5:
			want += Vector2(-want.y, want.x) * m.side * 0.45   # umringen statt Schlange stehen
		want *= m.speed * clampf((d - RING + 0.15) * 1.5, 0.0, 1.0)
		if d < RING + 0.8 and m.bite_cd <= 0.0 and m._stagger_t <= 0.0 and (goal != _hero or _biting < Config.horde_biters):
			m.victim = goal
			m.bite_t = LEAP_HIT
			m.bite_cd = randf_range(Config.crawler_attack_pause.x, Config.crawler_attack_pause.y)
			_biting += int(goal == _hero)
			m.play("leap", LEAP_FROM * FPS)
	elif m.waits or _next.is_empty():
		pass
	elif not _gate.is_intact():    # Tor gefallen: sie belauern das Loch, hinein gehen nur die Vordersten (break_in)
		var far := m.at.distance_to(g)
		want = (g - m.at).normalized() * m.speed * clampf((far - 6.0) * 0.5, -0.5, 1.0)
	elif absf(m.at.x - g.x) < 2.6 and m.at.y > g.y - 1.3:
		pushing = true
		want = Vector2(0.0, 0.5)
		_hammer += 1
		_gate.take_damage(m.gate_dps * (1.0 + (m.power - 1.0) * Config.gate_power_share) * dt
				* minf(1.0, float(Config.horde_gate) / maxi(_at_gate, 1)))
		if m.clip != "leap":
			m.play("leap", randf() * 6.0)
		if randf() < dt * 0.6:
			Sfx.play_at("gate", m.global_position, -8.0)
	else:
		var c := _cell(m.at)
		if _next[c] < 0:           # steckt in einem Hindernis (umgestoßen): geradewegs heraus
			want = (g - m.at).normalized() * m.speed
		else:
			want = _center(_next[c]) if m.narrow > 0.0 else _center(_next[_next[_next[c]]]) + Vector2(m.side * 0.4, 0.0)
			want = (want - m.at).normalized() * m.speed
			pushing = m.at.y > g.y - 5.0 and absf(m.at.x - g.x) < 5.0

	# Gedränge
	var push := Vector2.ZERO
	var near := 0
	var cx := clampi(floori(m.at.x) - FIELD.position.x, 1, FIELD.size.x - 2)
	var cy := clampi(floori(m.at.y) - FIELD.position.y, 1, FIELD.size.y - 2)
	for y in range(cy - 1, cy + 2):
		for x in range(cx - 1, cx + 2):
			var k := _head[x + y * FIELD.size.x]
			while k >= 0 and near < 14:
				if k != i:
					var v := m.at - _all[k].at
					var q := v.length_squared()
					if q < TIGHT * TIGHT:
						near += 1
						var l := sqrt(q)
						push += v / l * (TIGHT - l) if l > 0.01 else Vector2(0.3, 0.0).rotated(i)
				k = _link[k]
	if goal == _hero:              # um den Helden bleibt ein Ring frei, sonst sieht man ihn nicht
		if d < RING:
			push -= to / maxf(d, 0.01) * (RING - d) * (0.5 if m.bite_t > 0.0 else 2.0)
		pushing = pushing and d > RING + 0.7
	var high := clampf((near - 4) * 0.16, 0.0, 0.8) if pushing else 0.0
	m.lift = lerpf(m.lift, high, 1.0 - exp(-6.0 * dt)) if high > 0.01 or m.lift > 0.01 else WorldScript.height_at(Vector3(m.at.x, 0.0, m.at.y))

	if m._stagger_t > 0.0:
		want *= Config.stagger_slow
	if m._slow_t > 0.0:
		want *= Config.slow_factor
	if m._root_t > 0.0:
		want = Vector2.ZERO
		push = Vector2.ZERO
	var was := m.vel
	m.vel = was.lerp(want + push * 7.0, 1.0 - exp(-9.0 * dt))
	m.velocity = Vector3(m.vel.x, 0.0, m.vel.y)
	var look := to if goal and d < 3.0 else m.vel
	if look.length_squared() > 0.3:
		m.yaw = lerp_angle(m.yaw, atan2(look.x, look.y), 1.0 - exp(-10.0 * dt))


# --- Zeichnen -------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# nur, wer im Bild ist (die Kamera schaut schräg nach unten, darum am Boden gerechnet)
	var b := cam.global_basis
	var right := Vector2(b.x.x, b.x.z).normalized()
	var fwd := Vector2(-b.z.x, -b.z.z).normalized()
	var vp := get_viewport().get_visible_rect().size
	var h := cam.size if cam.keep_aspect == Camera3D.KEEP_HEIGHT else cam.size * vp.y / vp.x
	var hit := cam.global_position - b.z * (cam.global_position.y / maxf(b.z.y, 0.001))
	var mid := Vector2(hit.x, hit.z)
	var half := Vector2(h * vp.x / vp.y / 2.0 + 1.2, h / 2.0 / maxf(b.z.y, 0.1) + 2.0)
	var n := 0
	for list in [_all, _dying_now]:
		for m: Member in list:
			if n >= _meshes[0].instance_count:
				continue
			var gone := m._dying >= 0.0
			_animate(m, delta, gone)
			var off := m.at - mid
			if absf(off.dot(right)) > half.x or absf(off.dot(fwd)) > half.y:
				continue
			var c := cos(m.yaw) * m.size
			var s := sin(m.yaw) * m.size
			var o := n * 16
			_buf[o] = c
			_buf[o + 2] = s
			_buf[o + 3] = m.at.x
			_buf[o + 5] = m.size
			_buf[o + 7] = m.lift
			_buf[o + 8] = -s
			_buf[o + 10] = c
			_buf[o + 11] = m.at.y
			_buf[o + 12] = _clips[m.clip][0] + int(m.phase)
			_buf[o + 13] = m._flash / EnemyBase.FLASH_TIME
			_buf[o + 14] = clampf(1.0 - m._dying / EnemyBase.DISSOLVE_TIME, 0.0, 1.0) if gone else m.born
			_buf[o + 15] = _state(m)
			n += 1
	for mm in _meshes:
		mm.visible_instance_count = n
		if n > 0:
			mm.buffer = _buf


func _animate(m: Member, delta: float, gone: bool) -> void:
	var len: int = _clips[m.clip][1]
	if gone:
		m.phase = minf(m.phase + delta * FPS * 2.4, len - 1.0)
		return
	var pace := m.vel.length()
	if m.clip == "leap":
		m.phase += delta * FPS
		if m.phase < len:
			return
		m.clip = ""
	var now := "run" if pace > 0.6 else "idle"
	if now != m.clip:
		m.play(now, randf() * _clips[now][1])
		return
	m.phase = fmod(m.phase + delta * FPS * (clampf(pace / m.speed, 0.5, 1.6) if now == "run" else 1.0), len)


## Farbe seines Zustands (Shader): 1 brennt, 2 markiert, 3 erschüttert, 4 gefesselt, 5 verlangsamt; +10 = im Dunkeln sichtbar
func _state(m: Member) -> float:
	var s := 1.0 if m._burn_time > 0.0 else 2.0 if m._mark_t > 0.0 else 3.0 if m._stagger_t > 0.0 \
			else 4.0 if m._root_t > 0.0 else 5.0 if m._slow_t > 0.0 else 0.0
	return s + (10.0 if m.siege_marked or m.revealed_until > Time.get_ticks_msec() / 1000.0 else 0.0)
