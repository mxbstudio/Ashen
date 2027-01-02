## Anzeige am Boden um den Helden. Bei Angriffen glimmt beim Ausholen das Wabenfeld an, das der Angriff trifft
## (combat.form_area, HexField), und entlädt sich beim Schlag (combat ruft strike()). Modifikatoren und Segen füllen
## einen Ring, der beim Auslösen aufplatzt.
extends MeshInstance3D

const RADIUS := 0.95
const WIDTH := 0.14
const SEGMENTS := 40

var _imesh := ImmediateMesh.new()
var _mat := StandardMaterial3D.new()
var _burst := 0.0          # Restzeit des Aufplatz-Effekts
var _burst_color := Color.WHITE
var bar: Node
var _field: HexField       # Feld, das gerade ausholt
var _cells_t := 0.0        # nur alle 0,1 s neu berechnen


func _ready() -> void:
	add_to_group("no_photo")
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
	if not SkillData.is_attack(id):
		_burst = 0.25
		_burst_color = SkillData.color(id)


## Der Schlag: das ausholende Feld entlädt sich; trifft er andere Waben (Echo, Rückschwung), entsteht ein neues.
func strike(id: String, area: Dictionary, clock: Dictionary) -> void:
	if not is_instance_valid(_field) or _field.cells != area["cells"]:
		_drop()
		_field = _make(id, area, clock)
	_field.set_clock(clock)
	_field.strike()
	_field = null
	_cells_t = 0.0


func _make(id: String, area: Dictionary, clock: Dictionary) -> HexField:
	return HexField.make(bar.player.get_parent(), area, clock, SkillData.color(id), AshFx.pale(id))


func _drop() -> void:
	if is_instance_valid(_field):
		_field.release()
	_field = null


func _process(delta: float) -> void:
	_imesh.clear_surfaces()
	var id: String = bar.slots[bar.index] if bar.running else ""
	if SkillData.is_attack(id) and not bar.waiting:
		_cells_t -= delta
		if _cells_t <= 0.0:
			_cells_t = 0.1
			var area: Dictionary = bar.player.combat.form_area(id)
			if not is_instance_valid(_field) or _field.cells != area["cells"]:
				_drop()
				if not area["cells"].is_empty():
					_field = _make(id, area, AshFx.clock(id, bar.player.combat.form(id), area))
		if is_instance_valid(_field):
			_field.charge(bar.fraction())
	else:
		_drop()
		if id != "":
			var col := SkillData.color(id)
			_arc(RADIUS, WIDTH * 0.5, 1.0, Color(col, 0.15))          # schwacher Vollkreis als Hintergrund
			_arc(RADIUS, WIDTH, bar.fraction(), Color(col, 0.85))     # gefüllter Anteil
	if _burst > 0.0:
		_burst -= delta
		var k := 1.0 - _burst / 0.25
		_arc(RADIUS + k * 0.9, WIDTH * (1.0 - k) + 0.03, 1.0, Color(_burst_color.lightened(0.4), 1.0 - k))


## Stufenaufstieg (16.12.): Welle aus ganz feinen weißen Wabenlinien vom Helden bis radius nach außen (Max).
func wave(radius: float, sweep: float) -> void:
	var c0 := Hex.center(global_position)
	var cells := Hex.centers_in(c0.x - radius, c0.z - radius, c0.x + radius, c0.z + radius).filter(func(c):
		return Vector2(c.x - c0.x, c.z - c0.z).length() <= radius and Hex.is_inside(c) == Hex.is_inside(c0))
	var area := {"cells": cells, "center": c0, "dir": Vector3.RIGHT, "rings": 0}
	var clock := HexField.clock("ring", area)
	clock["sweep"] = sweep
	HexField.make(bar.player.get_parent(), area, clock, Color.WHITE, 0.0).lines()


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
