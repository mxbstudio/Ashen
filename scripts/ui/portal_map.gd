## Die Portale im Menü am Dorffeuer (1.1.): je Dungeon (zones/dungeons.gd) ein Riss, der brennt, bis er geschlossen ist, dazu Etagen,
## Rastfeuer und wie oft seine Welle kommt. Von hier tritt der Held direkt an das tiefste Rastfeuer.
class_name PortalMap
extends VBoxContainer

const OFTEN := {4: "often", 2: "now and then", 1: "rarely"}
const DIM := Color(1, 1, 1, 0.55)

static var _seen_open := {}        # brannte beim letzten Blick noch: Dann erlischt der Riss hier vor den Augen

var close: Callable
var gruft: Gruft


func _ready() -> void:
	gruft = get_tree().get_first_node_in_group("gruft")
	add_theme_constant_override("separation", 14)
	add_child(UiStyle.section("The portals they come through"))
	for id in Dungeons.DEFS:
		_row(id)
	UiStyle.pass_touch(self)


func _row(id: String) -> void:
	var d: Dictionary = Dungeons.DEFS[id]
	var shut := Gruft.is_shut(id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	add_child(row)
	var rift := ColorRect.new()
	rift.custom_minimum_size = Vector2(92, 148)
	rift.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	rift.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/portal_zeichen.gdshader")
	m.set_shader_parameter("noise_tex", preload("res://shaders/smoke_noise.png"))
	m.set_shader_parameter("seed", fposmod(hash(id) * 0.00137, 1.0))
	m.set_shader_parameter("open", 0.0 if shut else 1.0)
	rift.material = m
	row.add_child(rift)
	if shut and _seen_open.get(id, false):
		m.set_shader_parameter("open", 1.0)
		var tw := rift.create_tween()
		tw.tween_interval(0.5)
		tw.tween_method(func(k: float) -> void: m.set_shader_parameter("open", k), 1.0, 0.0, 1.4).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(func() -> void: Sfx.play("toll", -8.0, 0.0))
	_seen_open[id] = not shut
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	row.add_child(col)
	_line(col, d["name"], 30, UiStyle.BONE if not shut else Color(0.62, 0.68, 0.7))
	if shut:
		_line(col, "The portal is shut. %s will never come again." % d["wave"], 22, Color(0.62, 0.68, 0.7))
		return
	var where := "Before the gate" if d["mark"] == "" else "At " + Unmaking.title(d["mark"])
	_line(col, "%s. Sends %s, %s." % [where, d["wave"], OFTEN[NightData.DEFS[id]["often"]]], 22, Color(0.86, 0.83, 0.77))
	col.add_child(Stairs.new(d["floors"], gruft.rest.get(id, 0)))
	if Dungeons.adrift(id):
		_line(col, "The dark has swallowed this place and feeds what comes out of it. A narrow ridge still leads there.", 20, DIM)
	if gruft.rest.has(id):
		var b := UiStyle.button("Step to the rest fire, floor %d" % gruft.rest[id], UiStyle.EMBER, 22, Vector2(0, 76))
		b.disabled = not gruft.open_now()
		b.pressed.connect(func() -> void:
			close.call()
			gruft.enter(id, gruft.rest[id]))
		col.add_child(b)


func _line(to: Control, t: String, px: int, col: Color) -> void:
	var l := UiStyle.label(t, px, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	to.add_child(l)


## Die Etagen als Stufen hinab zum Portal; das tiefste Rastfeuer glimmt.
class Stairs extends Control:
	var _n := 0
	var _rest := 0

	func _init(n: int, rest: int) -> void:
		_n = n
		_rest = rest
		custom_minimum_size = Vector2(0, 40)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var p := Vector2(2, 8)
		var line := PackedVector2Array([p])
		for i in _n:
			line.append(p + Vector2(40, 0))
			if i + 1 == _rest:
				for r in 6:
					draw_circle(p + Vector2(20, -2), 16.0 - r * 2.2, Color(1.0, 0.5, 0.18, 0.10), true, -1.0, true)
				draw_circle(p + Vector2(20, -3), 3.5, Color(1.0, 0.72, 0.4), true, -1.0, true)
			p += Vector2(40, 9)
			line.append(p)
		line.append(p + Vector2(34, 0))
		draw_polyline(line, Color(0.72, 0.69, 0.63, 0.7), 3.0, true)
		draw_line(p + Vector2(20, -3), p + Vector2(20, -24), Color(1.0, 0.45, 0.14), 4.0, true)   # unten das Portal
		draw_string(get_theme_default_font(), p + Vector2(48, 2), "%d floors" % _n, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.5))
