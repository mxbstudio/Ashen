## Wabenfeld eines Angriffs am Boden (22.12.): glimmt beim Ausholen an und entlädt sich beim Schlag in einer Front.
## `clock` ist die gemeinsame Uhr: wann die Front welche Stelle erreicht. Boden (waben.gdshader) und Effekte
## (ash_fx.gd) rechnen mit derselben, damit beides eine Bewegung ist.
class_name HexField
extends MeshInstance3D

const WorldScript := preload("res://scripts/world.gd")
const SWEEP := 0.2         # s – so lange läuft die Front über die Waben
const COOL := 0.95         # s – so lange verglühen sie
var cells: Array = []
var _mat: ShaderMaterial
var _t := -1.0             # s seit dem Schlag, < 0: holt aus
var _end := 0.0
var _fade := 0.0
var _gone := false         # abgelöst (Held oder Ziel hat sich bewegt): weich ausblenden


## Uhr eines Angriffs: Form f, Fläche aus combat.form_area. blade: Klinge, die sich um den Helden dreht.
static func clock(f: String, area: Dictionary, blade := false) -> Dictionary:
	var c := {"origin": area["center"], "dir": area["dir"], "angle": f in ["cone", "crescent", "wall"] or (blade and f == "ring"),
			"sweep": SWEEP, "hit": 0.0, "step": 0.0, "lo": 0.0, "hi": 1.0}
	match f:
		"far", "rain": c["hit"] = 0.35          # Salve fällt erst vom Himmel
		"chain":
			c["step"] = 0.12                       # springt von Ziel zu Ziel
			c["sweep"] = 0.0
		"roll": c["sweep"] = 0.2 * maxf(area["rings"] - 1, 1)
		"ripple": c["sweep"] = 0.34
	var lo := INF
	var hi := -INF
	for p: Vector3 in area["cells"]:
		var k := _key(c, p)
		lo = minf(lo, k)
		hi = maxf(hi, k)
	var pad := 0.4 if c["angle"] else Hex.height() * 0.5
	if f == "ring" and c["angle"]:
		c["lo"] = -PI
		c["hi"] = PI
	else:
		c["lo"] = lo - pad if c["angle"] else maxf(lo - pad, 0.0)
		c["hi"] = hi + pad
	return c


static func _key(c: Dictionary, p: Vector3) -> float:
	var off := Vector3(p.x - c["origin"].x, 0, p.z - c["origin"].z)
	return c["dir"].signed_angle_to(off, Vector3.UP) if c["angle"] else off.length()


## s nach dem Schlag, zu denen die Front bei p ist (i: Nummer der Wabe, für die Sprungkette).
static func arrive(c: Dictionary, p: Vector3, i := 0) -> float:
	return c["hit"] + c["step"] * i + c["sweep"] * clampf(inverse_lerp(c["lo"], c["hi"], _key(c, p)), 0.0, 1.0)


static func make(parent: Node, area: Dictionary, c: Dictionary, col: Color, pale: float) -> HexField:
	var h := HexField.new()
	h.cells = area["cells"]
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.mesh = _build(area["cells"], area.get("tiers", []), c["step"], col)
	h._mat = AshFx.material(preload("res://shaders/waben.gdshader"), -1)
	h.material_override = h._mat
	h._mat.set_shader_parameter("pale", pale)
	h.set_clock(c)
	parent.add_child(h)
	return h


func set_clock(c: Dictionary) -> void:
	_mat.set_shader_parameter("origin", Vector2(c["origin"].x, c["origin"].z))
	_mat.set_shader_parameter("dir", Vector2(c["dir"].x, c["dir"].z))
	_mat.set_shader_parameter("sweep_angle", c["angle"])
	for k in ["lo", "hi", "sweep", "hit"]:
		_mat.set_shader_parameter(k, c[k])
	_end = c["hit"] + c["sweep"] + c["step"] * cells.size() + COOL


func charge(f: float) -> void:
	_mat.set_shader_parameter("charge", f)


## Angriff eines Gegners: blutroter Umriss, sofort ganz da.
func set_foe() -> void:
	_mat.set_shader_parameter("foe", 1.0)


func strike() -> void:
	_t = 0.0
	_fade = 1.0
	_gone = false


func release() -> void:
	_gone = true


## Stufenaufstieg: nur feine weiße Linien.
func lines() -> void:
	add_to_group("no_photo")
	_mat.set_shader_parameter("lines", true)
	strike()


func _process(delta: float) -> void:
	if _t >= 0.0:
		_t += delta
		_mat.set_shader_parameter("t", _t)
		if _t > _end:
			queue_free()
	else:
		_fade = move_toward(_fade, 0.0 if _gone else 1.0, delta * 7.0)
		if _gone and _fade <= 0.0:
			queue_free()
	_mat.set_shader_parameter("fade", _fade)


## Ein Netz für alle Waben: sechs Dreiecke je Wabe, Kanten ohne Nachbarn sind Außenrand. Folgt der Bodenhöhe.
static func _build(list: Array, tiers: Array, step: float, col: Color) -> ArrayMesh:
	var tints := {}   # Wabe → Farbe
	for i in list.size():
		tints[Hex.key(list[i])] = SkillData.TIER_COLORS[tiers[i]] if i < tiers.size() else col
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in list.size():
		var c: Vector3 = list[i]
		var tint: Color = tints[Hex.key(c)]
		var pts := Hex.corners(c)
		var next := []   # Mitten der sechs Nachbarn
		for j in 6:
			var m: Vector2 = pts[j] + pts[(j + 1) % 6]
			next.append(Hex.key(Vector3(m.x - c.x, 0, m.y - c.z)))
		var mixed := range(6).map(func(j: int) -> Color:   # Ecken mischen die Farben der Nachbarn: weiche Übergänge
			return (tint + tints.get(next[j], tint) + tints.get(next[(j + 5) % 6], tint)) / 3.0)
		var mid := ground(Vector2(c.x, c.z))
		for j in 6:
			var a: Vector2 = pts[j]
			var b: Vector2 = pts[(j + 1) % 6]
			var rim := 0.0 if tints.has(next[j]) else 1.0
			for v in [[mid, Hex.height() * 0.5, tint], [ground(a), 0.0, mixed[j]], [ground(b), 0.0, mixed[(j + 1) % 6]]]:
				st.set_color(Color(v[2], step * i))
				st.set_uv(Vector2(v[1], rim))
				st.add_vertex(v[0])
	return st.commit()


static func ground(p: Vector2) -> Vector3:
	return Vector3(p.x, WorldScript.height_at(Vector3(p.x, 0, p.y)) + 0.05, p.y)
