## The Endless Pyre: Feuer, das von Tod zu Tod weiterläuft.
## Soot Lung: wer brennend stirbt, zündet die nächsten vier an (Grenze gefallen: zwölf, und der Boden brennt bis zum Morgen).
## The Unquenched: wen der Held trifft, der brennt, bis er fällt; Bosse lange (Grenze gefallen: auch sie, bis sie fallen).
## Ember Arsenal: Schützen zielen auf Gegner neben Brennenden (heat). Rüstung: Feuer in der Nähe heilt.
extends BuildPower

const LEAP := 7.0                  # m, so weit springt das Feuer
const PATCH := 1.5                 # m Halbmesser eines Brandflecks
const PATCHES := 16

var _patches: Array = []          # [Ort, Zeichen im Boden]
var _t := 0.0
var _hot: Array = []              # Orte brennender Gegner in diesem Bild
var _hot_frame := -1


func struck(e: Node3D) -> void:
	if not builds.sword(id) or not e.is_alive() or e.is_converted():
		return
	if e.is_in_group("boss"):
		e.ignite(hit(0.35), Config.forever if builds.open(id, "blade") else 9.0)
	else:
		e.ignite(maxf(e.max_hp * 0.04 * (1.0 + 0.1 * builds.depth(id)), hit(0.12)), Config.forever)


func on_kill(e: Node3D, burning: bool) -> void:
	if burning and builds.charm(id):
		_leap.call_deferred(e.global_position, maxf(e._burn_dps, hit(0.3)))


## Verzögert: Ketten ohne Rekursion
func _leap(at: Vector3, dps: float) -> void:
	var far := builds.open(id, "charm")
	var next := near(at, LEAP).filter(func(e): return not e.is_burning()).slice(0, 12 if far else 4)
	for e in next.slice(0, 4):   # vier Bahnen genügen dem Auge
		EmberStream.release(hero, at + Vector3(0, 0.7, 0), 1, Vector3.ZERO, e)
	for e in next:
		e.ignite(minf(dps, hit(1.2)), Config.ember_burn_time * 2.0)
	if not next.is_empty():
		Sfx.play_at("ignite", at, -8.0, 0.15)
	if far:
		_scorch(at)


func _scorch(at: Vector3) -> void:
	if _patches.any(func(p): return p[0].distance_to(at) < PATCH):
		return
	var m := RuneFx._ground(preload("res://shaders/brandfleck.gdshader"), "glut", 0)
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * PATCH * 3.0
	q.subdivide_width = 8
	q.subdivide_depth = 8
	var mi := AshFx.node(world(), q, m)
	mi.global_position = Vector3(at.x, 0.06, at.z)
	mi.create_tween().tween_method(func(v: float) -> void: m.set_shader_parameter("grow", v), 0.0, 1.0, 0.8)
	_patches.append([at, mi])
	if _patches.size() > PATCHES:
		_quench(_patches[0])


func _quench(p: Array) -> void:
	_patches.erase(p)
	var m: ShaderMaterial = p[1].material_override
	var tw: Tween = p[1].create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("grow", v), 1.0, 0.0, 1.5)
	tw.tween_callback(p[1].queue_free)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	for p in _patches.duplicate():
		if builds.fort().phase() == "work" and not Lights.below:
			_quench(p)
			continue
		for e in near(p[0], PATCH):
			e.ignite(hit(0.35), 1.5)
	if builds.clad(id) and hero.is_alive() and hero.health < hero.max_hp():
		var n := near(hero.global_position, 6.0).filter(func(e): return e.is_burning()).size() \
				+ _patches.filter(func(p): return p[0].distance_to(hero.global_position) < 3.0).size() * 2
		if n > 0:
			hero.heal(hero.max_hp() * minf(0.005 + 0.002 * n, 0.015))   # je halbe Sekunde: 1,4 bis 3 % je s


func clear() -> void:
	for p in _patches.duplicate():
		_quench(p)


## So viel näher (m) wirkt dieser Gegner auf Schützen: Brennt neben ihm einer, trägt dessen Tod das Feuer weiter.
func heat(e: Node3D) -> float:
	if not builds.house(id):
		return 0.0
	if Engine.get_process_frames() != _hot_frame:
		_hot_frame = Engine.get_process_frames()
		_hot = hero.combat.enemies().filter(func(x): return x.is_burning()).map(func(x): return x.global_position)
	return 5.0 if not e.is_burning() and _hot.any(func(p): return p.distance_squared_to(e.global_position) < 9.0) else 0.0


## Drei Ember im Dorffeuer: Wirft der Held während eines Angriffs Asche hinein, regnet es Glut vor dem Tor.
func rain(might: float) -> void:
	for i in 3:
		get_tree().create_timer(0.5 * i, false).timeout.connect(func() -> void:
			var at := HearthRunes.FRONT + Vector3(5.0 * (i - 1), 0, -1.5 * (i % 2))
			RuneFx.arrows(world(), at, 3.6)
			Sfx.play_at("shoot", at, 0.0, 0.1)
			get_tree().create_timer(0.45, false).timeout.connect(func() -> void:
				Sfx.play_at("slam", at, -5.0, 0.1)
				for e in near(at, 4.2):
					e.take_damage(hit(1.2) * might, hero)
					e.ignite(hit(0.4), Config.ember_burn_time * 2.0)))
