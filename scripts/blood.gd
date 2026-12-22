## Blut (22.12., Max: „bring blutsplatter mit ins Spiel“): dunkle Spritzer bei Treffern, Lachen unter Gefallenen.
## Zwei MultiMeshes (Tropfen in der Luft, Flecken am Boden), also zwei Zeichenaufrufe für alles. Die Bahnen rechnet der
## Shader, der Prozessor schreibt nur neue Tropfen. Feste Plätze: der älteste Fleck zerbröselt und wird neu vergeben.
class_name Blood
extends Node3D

const WorldScript := preload("res://scripts/world.gd")
const GRAVITY := 14.0
const SPRAY := [0, 1, 2, 3, 7]   # Felder in assets/look/blut.png
const POOL := [4, 5]
const DRIPS := 6

static var _me: Blood
var _now := 0.0
var _air: MultiMesh
var _floor: MultiMesh
var _air_mat: ShaderMaterial
var _floor_mat: ShaderMaterial
var _air_i := 0
var _floor_i := 0


## Treffer: Blut spritzt von `pos` in Richtung `dir`. k = Wucht (0 … 1), `seen`: sonst nur der Fleck am Boden.
static func hit(parent: Node, pos: Vector3, dir: Vector3, k: float, seen := true) -> void:
	var b := _in(parent)
	if b == null or k <= 0.0:
		return
	k *= Config.blood
	dir = _flat(dir)
	if seen:
		b._throw(pos, dir, 6.0 + 12.0 * k, 0.45, 1.0 + 0.5 * k, 1.0 + 2.0 * k)
	if randf() > 0.3 + 1.5 * k:
		return   # viele kleine Treffer hinterlassen nicht jedes Mal einen Fleck
	var far := randf_range(0.35, 0.6) + 0.4 * k
	b._stain(SPRAY.pick_random(), pos + dir * far, dir.rotated(Vector3.UP, randfn(0.0, 0.2)), randf_range(0.9, 1.3) * (0.65 + 0.7 * k), 0.16)


## Tod: großer Schwall in Schlagrichtung, Tropfen rundum, darunter breitet sich eine Lache aus. size = Körpergröße.
static func burst(parent: Node, pos: Vector3, dir: Vector3, size: float, seen := true) -> void:
	var b := _in(parent)
	if b == null or size <= 0.0:
		return
	size *= sqrt(Config.blood)
	dir = _flat(dir)
	if seen:
		b._throw(pos, dir, 22.0 * size, 0.55, 1.5, 6.0 * size)
		b._throw(pos, Vector3.ZERO, 12.0 * size, 1.0, 1.0, 1.0)
	b._stain(POOL.pick_random(), pos, dir.rotated(Vector3.UP, randf() * TAU), randf_range(1.7, 2.2) * size, 0.25)
	b._stain(SPRAY.pick_random(), pos + dir * 1.15 * size, dir.rotated(Vector3.UP, randfn(0.0, 0.15)), randf_range(1.9, 2.5) * size, 0.2)
	b._stain(DRIPS, pos + dir * 0.6 * size, dir.rotated(Vector3.UP, randf() * TAU), 2.2 * size, 0.35)


static func _flat(dir: Vector3) -> Vector3:
	dir.y = 0.0
	return dir.normalized() if dir.length() > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)


static func _in(parent: Node) -> Blood:
	if Config.blood <= 0.0 or parent == null:
		return null
	if not is_instance_valid(_me) or not _me.is_inside_tree():
		_me = Blood.new()
		parent.add_child(_me)
	return _me


func _ready() -> void:
	top_level = true
	_air_mat = _material(preload("res://shaders/blut_tropfen.gdshader"), Material.RENDER_PRIORITY_MIN + 3)   # über der Dunkelheit
	_air_mat.set_shader_parameter("gravity", GRAVITY)
	_air = _multi(QuadMesh.new(), Config.eco(400, 200), _air_mat)
	_floor_mat = _material(preload("res://shaders/blut_fleck.gdshader"), Material.RENDER_PRIORITY_MIN)   # davor, wie die Wege
	_floor_mat.set_shader_parameter("shape_tex", preload("res://assets/look/blut.png"))
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	_floor = _multi(q, Config.eco(320, 160), _floor_mat)
	_floor_mat.set_shader_parameter("count", float(_floor.instance_count))


func _process(delta: float) -> void:
	_now += delta
	_air_mat.set_shader_parameter("now", _now)
	_floor_mat.set_shader_parameter("now", _now)
	_floor_mat.set_shader_parameter("glow", Lights.by_time(0.3, 1.0))


func _material(shader: Shader, priority: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("noise_tex", preload("res://shaders/smoke_noise.png"))
	m.render_priority = priority
	return m


func _multi(mesh: Mesh, n: int, m: ShaderMaterial) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n
	for i in n:   # leere Plätze: Zeit liegt weit in der Zukunft
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, Vector3(1e9, 0, 0), Vector3.BACK), Vector3.ZERO))
	mm.custom_aabb = AABB(Vector3(-2000, -5, -2000), Vector3(4000, 30, 4000))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.sorting_offset = 5000.0   # Flecken liegen auf den Wegen, nicht darunter
	add_child(mi)
	return mm


## n Tropfen und `gouts` große Schwaden. dir = ZERO: nach allen Seiten.
func _throw(pos: Vector3, dir: Vector3, n: float, spread: float, force: float, gouts: float) -> void:
	var foot := WorldScript.height_at(pos)
	var light := clampf(0.55 + 0.45 * Lights.light_level(pos), 0.55, 1.0)
	for i in int(gouts * 1.5) + int(n / Config.eco(1.0, 2.0)):
		var gout := i < int(gouts * 1.5)
		var out := dir if dir != Vector3.ZERO else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
		out = out.rotated(Vector3.UP, randfn(0.0, spread * (0.5 if gout else 1.0)))
		var v := (out * randf_range(1.5, 5.5) + Vector3.UP * randf_range(0.3, 3.6)) * force
		var from := pos + out * 0.15 + Vector3(0, randf_range(-0.2, 0.2), 0)
		var drop := maxf(from.y - foot, 0.05)
		var time := (v.y + sqrt(v.y * v.y + 2.0 * GRAVITY * drop)) / GRAVITY
		var form := Vector3(randf_range(0.10, 0.24), randf_range(0.022, 0.06), light)
		if gout:
			time = minf(time, randf_range(0.22, 0.38))
			form = Vector3(randf_range(0.32, 0.7), randf_range(0.14, 0.3), light)
		_air.set_instance_transform(_air_i, Transform3D(Basis(v, Vector3(_now + randf() * 0.04, time, randf()), form), from))
		_air_i = (_air_i + 1) % _air.instance_count


func _stain(tile: int, pos: Vector3, dir: Vector3, size: float, late: float) -> void:
	var y := WorldScript.height_at(pos)
	if y < -0.12:
		return   # im Bach wäscht es fort
	_floor.set_instance_transform(_floor_i % _floor.instance_count, Transform3D(Basis(dir * size,
			Vector3(_now + late, randf(), tile), dir.cross(Vector3.UP) * size * randf_range(0.8, 1.1)), Vector3(pos.x, y + 0.045, pos.z)))
	_floor_i += 1
	_floor_mat.set_shader_parameter("head", float(_floor_i))
