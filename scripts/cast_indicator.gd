## Ring am Boden um den Hüter: füllt sich während des Ausholens (Cast).
## Ist er voll, wird der Skill ausgelöst – der Ring "platzt" dann sichtbar auf.
## 56. Chat (Reichweiten-Formen): Bei Angriffen leuchten statt des Rings die 2-m-Waben auf, die der Angriff trifft
## (combat.form_area), und füllen sich beim Ausholen; beim Auslösen blitzen sie hell auf.
## 16.12.: gewählte Formen zeigen je Wabe ihre Schadensfarbe (Gelb, Orange, Rot, Lila), die Grundform die Skill-Farbe.
extends MeshInstance3D

const WorldScript := preload("res://scripts/world.gd")
const RADIUS := 0.95
const WIDTH := 0.14
const SEGMENTS := 40

var _imesh := ImmediateMesh.new()
var _mat := StandardMaterial3D.new()
var _hex_mesh := ImmediateMesh.new()   # Waben: eigenes Netz mit Glut-Shader (hex_glow)
var _burst := 0.0          # Restzeit des Aufplatz-Effekts
var _burst_color := Color.WHITE
var bar: Node
var _area := {}            # Waben des Angriffs, der gerade ausholt (combat.form_area)
var _cells_t := 0.0        # nur alle 0,1 s neu berechnen
var _flash := {}           # zuletzt ausgelöster Angriff: Waben, Farben, Verzögerung je Wabe, Zeit seit dem Hieb
var _wave := {}            # Stufenaufstieg: Wabenwelle um den Helden (wie _flash)
const SWEEP := 0.16        # s – so lange läuft der Hieb über die Waben (wie slash_effect.SWEEP)
const FADE := 0.45         # s – so lange glühen sie nach


func _ready() -> void:
	mesh = _imesh
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.vertex_color_use_as_albedo = true
	material_override = _mat
	position.y = 0.04
	var hx := MeshInstance3D.new()
	hx.mesh = _hex_mesh
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/hex_glow.gdshader")
	sm.set_shader_parameter("noise_tex", preload("res://shaders/smoke_noise.png"))
	hx.material_override = sm
	add_child(hx)
	bar = get_parent().get_node("SkillBar")
	bar.skill_fired.connect(_on_fired)


func _on_fired(id: String, _slot: int) -> void:
	_burst = 0.25
	_burst_color = SkillData.color(id)
	_flash = {}
	if not SkillData.is_attack(id) or _area.get("cells", []).is_empty():
		return
	# Der Hieb deckt die Waben nacheinander auf: Fächer/Halbmond/Querriegel von einer Seite zur anderen,
	# alles andere von der Mitte nach außen.
	var f: String = bar.player.combat.form(id)
	var c0: Vector3 = _area["center"] if f == "far" else Hex.center(bar.player.global_position)
	var cells: Array = _area["cells"]
	var keys := cells.map(func(c):
		var off: Vector3 = c - c0
		off.y = 0.0
		return (_area["dir"].signed_angle_to(off, Vector3.UP) if f in ["cone", "crescent", "wall"] else off.length()))
	var lo: float = keys.min()
	var hi: float = keys.max()
	_flash = {"cells": cells, "tiers": _area.get("tiers", []), "col": _burst_color, "t": 0.0,
			"delay": keys.map(func(k): return SWEEP * (k - lo) / maxf(hi - lo, 0.01)), "end": SWEEP + FADE + 0.05}


