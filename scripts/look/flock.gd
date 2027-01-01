## Ein Schwarm Krähen in einem Zeichenaufruf (1.1.). Jede fliegt für sich auf ihr Ziel zu: Kreise am Himmel (wheel) oder die Punkte
## einer Gestalt (shape, folgt dem Knoten anchor). burst() sprengt sie auseinander, scatter() lässt sie für immer davonfliegen.
## Genutzt von zones/monsterwelt.gd und enemies/rook_mother.gd.
class_name Flock
extends Node3D

static var _bird: ArrayMesh

var anchor: Node3D                 # seine Lage trägt die Gestalt
var pull := 26.0                   # wie hart sie ihr Ziel halten
var hot := 0.0                     # glüht auf (Treffer)
var _n := 0
var _mm := MultiMesh.new()
var _at := PackedVector3Array()
var _v := PackedVector3Array()
var _goal := PackedVector3Array()
var _seed := PackedFloat32Array()
var _ring := Vector3.ZERO          # Kreisen: Halbmesser x, Höhe y; 0 = Gestalt
var _loose := 0.0                  # s, in denen jede frei fliegt
var _gone := -1.0
var _t := 0.0
var _buf := PackedFloat32Array()


func _init(n: int) -> void:
	_n = Config.eco(n, n * 2 / 3)
	top_level = true
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = _make_bird()
	_mm.instance_count = _n
	_buf.resize(_n * 16)
	for a in [_at, _v, _goal]:
		a.resize(_n)
	for i in _n:
		_seed.append(randf())


func _ready() -> void:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/kraehen.gdshader")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-60, -3, -60), Vector3(120, 40, 120))
	add_child(mi)


func wheel(at: Vector3, r: float) -> void:
	_ring = Vector3(r, at.y, 0)
	pull = 4.0


func shape(points: PackedVector3Array) -> void:
	for i in _n:
		_goal[i] = points[i % points.size()]


func burst(from: Vector3, secs: float) -> void:
	_loose = secs
	var c := from - global_position
	for i in _n:
		var d := (_at[i] - c).normalized() + Vector3(randf_range(-0.7, 0.7), randf_range(0.0, 0.8), randf_range(-0.7, 0.7))
		_v[i] = d * randf_range(6.0, 13.0)


func scatter() -> void:
	_gone = 0.0


func _aim(i: int) -> Vector3:
	var s := _seed[i]
	if _ring.x > 0.0:
		var a := _t * (0.35 + 0.25 * s) + TAU * fposmod(s * 13.7, 1.0)
		return Vector3(cos(a) * _ring.x * (0.55 + 0.6 * s), _ring.y + 2.2 * sin(a * 2.0 + s * 9.0), sin(a) * _ring.x * (0.55 + 0.6 * s))
	var p := _goal[i] + Vector3(sin(_t * 2.1 + s * 40.0), sin(_t * 2.7 + s * 70.0), cos(_t * 1.9 + s * 55.0)) * 0.07
	return anchor.global_transform * p - global_position


