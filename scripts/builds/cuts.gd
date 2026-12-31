## The Thousand Cuts: Jeder Dash lässt eine Schnittlinie stehen. Steht der Held einen Atemzug still, schneiden alle zugleich.
## Wie viele: The Runners' Yard 1, Ash Thread 3, The Needle 2, je gefallene Grenze 3, je Vertiefung 1. Ist kein Platz mehr,
## schneidet die älteste von selbst. Ein Schnitt, der trifft, macht den Dash bereit, mit Ash Thread auch ein Dash durch drei Gegner. The Needle: Schnitte laufen über
## beide Enden hinaus (RUN), und wo sie sich kreuzen, doppelt so tief. Bosse
## spüren jede weitere Linie eines Schnitts nur zu 40 %. Ash Thread, Grenze gefallen: Schließen Linien einen Ring, fällt alles darin (Bosse nehmen schweren Schaden).
extends BuildPower

const LIFE := 10.0                # s, dann verweht eine Linie (Grenze der Needle gefallen: nie)
const STILL := 0.25                # s Stehen, bis sie schneiden
const REACH := 0.9                 # m neben der Linie trifft sie noch, mit The Needle doppelt so weit
const RUN := 3.0                   # m: mit The Needle läuft der Schnitt so weit über beide Enden hinaus
const GAP := 2.6                   # m: so weit dürfen zwei Linien eines Rings auseinanderliegen

var _lines: Array = []            # [a, b, Alter, Bild]
var _start := Vector3.INF         # Dash läuft: hier begann er
var _still := 0.0
var _run_t := 0.0


func most() -> int:
	var n := int(builds.house(id)) + 3 * int(builds.charm(id)) + 2 * int(builds.sword(id)) + builds.depth(id)
	return n + 3 * int(builds.charm(id) and builds.open(id, "charm")) + 3 * int(builds.sword(id) and builds.open(id, "blade"))


func dashed() -> void:
	if most() > 0:
		_start = hero.global_position
		_still = 0.0


func clear() -> void:
	for l in _lines:
		_fade(l[3], 0.2)
	_lines = []
	_start = Vector3.INF


func _physics_process(delta: float) -> void:
	_yard(delta)
	if _start != Vector3.INF and not hero.is_dashing():
		_lay(_start, hero.global_position)
		_start = Vector3.INF
	if _lines.is_empty():
		return
	for l in _lines.duplicate():
		l[2] += delta
		if l[2] > LIFE and not (builds.sword(id) and builds.open(id, "blade")):
			_lines.erase(l)
			_fade(l[3], 0.6)
	_still = _still + delta if hero.velocity.length() < 0.3 and hero.is_alive() and not hero.is_dashing() else 0.0
	if _still >= STILL:
		_cut(_lines)
		_lines = []


func _lay(a: Vector3, b: Vector3) -> void:
	if Vector2(a.x - b.x, a.z - b.z).length() < 0.8:
		return
	_lines.append([a, b, 0.0, _draw(a, b)])
	if builds.charm(id) and _along(a, b).size() >= 3:
		hero._dash_cd = 0.0
	Sfx.play_at("swing", b, -14.0, 0.2)
	if _lines.size() > most():
		_cut([_lines.pop_front()])


## Gegner auf dieser Linie
func _along(a: Vector3, b: Vector3) -> Array:
	var wide := REACH * (2.0 if builds.sword(id) else 1.0)
	return near((a + b) * 0.5, a.distance_to(b) * 0.5 + wide).filter(func(e):
		var p := _flat(e.global_position)
		return Geometry2D.get_closest_point_to_segment(p, _flat(a), _flat(b)).distance_to(p) <= wide + e.hit_radius)


## Diese Linien schneiden, dicht nacheinander.
func _cut(lines: Array) -> void:
	var ring := _ring(lines) if builds.charm(id) and builds.open(id, "charm") else PackedVector2Array()
	var foes := {}   # Gegner -> Zahl der Linien, die ihn treffen
	for l in lines:
		if builds.sword(id):
			var on: Vector3 = (l[1] - l[0]).normalized() * RUN
			l[0] -= on
			l[1] += on
		for e in _along(l[0], l[1]):
			foes[e] = foes.get(e, 0) + 1
	for i in lines.size():
		_flash(lines[i][3], 0.03 * i)
	Sfx.play_at("swing", hero.global_position, 0.0 if lines.size() > 2 else -6.0, 0.1)
	if not ring.is_empty():
		var c := Vector2.ZERO
		for p in ring:
			c += p / ring.size()
		RuneFx.ripple(world(), Vector3(c.x, 0, c.y), 3.0, 0.0, 1.5, true)
		Sfx.play("toll", -6.0, 0.05)
		for e in near(Vector3(c.x, 0, c.y), 14.0):
			if Geometry2D.is_point_in_polygon(_flat(e.global_position), ring):
				foes[e] = maxi(foes.get(e, 0), 6) if e.is_in_group("boss") else 1000
	if foes.is_empty():
		return
	for e in foes:
		var n: int = foes[e]
		RuneFx.cut(world(), e)
		var deep: float = n * (2.0 if n > 1 and builds.sword(id) else 1.0)
		if e.is_in_group("boss"):   # sonst fiele er in wenigen Atemzügen
			deep = 1.0 + 0.4 * (n - 1)
		var deal: float = e.hp + 1.0 if n >= 1000 else hit(Config.cut_damage) * deep
		e.take_damage(deal, hero)
		builds.struck(e)
	hero._dash_cd = 0.0
	if builds.clad(id):
		hero._invuln_until = maxf(hero._invuln_until, hero._now() + 1.0)
	get_tree().call_group("camera", "impact", minf(0.15 + 0.05 * foes.size(), 0.6))