func _process(delta: float) -> void:
	_imesh.clear_surfaces()
	_hex_mesh.clear_surfaces()
	var drew := false
	var id: String = bar.slots[bar.index] if bar.running else ""
	if SkillData.is_attack(id) and not bar.waiting:
		_cells_t -= delta
		if _cells_t <= 0.0:
			_cells_t = 0.1
			_area = bar.player.combat.form_area(id)
		# Ausholen: nur feine Umrisse, die mit dem Laden heller werden
		var cells: Array = _area.get("cells", [])
		for i in cells.size():
			var col := _color(i, _area.get("tiers", []), SkillData.color(id))
			_hex(cells[i], Color(col, 0.0), Color(col, 0.12 + 0.4 * bar.fraction()), 0.035)
		drew = not cells.is_empty()
	elif id != "":
		_area = {}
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
		drew = true
	for f in [_flash, _wave]:
		if not f.is_empty():
			_sweep(f, delta)
			drew = true
	if not _flash.is_empty() and _flash["t"] > _flash["end"]:
		_flash = {}
	if not _wave.is_empty() and _wave["t"] > _wave["end"]:
		_wave = {}
	visible = drew


## Stufenaufstieg (16.12.): Welle aus ganz feinen weißen Wabenlinien vom Helden bis radius nach außen (Max; eigene
## Welle, damit die Hiebe der Leiste sie nicht abschneiden).
func wave(radius: float, sweep: float) -> void:
	var c0 := Hex.center(global_position)
	var cells := Hex.centers_in(c0.x - radius, c0.z - radius, c0.x + radius, c0.z + radius).filter(func(c):
		return Vector2(c.x - c0.x, c.z - c0.z).length() <= radius and Hex.is_inside(c) == Hex.is_inside(c0))
	var delay := cells.map(func(c): return sweep * Vector2(c.x - c0.x, c.z - c0.z).length() / radius)
	_wave = {"cells": cells, "tiers": [], "col": Color.WHITE, "t": 0.0, "delay": delay, "end": sweep + FADE + 0.05,
			"lines": true}


## Hieb oder Welle: jede Wabe glüht kurz auf, wenn sie dran ist, und kühlt dann ab.
func _sweep(f: Dictionary, delta: float) -> void:
	f["t"] += delta
	for i in f["cells"].size():
		var t: float = f["t"] - f["delay"][i]
		if t < 0.0:
			continue
		var e := minf(t / 0.04, 1.0) * clampf(1.0 - (t - 0.04) / FADE, 0.0, 1.0)
		if f.has("lines"):
			_hex(f["cells"][i], Color(1, 1, 1, 0), Color(1, 1, 1, e), 0.025)
			continue
		var col := _color(i, f["tiers"], f["col"]).lightened(0.25)
		_hex(f["cells"][i], Color(col, 0.6 * e), Color(col.lightened(0.3), e), 0.06)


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


## Eine Wabe am Boden: Fläche (fill) und feiner Rand (edge), etwas kleiner als die echte Wabe, damit Fugen bleiben.
## Liegt auf der Bodenhöhe (Bachbett), leuchtet über hex_glow wie Glut.
func _hex(c: Vector3, fill: Color, edge: Color, w: float) -> void:
	var R := Hex.radius() * 0.93
	var y := WorldScript.height_at(c) + 0.05
	var mid := to_local(Vector3(c.x, y, c.z))
	var pts := []
	for p in Hex.corners(c, R):
		pts.append(to_local(Vector3(p.x, WorldScript.height_at(Vector3(p.x, 0, p.y)) + 0.05, p.y)))
	if fill.a > 0.0:
		_hex_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 6:   # zur Mitte dunkler: glüht vom Rand her wie eine Fuge im Boden
			for v in [mid, pts[i], pts[(i + 1) % 6]]:
				_hex_mesh.surface_set_color(Color(fill, fill.a * (0.25 if v == mid else 1.0)))
				_hex_mesh.surface_add_vertex(v)
		_hex_mesh.surface_end()
	_hex_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 7:
		var p: Vector3 = pts[i % 6]
		_hex_mesh.surface_set_color(edge)
		_hex_mesh.surface_add_vertex(p)
		_hex_mesh.surface_set_color(edge)
		_hex_mesh.surface_add_vertex(mid + (p - mid) * (1.0 - w / R))
	_hex_mesh.surface_end()