func _process(delta: float) -> void:
	if _t == 0.0:                  # erst jetzt steht fest, wohin sie gehören
		global_transform = Transform3D(Basis(), get_parent().global_position)
		for i in _n:
			_at[i] = _aim(i)
	delta = minf(delta, 0.05)
	_t += delta
	_loose -= delta
	if _gone >= 0.0:
		_gone += delta
		if _gone > 3.5:
			queue_free()
			return
	var calm := 1.0 if _ring.x > 0.0 else 0.0
	for i in _n:
		var s := _seed[i]
		var to := Vector3.ZERO if _gone >= 0.0 else _aim(i) - _at[i]
		if _gone >= 0.0:
			_v[i] += (Vector3(_at[i].x, 3.0, _at[i].z).normalized() * 30.0 - _v[i]) * delta * (0.6 + s)
		elif _loose > 0.0:
			_v[i] += (Vector3(-_at[i].z, 0.0, _at[i].x).normalized() * 7.0 + Vector3(0, 2.6 + 2.0 * s - _at[i].y, 0) - _v[i]) * delta * 2.2
		else:
			var w := pull * (0.7 + 0.6 * s)
			_v[i] += (to * w - _v[i] * 2.0 * sqrt(w) * 0.85) * delta
		_at[i] += _v[i] * delta
		_at[i].y = maxf(_at[i].y, 0.15)
		var fast := clampf(_v[i].length() / 3.0, 0.0, 1.0)
		var h: Vector3 = _v[i]
		if fast < 0.35 and is_instance_valid(anchor):     # sitzt in der Gestalt: Flügel nach außen und unten, wie Gefieder
			var out := anchor.global_basis * Vector3(_goal[i].x, -1.4 - s, _goal[i].z)
			h = out.lerp(_v[i], fast)
		var z := h.normalized() if h.length() > 0.01 else Vector3.FORWARD
		var x := Vector3.UP.cross(z)
		x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
		var y := z.cross(x)
		var k := 0.85 + 0.45 * s
		if _gone > 2.0:
			k *= 1.0 - (_gone - 2.0) / 1.5
		var o := i * 16
		_buf[o] = x.x * k
		_buf[o + 1] = y.x * k
		_buf[o + 2] = z.x * k
		_buf[o + 3] = _at[i].x
		_buf[o + 4] = x.y * k
		_buf[o + 5] = y.y * k
		_buf[o + 6] = z.y * k
		_buf[o + 7] = _at[i].y
		_buf[o + 8] = x.z * k
		_buf[o + 9] = y.z * k
		_buf[o + 10] = z.z * k
		_buf[o + 11] = _at[i].z
		_buf[o + 12] = s
		_buf[o + 13] = 15.0 - 5.0 * calm + 5.0 * s
		_buf[o + 14] = (1.0 - fast) * 0.75 * (1.0 - calm)
		_buf[o + 15] = hot * (0.5 + 0.5 * s)
	_mm.buffer = _buf
	hot = maxf(hot - delta * 8.0, 0.0)


## Schnabel nach +z, Spannweite etwa 1 m. UV.x = wie weit außen am Flügel.
static func _make_bird() -> ArrayMesh:
	if _bird:
		return _bird
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(pts: Array, ks: Array) -> void:
		for j in 3:
			st.set_uv(Vector2(ks[j], 0))
			st.add_vertex(pts[j])
	var beak := Vector3(0, 0.01, 0.34)
	var tail := Vector3(0, 0.0, -0.2)
	for s in [-1.0, 1.0]:
		tri.call([beak, Vector3(0.07 * s, 0.0, 0.1), Vector3(0, 0.08, 0.08)], [0, 0, 0])
		tri.call([Vector3(0, 0.08, 0.08), Vector3(0.07 * s, 0.0, 0.1), tail], [0, 0, 0])
		tri.call([tail, Vector3(0.1 * s, 0.0, -0.4), Vector3(0, 0.0, -0.36)], [0, 0, 0])
		var a := Vector3(0.04 * s, 0.03, 0.15)
		var b := Vector3(0.04 * s, 0.03, -0.12)
		var c := Vector3(0.3 * s, 0.03, 0.2)
		var d := Vector3(0.3 * s, 0.03, -0.1)
		tri.call([a, c, b], [0.0, 0.5, 0.0])
		tri.call([b, c, d], [0.0, 0.5, 0.5])
		tri.call([c, Vector3(0.58 * s, 0.03, 0.02), d], [0.5, 1.0, 0.5])     # Handschwingen: drei Finger
		tri.call([c, Vector3(0.52 * s, 0.03, -0.1), d], [0.5, 0.95, 0.5])
		tri.call([c, Vector3(0.42 * s, 0.03, -0.18), d], [0.5, 0.8, 0.5])
	_bird = st.commit()
	return _bird
