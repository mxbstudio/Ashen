## Die Regel von The Drowned Nave (1.1.): schwarzes, kniehohes Wasser. Jeder Schritt des Helden macht Ringe. Wer darunter liegt und
## sie oft genug spürt (Config.wade_heard), steht auf. Wer stillsteht, macht keine, und die Ertrunkenen vergessen ihn wieder.
## Bild: das Netz des Bodens noch einmal als Wasser (shaders/flut.gdshader); die Figuren stehen dafür Figur.deep tiefer.
class_name Flut
extends Node3D

const SPEED := 6.5                 # m/s, so schnell läuft ein Ring hinaus
const MAX := 16                    # wie im Shader

var _hero: Node3D
var _mats: Array[ShaderMaterial] = []
var _rings: Array = []             # [Mitte (Vector2, relativ), Halbmesser, Reichweite]
var _last := Vector2.ZERO
var _way := 0.0
var _sunk: Array[EnemyBase] = []


## bau = null: In der Monsterwelt legt monsterwelt.gd selbst die Fläche (surface).
func _init(bau: GruftBau, hero: Node3D) -> void:
	_hero = hero
	if bau:
		for g in bau.grounds:
			surface(_tight(g.mesh))
			g.visible = false


func _exit_tree() -> void:
	Figur.deep = 0.0


## Die Platten des Bodens ohne ihre Fugen.
static func _tight(mesh: Mesh) -> Mesh:
	var a := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	for i in range(0, v.size(), 3):
		if uv[i].x > 0.5:          # Mitte einer Platte
			for k in 2:
				v[i + 1 + k] = v[i] + (v[i + 1 + k] - v[i]) * 1.025
	a[Mesh.ARRAY_VERTEX] = v
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


func surface(mesh: Mesh) -> void:
	if _mats.is_empty():
		var water := ShaderMaterial.new()
		water.shader = preload("res://shaders/flut.gdshader")
		var crest := ShaderMaterial.new()
		crest.shader = Shader.new()
		crest.shader.code = "#define CREST\n" + water.shader.code
		crest.render_priority = 3
		water.next_pass = crest
		_mats = [water, crest]
		for m in _mats:
			m.set_shader_parameter("noise_tex", GruftBau.NOISE)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mats[0]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Ein Gegner legt sich unter das Wasser: unsichtbar und kein Ziel, nur ein fahler Schein verrät ihn.
func sink(e: EnemyBase) -> void:
	e.model.visible = false
	e.remove_from_group("enemies")
	e.set_meta("sunk", 0.0)
	var g := Wegmarken.glow(Vector3(0, 0.1, 0), Color(0.42, 0.72, 0.74), 1.5, 0.14)
	e.add_child(g)
	e.set_meta("gleam", g)
	_sunk.append(e)


## Hat er den Helden gehört? Dann steht er auf.
func heard(e: EnemyBase) -> bool:
	if e.get_meta("sunk") < Config.wade_heard:
		return false
	_sunk.erase(e)
	e.get_meta("gleam").queue_free()
	e.remove_meta("gleam")
	e.remove_meta("sunk")
	e.model.visible = true
	e.add_to_group("enemies")
	e.rise()
	e.set_physics_process(true)
	ring(e.global_position, 3.0)
	Sfx.play_at("splash", e.global_position, 2.0, 0.2)
	return true


func ring(at: Vector3, reach: float) -> void:
	if _rings.size() >= MAX:
		_rings.pop_front()
	var p := to_local(at)
	_rings.append([Vector2(p.x, p.z), 0.25, reach])


func _physics_process(delta: float) -> void:
	var at := to_local(_hero.global_position)
	var p := Vector2(at.x, at.z)
	var step := p.distance_to(_last)
	_last = p
	if step < 2.0 and _hero.is_alive():   # kein Sprung durch ein Portal
		_way += step
		if _way > Config.wade_step:
			_way = 0.0
			ring(_hero.global_position, Config.wade_ring * (1.5 if _hero.is_dashing() else 1.0))
			Sfx.play_at("splash", _hero.global_position, -15.0, 0.25)
	for e in _sunk:
		if not is_instance_valid(e):
			continue
		var l := to_local(e.global_position)
		var q := Vector2(l.x, l.z)
		var k: float = maxf(e.get_meta("sunk") - delta * Config.wade_forget, 0.0)
		for r in _rings:
			var d: float = q.distance_to(r[0])
			if d > r[1] and d <= r[1] + SPEED * delta and d < r[2]:
				k += 1.0
		if q.distance_to(p) < 1.1:     # auf ihn getreten
			k = Config.wade_heard
		e.set_meta("sunk", k)
		e.get_meta("gleam").material_override.set_shader_parameter("strength", 0.14 + 0.5 * k / Config.wade_heard)
	for r in _rings:
		r[1] += SPEED * delta
	_rings = _rings.filter(func(r): return r[1] < r[2])


func _process(_delta: float) -> void:
	Figur.deep = Config.wade_deep      # jedes Bild: Die Flut der letzten Etage räumt sich erst nach dem Aufbau der nächsten weg
	var out := PackedVector4Array()
	for r in _rings:
		out.append(Vector4(r[0].x, r[0].y, r[1], 1.0 - smoothstep(0.35, 1.0, r[1] / r[2])))
	out.resize(MAX)
	for m in _mats:
		m.set_shader_parameter("rings", out)
		m.set_shader_parameter("ring_count", _rings.size())
		m.set_shader_parameter("hero", to_local(_hero.global_position))
