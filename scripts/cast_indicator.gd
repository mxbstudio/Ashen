## Ring am Boden um den Hüter: füllt sich während des Ausholens (Cast).
## Ist er voll, wird der Skill ausgelöst – der Ring "platzt" dann sichtbar auf.
## 56. Chat (Reichweiten-Formen): Bei Angriffen leuchten statt des Rings die 2-m-Waben auf, die der Angriff trifft
## (combat.form_area), und füllen sich beim Ausholen; beim Auslösen blitzen sie hell auf.
## 16.12.: gewählte Formen zeigen je Wabe ihre Schadensfarbe (Gelb, Orange, Rot, Lila), die Grundform die Skill-Farbe.
extends MeshInstance3D

const RADIUS := 0.95
const WIDTH := 0.14
const SEGMENTS := 40

var _imesh := ImmediateMesh.new()
var _mat := StandardMaterial3D.new()
var _burst := 0.0          # Restzeit des Aufplatz-Effekts
var _burst_color := Color.WHITE
var bar: Node
var _cells: Array = []     # Waben des Angriffs, der gerade ausholt
var _cells_t := 0.0        # nur alle 0,1 s neu berechnen
var _tiers: Array = []     # Schadensfarbe je Wabe (leer = Grundform)
var _flash: Array = []     # Waben des zuletzt ausgelösten Angriffs (blitzen auf)
var _flash_tiers: Array = []


func _ready() -> void:
	mesh = _imesh
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.vertex_color_use_as_albedo = true
	material_override = _mat
	position.y = 0.04
	bar = get_parent().get_node("SkillBar")
	bar.skill_fired.connect(_on_fired)


func _on_fired(id: String, _slot: int) -> void:
	_burst = 0.25
	_burst_color = SkillData.color(id)
	_flash = _cells if SkillData.is_attack(id) else []
	_flash_tiers = _tiers
	_cells_t = 0.0


func _process(delta: float) -> void:
	_imesh.clear_surfaces()
	var drew := false
	var id: String = bar.slots[bar.index] if bar.running else ""
	if SkillData.is_attack(id) and not bar.waiting:
		_cells_t -= delta
		if _cells_t <= 0.0:
			_cells_t = 0.1
			var area: Dictionary = bar.player.combat.form_area(id)
			_cells = area["cells"]
			_tiers = area.get("tiers", [])
		for i in _cells.size():
			var col := _color(i, _tiers, SkillData.color(id))
			_hex(_cells[i], Color(col, 0.08 + 0.3 * bar.fraction()), Color(col, 0.75))
		drew = not _cells.is_empty()
	elif id != "":
		_cells = []
		_tiers = []
		var col := SkillData.color(id)
		# schwacher Vollkreis als Hintergrund
		_arc(RADIUS, WIDTH * 0.5, 1.0, Color(col, 0.15))
		# gefüllter Anteil
		_arc(RADIUS, WIDTH, bar.fraction(), Color(col, 0.85))
		drew = true
	if _burst > 0.0:
		_burst -= delta
		var k := 1.0 - _burst / 0.25
		if _flash.is_empty():
			_arc(RADIUS + k * 0.9, WIDTH * (1.0 - k) + 0.03, 1.0, Color(_burst_color.lightened(0.4), 1.0 - k))
		for i in _flash.size():
			var col := _color(i, _flash_tiers, _burst_color).lightened(0.4)
			_hex(_flash[i], Color(col, 0.6 * (1.0 - k)), Color(col, 1.0 - k))
		drew = true
	visible = drew


func _color(i: int, tiers: Array, fallback: Color) -> Color:
	return SkillData.TIER_COLORS[tiers[i]] if i < tiers.size() else fallback


## Zeichnet einen Ringbogen (Anteil 0..1 eines Vollkreises), beginnend oben.
func _arc(r: float, w: float, frac: float, col: Color) -> void:
	if frac <= 0.0:
		return
	var n := maxi(2, int(SEGMENTS * frac))
	_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n + 1:
		var a := PI + TAU * frac * float(i) / float(n)
		var dir := Vector3(sin(a), 0, cos(a))
		_imesh.surface_set_color(col)
		_imesh.surface_add_vertex(dir * (r - w / 2.0))
		_imesh.surface_set_color(col)
		_imesh.surface_add_vertex(dir * (r + w / 2.0))
	_imesh.surface_end()


## Eine Wabe am Boden: Fläche (fill) und Rand (edge), etwas kleiner als die echte Wabe, damit Fugen bleiben.
func _hex(c: Vector3, fill: Color, edge: Color) -> void:
	var R := Hex.radius()
	var mid := to_local(Vector3(c.x, 0.06, c.z))
	var pts := []
	for p in Hex.corners(c, R * 0.9):
		pts.append(to_local(Vector3(p.x, 0.06, p.y)))
	_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		for v in [mid, pts[i], pts[(i + 1) % 6]]:
			_imesh.surface_set_color(fill)
			_imesh.surface_add_vertex(v)
	_imesh.surface_end()
	_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 7:
		var p: Vector3 = pts[i % 6]
		_imesh.surface_set_color(edge)
		_imesh.surface_add_vertex(p)
		_imesh.surface_set_color(edge)
		_imesh.surface_add_vertex(mid + (p - mid) * 0.88)
	_imesh.surface_end()