## Kreuzen sich zwei Linien und liegen die dazwischen lückenlos, umschließen sie eine Fläche. Leer = kein Ring.
func _ring(lines: Array) -> PackedVector2Array:
	for i in lines.size():
		for j in range(lines.size() - 1, i + 1, -1):
			var x = Geometry2D.segment_intersects_segment(_flat(lines[i][0]), _flat(lines[i][1]), _flat(lines[j][0]), _flat(lines[j][1]))
			if x == null and _flat(lines[j][1]).distance_to(_flat(lines[i][0])) < 1.2:   # fast geschlossen zählt
				x = _flat(lines[i][0])
			if x == null or not range(i, j).all(func(k): return lines[k][1].distance_to(lines[k + 1][0]) < GAP):
				continue
			var out := PackedVector2Array([x, _flat(lines[i][1])])
			for k in range(i + 1, j):
				out.append(_flat(lines[k][0]))
				out.append(_flat(lines[k][1]))
			out.append(_flat(lines[j][0]))
			return out
	return PackedVector2Array()


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


# --- The Runners' Yard ------------------------------------------------------------------------------

## Ein Träger hat eine Last abgesetzt.
func hauled() -> void:
	if builds.house(id):
		hero._dash_cd = 0.0


## Während eines Angriffs bringen Läufer Pfeile ans Tor.
func _yard(delta: float) -> void:
	_run_t -= delta
	if _run_t > 0.0:
		return
	_run_t = 5.0
	if get_tree().get_first_node_in_group("siege").active and builds.lent == "" and builds.house(id):
		builds.fort().add_good("pfeile", Config.yard_arrows)
		hero._dash_cd = 0.0


# --- Bild ---------------------------------------------------------------------------------------------

func _draw(a: Vector3, b: Vector3) -> MeshInstance3D:
	var way := (b - a) * Vector3(1, 0, 1)
	var long := way.length()
	var q := PlaneMesh.new()
	q.size = Vector2(1.6, long + 1.2)
	q.subdivide_depth = int(long * 2.0)
	q.subdivide_width = 2
	var m := RuneFx._ground(preload("res://shaders/schnitt.gdshader"), "flink", 1)
	m.set_shader_parameter("span", Vector2(q.size.x, q.size.y))
	var mi := AshFx.node(world(), q, m)
	mi.global_position = (a + b) * Vector3(0.5, 0, 0.5) + Vector3(0, 0.07, 0)
	mi.rotation.y = atan2(way.x, way.z)
	mi.create_tween().tween_method(func(v: float) -> void: m.set_shader_parameter("grow", v), 0.0, 1.0, 0.12)
	return mi


## Die Linie blitzt knochenweiß auf, schießt mit The Needle über ihre Enden hinaus und reißt auseinander.
func _flash(mi: MeshInstance3D, late: float) -> void:
	var m: ShaderMaterial = mi.material_override
	var size: Vector2 = mi.mesh.size
	var far := 1.0 + 2.0 * RUN / size.y if builds.sword(id) else 1.0
	var tw := mi.create_tween()
	tw.tween_interval(late)
	tw.tween_method(func(v: float) -> void:
		mi.scale.z = lerpf(1.0, far, v)
		m.set_shader_parameter("span", Vector2(size.x, size.y * mi.scale.z))
		m.set_shader_parameter("flash", v), 0.0, 1.0, 0.07)
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("flash", v), 1.0, 2.0, 0.35).set_ease(Tween.EASE_OUT)
	tw.tween_callback(mi.queue_free)


func _fade(mi: MeshInstance3D, secs: float) -> void:
	var m: ShaderMaterial = mi.material_override
	var tw := mi.create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("grow", v), 1.0, 0.0, secs)
	tw.tween_callback(mi.queue_free)
