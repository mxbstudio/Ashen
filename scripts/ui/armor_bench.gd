## Werkbank in der Schmiede (Max, 30.12.): links bzw. oben der Held mit seinen vier Rüstungsteilen, rechts bzw. unten die
## Bank mit den Stoffen. Futter und Schale wählen, dann in drei Handgriffen selbst machen: Futter nähen, Schale formen
## (Leder härten, Ringe knüpfen, Lamellen schnüren, Platte schmieden), am Körper festmachen. Nichts misslingt, die
## Handarbeit bestimmt nur die Güte; bezahlt wird erst beim Festmachen. „Let the smith do it“ überspringt die Handgriffe.
## Bilder: assets/ui/werkbank/ (tools/figur/ruestung/). Alle Maße in Entwurfs-Einheiten, U = Bildschirm-Einheiten je Einheit.
class_name ArmorBench
extends Control

const U := 1.75
const DIR := "res://assets/ui/werkbank/%s.webp"
const PIECE := Vector2(560, 640)          # Bildgröße der Werkstücke
## Lage der angelegten Teile auf dem Heldenbild (700 × 1330)
const LAYER := {
	"chest_lining": Rect2(197, 285, 300, 394), "chest_leather": Rect2(166, 283, 351, 529), "chest_mail": Rect2(165, 278, 352, 528),
	"chest_lamellar": Rect2(166, 279, 351, 533), "chest_plate": Rect2(166, 278, 351, 534),
	"shoulders_lining": Rect2(45, 210, 550, 231), "shoulders_leather": Rect2(42, 208, 557, 238), "shoulders_mail": Rect2(41, 208, 558, 238),
	"shoulders_lamellar": Rect2(29, 216, 582, 244), "shoulders_plate": Rect2(42, 208, 557, 237),
	"bracer_lining": Rect2(25, 442, 117, 197), "bracer_leather": Rect2(22, 440, 125, 204), "bracer_mail": Rect2(25, 438, 123, 204),
	"bracer_lamellar": Rect2(19, 435, 132, 215), "bracer_plate": Rect2(25, 435, 126, 207),
	"boots_lining": Rect2(172, 1063, 385, 253), "boots_leather": Rect2(169, 1063, 379, 245), "boots_mail": Rect2(172, 1063, 376, 245),
	"boots_lamellar": Rect2(167, 1002, 381, 306), "boots_plate": Rect2(169, 1002, 384, 311),
}
const ORDER := ["boots", "chest", "shoulders", "bracer"]        # so liegen sie übereinander
const PIN := {"chest": Vector2(338, 470), "shoulders": Vector2(540, 330), "bracer": Vector2(86, 560), "boots": Vector2(352, 1215)}
## Umriss der Werkstücke: [Höhe 0–1, halbe Breite] und Gesamthöhe, damit Nähte und Hammerschläge auf ihnen liegen
const WIDTH := {
	"chest": [[0.0, 0.2], [0.12, 0.215], [0.25, 0.19], [0.42, 0.235], [0.72, 0.205], [1.0, 0.235]],
	"shoulders": [[0.0, 0.16], [0.35, 0.215], [0.7, 0.235], [1.0, 0.225]],
	"bracer": [[0.0, 0.185], [0.5, 0.165], [1.0, 0.135]],
	"boots": [[0.0, 0.175], [0.55, 0.135], [0.75, 0.15], [1.0, 0.2]],
}
const HEIGHT := {"chest": 0.56, "shoulders": 0.36, "bracer": 0.46, "boots": 0.52}
const STEPS := {
	"sew": ["Sew the lining", "Follow the chalk lines"],
	"leather": ["Harden the leather", "Hold it in the heat, let go when it draws tight"],
	"mail": ["Weave the mail", "Drag along the rings to close them"],
	"lamellar": ["Lace the plates", "Pull the thong through every hole"],
	"plate": ["Forge the plate", "Strike when the ring meets the mark"],
	"fasten": ["Fasten it on", "Drag the piece onto the body"],
}
const PRAISE := ["It holds. Work it again any time, the material stays yours.", "10 % stronger.", "20 % stronger."]
const EMBER := Color(1.0, 0.54, 0.23)
const CHALK := Color(1.0, 0.91, 0.78)
const THREAD := Color(0.8, 0.71, 0.54)
const GLOW := Color(1.0, 0.75, 0.47)
const THONG := [Color(0.63, 0.33, 0.17), Color(0.48, 0.24, 0.13)]
const SEAMS := [2.0 / 9.0, 4.0 / 9.0, 7.0 / 9.0]
const BLOWS := [Vector2(0.3, 0.3), Vector2(0.7, 0.62), Vector2(0.32, 0.7), Vector2(0.7, 0.32), Vector2(0.5, 0.5)]
const RING := 46.0                        # Radius eines Kettenrings

var hero: Node3D
var fort: Node3D
var zone := "chest"
var pick := {"lin": "stoff", "sh": "leather"}

var _hero: Control                        # linke/obere Hälfte: Bild des Helden
var _fig: Control
var _layers := {}
var _pins: Control
var _flash: TextureRect
var _view: Tween
var _stats: VBoxContainer
var _leave: Button
var _bench: Control                       # rechte/untere Hälfte
var _menu: VBoxContainer
var _hint: VBoxContainer
var _bars: Control                        # Strichlein unten: welcher Handgriff
var _res: VBoxContainer
var _cv: Control                          # Werkstück, darüber Glut und Zeiger
var _hot: Control
var _top: Control
var _ghost: TextureRect
var _img := {}
var _soft: GradientTexture2D

var job := {}                             # laufende Arbeit: zone, lin, sh, steps, i, k, scores, on; leer = Auswahl
var _s := {}                              # Zustand des Handgriffs
var _t := 0.0
var _done := false
var _down := false
var _at := Vector2.ZERO
var _parts := []
var _shake := 0.0
var _scale := 1.0
var _off := Vector2.ZERO


static func open(from: Control, player: Node3D, fortress: Node3D) -> ArmorBench:
	var b := ArmorBench.new()
	b.hero = player
	b.fort = fortress
	from.get_parent().add_child(b)
	return b


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("touch_blockers")
	get_tree().paused = true
	get_viewport().disable_3d = true          # die Welt ist verdeckt: spart Akku und Bildrate
	var empty := ORDER.filter(func(z): return not hero.armor.has(z))
	zone = "chest" if "chest" in empty or empty.is_empty() else empty[0]
	if fort.crafting.wish.has("zone"):
		zone = fort.crafting.wish["zone"]
		pick = {"lin": fort.crafting.wish["lin"], "sh": fort.crafting.wish["sh"]}
	else:
		_sync()
	_soft = GradientTexture2D.new()
	_soft.fill = GradientTexture2D.FILL_RADIAL
	_soft.fill_from = Vector2(0.5, 0.5)
	_soft.fill_to = Vector2(1.0, 0.5)
	_soft.gradient = Gradient.new()
	_soft.gradient.set_color(0, Color.WHITE)
	_soft.gradient.set_color(1, Color(1, 1, 1, 0))
	_build_hero()
	_build_bench()
	resized.connect(_layout)
	_layout()
	_refresh()


func close() -> void:
	get_viewport().disable_3d = false
	get_tree().paused = false
	queue_free()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		_on_leave()
		get_viewport().set_input_as_handled()


## Knopf oben rechts: aus einem Handgriff zurück zur Auswahl (kostet nichts), aus der Auswahl zurück ins Dorf.
func _on_leave() -> void:
	if job.is_empty():
		close()
	else:
		_end_job()


# --- Aufbau -------------------------------------------------------------------------------------------

func _tex(n: String) -> Texture2D:
	if not _img.has(n):
		_img[n] = load(DIR % n)
	return _img[n]


func _full(c: Control, parent: Control, passive := true) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if passive:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


func _build_hero() -> void:
	_hero = Control.new()
	_hero.clip_contents = true
	add_child(_hero)
	_hero.gui_input.connect(_hero_input)
	_hero.draw.connect(func() -> void:
		var s := _hero.size
		_hero.draw_rect(Rect2(Vector2.ZERO, s), Color(0.039, 0.035, 0.043))
		var r := Vector2(s.x * 0.7, s.y * 0.75)
		_hero.draw_texture_rect(_soft, Rect2(s * Vector2(0.28, 0.25) - r, r * 2.0), false, Color(0.13, 0.14, 0.19))
		_hero.draw_texture_rect(_soft, Rect2(s * Vector2(0.74, 0.6) - r * 0.85, r * 1.7), false, Color(0.32, 0.12, 0.04)))
	_fig = Control.new()
	_fig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero.add_child(_fig)
	_picture(_fig, "hero", Rect2(0, 0, 700, 1330))
	for z in ORDER:
		for m in ["lining"] + ArmorData.SHELLS.keys():
			var n: String = z + "_" + m
			_layers[n] = _picture(_fig, n, LAYER[n])
			_layers[n].modulate.a = 0.0
	_flash = TextureRect.new()
	_flash.texture = _soft
	_flash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.modulate = Color(1.0, 0.55, 0.2, 0.0)
	_flash.material = UiStyle._add_mat()
	_fig.add_child(_flash)
	_pins = Control.new()
	_full(_pins, _hero)
	_pins.draw.connect(_draw_pins)
	var title := UiStyle.label("Armor bench", 44, Color(0.94, 0.89, 0.8))
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hero.add_child(title)
	title.name = "Title"
	_stats = VBoxContainer.new()
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats.add_theme_constant_override("separation", 2)
	_hero.add_child(_stats)
	_leave = UiStyle.button("Done", UiStyle.EMBER, 26, Vector2(140, 72))
	_leave.pressed.connect(_on_leave)
	_hero.add_child(_leave)


func _picture(parent: Control, n: String, r: Rect2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = _tex(n)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.position = r.position
	t.size = r.size
	parent.add_child(t)
	return t


func _build_bench() -> void:
	_bench = Control.new()
	_bench.clip_contents = true
	add_child(_bench)
	var wood := TextureRect.new()
	wood.texture = _tex("bench")
	wood.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wood.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_full(wood, _bench)
	var veil := TextureRect.new()      # zum Rand hin dunkel
	veil.texture = _soft.duplicate()
	veil.texture.gradient = Gradient.new()
	veil.texture.gradient.set_color(0, Color(0, 0, 0, 0))
	veil.texture.gradient.set_color(1, Color(0, 0, 0, 0.8))
	veil.texture.fill_to = Vector2(1.1, 0.5)
	veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_full(veil, _bench)
	_cv = _full(Control.new(), _bench, false)
	_cv.gui_input.connect(_cv_input)
	_cv.draw.connect(_draw_work)
	_hot = _full(Control.new(), _cv)
	_hot.material = ShaderMaterial.new()
	_hot.material.shader = preload("res://shaders/werkbank_glut.gdshader")
	_hot.draw.connect(_draw_hot)
	_top = _full(Control.new(), _cv)
	_top.draw.connect(_draw_top)
	for c in [_cv, _hot, _top]:
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_hint = VBoxContainer.new()
	_hint.add_theme_constant_override("separation", -4)
	_full(_hint, _bench)
	_hint.offset_top = 14
	_bars = _full(Control.new(), _bench)
	_bars.draw.connect(func() -> void:
		for i in job["steps"].size():
			_bars.draw_rect(Rect2(_bars.size.x / 2.0 + (i - job["steps"].size() / 2.0) * 72.0 + 6.0, _bars.size.y - 20.0, 60.0, 5.0),
					EMBER if i < job["i"] else Color(1.0, 0.85, 0.66) if i == job["i"] else Color(1, 1, 1, 0.2)))
	var dark := ColorRect.new()
	dark.color = Color(0.043, 0.035, 0.031, 0.86)
	_full(dark, _bench, false)
	dark.name = "Dark"
	_menu = VBoxContainer.new()
	_full(_menu, dark)
	_menu.add_theme_constant_override("separation", 12)
	_res = VBoxContainer.new()
	_full(_res, dark)
	_res.alignment = BoxContainer.ALIGNMENT_CENTER
	_res.add_theme_constant_override("separation", 18)
	for c: Control in [_menu, _res]:
		c.offset_left = 24
		c.offset_right = -24
		c.offset_top = 18
		c.offset_bottom = -22
	_ghost = TextureRect.new()
	_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.size = PIECE * 0.46
	_ghost.visible = false
	add_child(_ghost)


## Hochformat: Held oben, Bank unten. Querformat: nebeneinander.
func _layout() -> void:
	var wide := size.x > size.y
	var top := UiStyle.safe_top(get_viewport())
	if wide:
		var w := maxf(700.0, size.x * 0.46)
		_hero.size = Vector2(size.x - w, size.y)
		_bench.position = Vector2(size.x - w, 0)
		_bench.size = Vector2(w, size.y)
	else:
		var h := maxf(590.0, size.y * 0.49)
		_hero.size = Vector2(size.x, size.y - h)
		_bench.position = Vector2(0, size.y - h)
		_bench.size = Vector2(size.x, h)
	var m := 42.0 if wide else 26.0
	(_hero.get_node("Title") as Control).position = Vector2(m, m * 0.6 + top)
	_stats.position = Vector2(m, m * 0.6 + top + 70)
	_stats.size.x = _hero.size.x * 0.4
	_leave.position = Vector2(_hero.size.x - m - 140, m * 0.6 + top)
	_look(false)
	_fit()


## Ausschnitt auf den Helden: ganze Figur, beim Arbeiten nah am Teil.
func _look(smooth := true) -> void:
	var r := _hero.size
	var s := minf(r.y / 1330.0, r.x / 560.0)
	var c := Vector2(350.0 - (r.x * 0.17 / s if r.x < r.y * 1.2 else 0.0), 665.0)
	if not job.is_empty():
		var b: Rect2 = LAYER[job["zone"] + "_lining"]
		s = minf(minf(r.y * 0.72 / b.size.y, r.x * 0.8 / b.size.x), 1.15 * U)
		c = b.get_center() - Vector2(0, 60 if job["zone"] == "boots" else 0)
	if _view:
		_view.kill()
	if not smooth:
		_fig.scale = Vector2.ONE * s
		_fig.position = r / 2.0 - c * s
		return
	_view = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_view.tween_property(_fig, "scale", Vector2.ONE * s, 0.7)
	_view.tween_property(_fig, "position", r / 2.0 - c * s, 0.7)


# --- Der Held ------------------------------------------------------------------------------------------

func _pin_at(z: String) -> Vector2:
	return _fig.position + PIN[z] * _fig.scale


func _draw_pins() -> void:
	for z in PIN:
		if not job.is_empty() and (z != job["zone"] or job["k"] != "fasten" or _done):
			continue
		var on: bool = z == zone
		var r := 22.0 * (1.0 + (0.35 + 0.35 * sin(_t * 6.0) if not job.is_empty() else 0.0))
		var p := _pin_at(z)
		if on:
			_pins.draw_texture_rect(_soft, Rect2(p - Vector2.ONE * r * 2.6, Vector2.ONE * r * 5.2), false, Color(1.0, 0.42, 0.1, 0.6))
		_pins.draw_circle(p, r, Color(1.0, 0.48, 0.15) if on else Color(0, 0, 0, 0.5), true, -1.0, true)
		_pins.draw_arc(p, r, 0, TAU, 32, Color(1.0, 0.84, 0.63) if on else Color(0.85, 0.78, 0.65), 4.0, true)


func _hero_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var best := ""
	for z in PIN:
		if e.position.distance_to(_pin_at(z)) < 90.0 and (best == "" or e.position.distance_to(_pin_at(z)) < e.position.distance_to(_pin_at(best))):
			best = z
	if best == "":
		return
	if job.is_empty():
		zone = best
		_sync()
		Sfx.play("pick", -6.0)
		_refresh()
	elif best == job["zone"]:
		_attach()


func _sync() -> void:
	if hero.armor.has(zone):
		pick = {"lin": hero.armor[zone]["lin"], "sh": hero.armor[zone]["sh"]}


## Welche Teile der Held im Bild trägt.
func _dress() -> void:
	for z in ORDER:
		var on: String = hero.armor[z]["sh"] if hero.armor.has(z) else ""
		if job.get("zone") == z:
			on = job["on"]
		for m in ["lining"] + ArmorData.SHELLS.keys():
			var l: TextureRect = _layers[z + "_" + m]
			var a := float(m == on)
			if l.modulate.a != a:
				create_tween().tween_property(l, "modulate:a", a, 0.35)


func _flare(z: String) -> void:
	var b: Rect2 = LAYER[z + "_lining"]
	var d := maxf(b.size.x, b.size.y) * 1.5
	_flash.size = Vector2.ONE * d
	_flash.position = b.get_center() - _flash.size / 2.0
	_flash.pivot_offset = _flash.size / 2.0
	_flash.scale = Vector2.ONE * 0.5
	_flash.modulate.a = 0.95
	var tw := create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_flash, "scale", Vector2.ONE * 1.25, 0.75)
	tw.tween_property(_flash, "modulate:a", 0.0, 0.75)


# --- Auswahl -------------------------------------------------------------------------------------------

func _want() -> Dictionary:
	return {"zone": zone, "lin": pick["lin"], "sh": pick["sh"]}


func _pct(v: float) -> String:
	return ("−" if v < -0.004 else "+") + "%d %%" % absi(roundi(v * 100))


func _refresh() -> void:
	var worn: Dictionary = hero.armor.get(zone, {})
	var same: bool = worn.get("lin") == pick["lin"] and worn.get("sh") == pick["sh"]
	var next: Dictionary = hero.armor.duplicate()
	next[zone] = {"lin": pick["lin"], "sh": pick["sh"], "q": worn["q"] if same else 0}
	_show_stats(hero.armor_sum, ArmorData.sum(next))
	for c in _menu.get_children():
		c.queue_free()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head.add_child(_line(ArmorData.ZONES[zone]["name"], 36, UiStyle.BONE))
	if not worn.is_empty():
		head.add_child(_line(ArmorData.QUALITY[worn["q"]], 25, EMBER))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	for g in ["stoff", "haeute", "leder", "eisen", "holzkohle"]:
		head.add_child(_chip(g, str(int(fort.amount(g)))))
	_menu.add_child(head)
	var lin := HBoxContainer.new()
	for k in ArmorData.LININGS:
		lin.add_child(_card(ArmorData.LININGS[k], pick["lin"] == k, "", func() -> void: pick["lin"] = k))
	_menu.add_child(lin)
	var sh := HBoxContainer.new()
	for k in ArmorData.SHELLS:
		sh.add_child(_card(ArmorData.SHELLS[k], pick["sh"] == k, _piece_name(zone, k), func() -> void: pick["sh"] = k))
	if size.x > size.y:
		sh.custom_minimum_size.y = 520
	else:
		sh.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_menu.add_child(sh)
	for r: HBoxContainer in [lin, sh]:
		r.add_theme_constant_override("separation", 10)
	var d: Dictionary = ArmorData.SHELLS[pick["sh"]]
	_menu.add_child(_line(d["text"], 23, Color(0.86, 0.8, 0.71), true))
	_menu.add_child(_line("Worn on half the body: " + d["trait"].left(1).to_lower() + d["trait"].substr(1) + ".", 23, EMBER, true))
	_menu.add_child(_actions(worn, same))
	_show_dark(_menu)
	_leave.text = "Done"
	_dress()


func _show_dark(what: Control) -> void:
	var dark := _bench.get_node("Dark") as Control
	dark.visible = what != null
	_menu.visible = what == _menu
	_res.visible = what == _res
	for c: Control in [_cv, _hint, _bars]:
		c.visible = what == null
	_stats.visible = job.is_empty()


func _show_stats(a: Dictionary, b: Dictionary) -> void:
	for c in _stats.get_children():
		c.queue_free()
	var row := func(text: String, now: float, then: float, fmt: Callable, big := 0) -> void:
		var h := HBoxContainer.new()
		h.add_child(_line(fmt.call(now) + text, 28 + big, UiStyle.BONE if big else Color(0.77, 0.71, 0.61)))
		if absf(then - now) > 0.004:
			h.add_child(_line("→ " + fmt.call(then), 26, EMBER))
		_stats.add_child(h)
	row.call(" health", roundf(a["hp"]), roundf(b["hp"]), func(v): return "+%d" % int(v), 14)
	row.call(" speed", a["speed"], b["speed"], _pct)
	if a["heal"] > 0.0 or b["heal"] > 0.0:
		row.call(" ember healing", a["heal"], b["heal"], _pct)
	for t in b["traits"]:
		_stats.add_child(_line(ArmorData.SHELLS[t]["trait"], 25, Color(0.77, 0.71, 0.61) if t in a["traits"] else EMBER, true))


func _line(text: String, font_size: int, col: Color, wrap := false) -> Label:
	var l := UiStyle.label(text, font_size, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if not wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


func _chip(g: String, text: String, col := UiStyle.BONE) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 4)
	var i := TextureRect.new()
	i.texture = load("res://assets/ui/waren/%s.svg" % g)
	i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	i.custom_minimum_size = Vector2(32, 32)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(i)
	h.add_child(_line(text, 27, col))
	return h


## Karte für Futter oder Schale; mit Bild füllt sie die Höhe.
func _card(d: Dictionary, on: bool, pic: String, choose: Callable) -> Button:
	var b := UiStyle.button("", UiStyle.BONE, 20, Vector2(0, 88), on)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
	var v := _full(VBoxContainer.new(), b) as VBoxContainer
	v.add_theme_constant_override("separation", -4)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.offset_bottom = -8
	if pic != "":
		b.custom_minimum_size.y = 170
		var t := TextureRect.new()
		t.texture = _tex(pic)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		t.size_flags_vertical = Control.SIZE_EXPAND_FILL
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(t)
	v.add_child(UiStyle.label(d["name"], 27, Color(1.0, 0.82, 0.63) if on else UiStyle.BONE))
	v.add_child(UiStyle.label(d["short"], 22, Color(0.77, 0.71, 0.61)))
	b.pressed.connect(func() -> void:
		choose.call()
		Sfx.play("pick", -6.0)
		_refresh())
	return b


## Unten: selbst machen (mit Preis), daneben der Schmied; fehlt Material: vormerken.
func _actions(worn: Dictionary, same: bool) -> HBoxContainer:
	var cr: Crafting = fort.crafting
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var cost := cr.armor_missing(_want())
	var ok := cr.can_make(_want())
	var saved: bool = cr.wish == _want()
	var siege: bool = get_tree().get_first_node_in_group("siege").active
	var text: String = "Work it again" if same else "Rework" if not worn.is_empty() else "Make it"
	if siege:
		text = "Not while the gate is under siege"
	elif not ok:
		text = "Being saved for you" if saved else "Save up for it"
	var go := UiStyle.button("", UiStyle.EMBER, 30, Vector2(0, 92), ok)
	go.disabled = siege
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.size_flags_stretch_ratio = 1.5
	var h := _full(HBoxContainer.new(), go) as HBoxContainer
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	h.add_child(_line(text, 26 if siege or not ok else 31, UiStyle.BONE))
	for g in cost:
		h.add_child(_chip(g, "+%d" % -cost[g] if cost[g] < 0 else str(cost[g]),
				Color(1.0, 0.48, 0.38) if cost[g] > fort.amount(g) else UiStyle.BONE))
	go.pressed.connect(func() -> void:
		if ok:
			_begin()
			return
		cr.set_wish({} if saved else _want())
		_refresh())
	row.add_child(go)
	var by := UiStyle.button("Let the smith do it" + ("" if pick["sh"] in Crafting.smith_knows() else " (rough)") if ok or siege
			else "The smith keeps iron and leather back until you have enough" if saved else "The smith can keep the material back for you",
			UiStyle.BONE, 25 if ok or siege else 21, Vector2(0, 92))
	by.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	by.disabled = not ok or same or siege
	by.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	by.pressed.connect(func() -> void:
		cr.make_armor(_want(), 1 if pick["sh"] in Crafting.smith_knows() else 0)
		Sfx.play("anvil")
		_flare(zone)
		_refresh())
	row.add_child(by)
	return row


# --- Handgriffe ----------------------------------------------------------------------------------------

func _piece_name(z: String, sh: String) -> String:
	return "b_%s_%s" % [z, {"leather": "leather2", "plate": "plate4"}.get(sh, sh + "1")]


func _begin() -> void:
	var worn: Dictionary = hero.armor.get(zone, {})
	var keep: bool = worn.get("lin") == pick["lin"] and worn.get("sh") != pick["sh"]   # Futter bleibt, nur die Schale ist neu
	var shell: String = ArmorData.SHELLS[pick["sh"]]["step"]
	job = {"zone": zone, "lin": pick["lin"], "sh": pick["sh"], "steps": [shell, "fasten"] if keep else ["sew", shell, "fasten"],
			"scores": [], "on": "lining" if keep else ""}
	_parts.clear()
	_leave.text = "Back"
	_step(0)
	_show_dark(null)
	_dress()
	_look()


func _end_job() -> void:
	job = {}
	_ghost.visible = false
	_look()
	_refresh()


func _step(i: int) -> void:
	job["i"] = i
	job["k"] = job["steps"][i]
	_t = 0.0
	_done = false
	_down = false
	_s = call("_%s_start" % job["k"])
	_fit()
	for c in _hint.get_children():
		c.queue_free()
	_hint.add_child(_shaded(STEPS[job["k"]][0], 35))
	_hint.add_child(_shaded(STEPS[job["k"]][1], 28))
	_bars.queue_redraw()


func _shaded(text: String, font_size: int) -> Label:
	var l := UiStyle.label(text, font_size, UiStyle.BONE)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	return l


## Handgriff fertig: Güte 0–1 merken, kurz wirken lassen, weiter.
func _finish(score: float, wait := 0.65) -> void:
	if _done:
		return
	_done = true
	job["scores"].append(clampf(score, 0.0, 1.0))
	var mine := job
	await get_tree().create_timer(wait).timeout
	if job.is_empty() or not is_same(job, mine):
		return
	if job["k"] == "sew":
		job["on"] = "lining"
		_dress()
		_flare(job["zone"])
	_step(job["i"] + 1)


func _fit() -> void:
	if job.is_empty():
		return
	var tall: float = 430.0 if job["zone"] == "shoulders" and not job["k"] in ["mail", "lamellar"] else 600.0
	_scale = minf((_bench.size.y - 150.0) / tall, _bench.size.x / 500.0)
	_off = _bench.size / 2.0 + Vector2(0, 34) - PIECE / 2.0 * _scale


func _cv_input(e: InputEvent) -> void:
	if job.is_empty():
		return
	var ev := e as InputEventMouse
	if ev == null:
		return
	var p := (ev.position - _off) / _scale
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = true
			_at = p
			if not _done:
				_call("down", p)
				_call("move", p)
		else:
			_down = false
			_ghost.visible = false
			if job["k"] == "fasten" and _hero.get_global_rect().has_point(ev.global_position):
				_attach()
			elif not _done:
				_call("up", p)
	elif e is InputEventMouseMotion and _down and not _done:
		var from := _at                      # in kleinen Schritten, damit schnelle Finger nichts überspringen
		var n := maxi(ceili(from.distance_to(p) / 18.0), 1)
		for i in n:
			if _done:
				break
			_at = from.lerp(p, (i + 1.0) / n)
			_call("move", _at)
	if _down and job["k"] == "fasten" and not _done:
		_ghost.texture = _tex(_piece_name(job["zone"], job["sh"]))
		_ghost.visible = true
		_ghost.global_position = ev.global_position - _ghost.size / 2.0


func _call(what: String, p: Vector2) -> void:
	var f := "_%s_%s" % [job["k"], what]
	if has_method(f):
		call(f, p)


func _process(delta: float) -> void:
	_t += delta
	_pins.queue_redraw()
	if job.is_empty() or _res.visible:
		return
	if has_method("_%s_tick" % job["k"]):
		call("_%s_tick" % job["k"], delta)
	_shake *= pow(0.86, delta * 60.0)
	for p in _parts:
		p["t"] += delta
		if not p.has("steam"):
			p["v"].y += 700.0 * delta * p["fall"]
		p["at"] += p["v"] * delta
	_parts = _parts.filter(func(p): return p["t"] < p["life"])
	for c: Control in [_cv, _hot, _top]:
		c.queue_redraw()


## Das Teil sitzt: Güte = Durchschnitt der Handgriffe.
func _attach() -> void:
	if job.is_empty() or job["k"] != "fasten" or _done:
		return
	_done = true
	_ghost.visible = false
	var mine := job
	var score: float = job["scores"].reduce(func(a, b): return a + b, 0.0) / job["scores"].size()
	var q := 2 if score >= 0.82 else 1 if score >= 0.5 else 0
	fort.crafting.make_armor(job, q)
	job["on"] = job["sh"]
	_dress()
	_flare(job["zone"])
	Sfx.play("hammer")
	for i in 3:
		await get_tree().create_timer(0.16).timeout
		Sfx.play("anvil", -6.0, 0.02, 0.0, 1.3 + i * 0.12)
	await get_tree().create_timer(0.3).timeout
	if not is_same(job, mine):
		return
	for c in _res.get_children():
		c.queue_free()
	_res.add_child(UiStyle.label(ArmorData.QUALITY[q], 64, Color(1.0, 0.69, 0.4) if q == 2 else UiStyle.BONE))
	_res.add_child(UiStyle.label("%s, %s. %s" % [ArmorData.ZONES[job["zone"]]["name"], ArmorData.SHELLS[job["sh"]]["name"].to_lower(), PRAISE[q]], 31))
	if q > 0 and Crafting.teach_smith(job["sh"]):
		_res.add_child(UiStyle.label("The smith has learned %s from you." % ArmorData.SHELLS[job["sh"]]["name"].to_lower(), 28, EMBER))
	var ok := UiStyle.button("Good", UiStyle.EMBER, 32, Vector2(240, 88), true)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(func() -> void:
		_end_job()
		for z in ["chest", "shoulders", "bracer", "boots"]:   # gleich zum nächsten leeren Teil
			if not hero.armor.has(z):
				zone = z
				_refresh()
				break)
	_res.add_child(ok)
	_show_dark(_res)
	Sfx.play("levelup" if q == 2 else "shimmer")
	if q == 2:
		_flare(job["zone"])


# --- Zeichenhilfen -------------------------------------------------------------------------------------

func _begin_draw(c: Control) -> void:
	c.draw_set_transform(_off + Vector2(randf() - 0.5, randf() - 0.5) * _shake * _scale, 0.0, Vector2.ONE * _scale)


## Punkt auf dem Werkstück: u quer, v von oben nach unten (0–1).
func _on_piece(u: float, v: float) -> Vector2:
	var z: String = job["zone"]
	var w: Array = WIDTH[z]
	var i := 1
	while i < w.size() - 1 and w[i][0] < v:
		i += 1
	var half := lerpf(w[i - 1][1], w[i][1], (v - w[i - 1][0]) / (w[i][0] - w[i - 1][0]))
	var a := (u - 0.5) * 2.0
	var dip := 0.0
	if z == "chest":
		dip = 0.085 * exp(-pow(a / 0.42, 4.0)) * (1.0 - v) * (1.0 - v)
	elif z == "shoulders":
		dip = -0.03 * (1.0 - a * a) * (1.0 - v)
	return Vector2(280.0 + a * half * 640.0 / 0.66, 320.0 - (HEIGHT[z] / 2.0 - HEIGHT[z] * v - dip) * 640.0 / 0.66)


func _piece(n: String, col := Color.WHITE, at := Vector2.ZERO, k := 1.0) -> void:
	_cv.draw_texture_rect(_tex(n), Rect2(PIECE / 2.0 + at - PIECE * k / 2.0, PIECE * k), false, col)


func _shadow(n: String) -> void:
	_piece(n, Color(0, 0, 0, 0.55), Vector2(8, 14))


func _thread(c: Control, a: Vector2, b: Vector2, col: Color, w: float) -> void:
	c.draw_line(a + Vector2(1, 3), b + Vector2(1, 3), Color(0, 0, 0, 0.65), w + 3.0, true)
	c.draw_line(a, b, col, w, true)


func _mark(at: Vector2, r: float, a := 1.0) -> void:
	_top.draw_arc(at, r, 0, TAU, 40, Color(GLOW, a), 3.0, true)


func _board(r: Rect2) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.6)
	sb.set_corner_radius_all(14)
	_cv.draw_style_box(sb, r)


func _spark(at: Vector2, n: int, force := 1.0, col := Color(1.0, 0.67, 0.32)) -> void:
	for i in n:
		_parts.append({"at": at, "v": Vector2.from_angle(randf() * TAU) * randf_range(80, 500) * force + Vector2(0, -120.0 * force),
				"life": randf_range(0.25, 0.75), "t": 0.0, "col": col, "r": randf_range(1, 3), "fall": 1.0})


func _steam(n: int) -> void:
	for i in n:
		_parts.append({"at": Vector2(280 + randf_range(-130, 130), 320 + randf_range(-100, 100)), "v": Vector2(randf_range(-15, 15), randf_range(-120, -50)),
				"life": randf_range(0.9, 1.9), "t": 0.0, "r": randf_range(20, 60), "steam": true})


func _draw_work() -> void:
	if job.is_empty():
		return
	_begin_draw(_cv)
	call("_%s_draw" % job["k"])


func _draw_hot() -> void:
	if job.is_empty() or job["k"] != "plate" or _s["heat"] <= 0.02:
		return
	_begin_draw(_hot)
	var h: float = _s["heat"]
	var col := Color(0.91, 0.25, 0.05).lerp(Color(1.0, 0.5, 0.15), smoothstep(0.55, 0.95, h))
	_hot.draw_texture_rect(_tex("b_%s_plate%d" % [job["zone"], mini(_s["n"], 4)]), Rect2(Vector2.ZERO, PIECE), false, Color(col, 0.72 * h))


func _draw_top() -> void:
	if job.is_empty():
		return
	_begin_draw(_top)
	if has_method("_%s_over" % job["k"]):
		call("_%s_over" % job["k"])
	for p in _parts:
		var f: float = 1.0 - p["t"] / p["life"]
		if p.has("steam"):
			var r: float = p["r"] * (1.0 + p["t"])
			_top.draw_texture_rect(_soft, Rect2(p["at"] - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, Color(0.84, 0.8, 0.76, 0.17 * f))
		else:
			_top.draw_line(p["at"], p["at"] - p["v"] * 0.03, Color(p["col"], f), p["r"] * f + 0.6)


# --- Futter nähen: drei Kreidelinien mit dem Finger nachfahren ----------------------------------------

func _sew_start() -> Dictionary:
	return {"line": 0, "v": 0.0, "off": 0.0, "n": 0}


func _sew_move(p: Vector2) -> void:
	var u: float = SEAMS[_s["line"]]
	if p.distance_to(_on_piece(u, _s["v"])) > 95.0:
		return
	var v: float = _s["v"]
	while v < 1.0 and _on_piece(u, v).y < p.y:
		v += 0.012
	if v > _s["v"]:
		_s["off"] += absf(p.x - _on_piece(u, _s["v"]).x)
		_s["n"] += 1
		if floori(v * 13.0) > floori(_s["v"] * 13.0):
			Sfx.play("pick", -9.0, 0.1, 0.0, 1.8)
		_s["v"] = v
	if _s["v"] >= 0.97:
		_s["line"] += 1
		_s["v"] = 0.0
		Sfx.play("pickup", 0.0, 0.0, 0.0, 1.0 + _s["line"] * 0.12)
		if _s["line"] == 3:
			_finish(1.0 - maxf(0.0, _s["off"] / _s["n"] - 7.0) / 26.0)


func _sew_draw() -> void:
	var flat := "b_%s_cloth0" % job["zone"]
	var quilt := "b_%s_cloth1" % job["zone"]
	_shadow(flat)
	_piece(flat)
	var line: int = _s["line"]
	if line == 3:
		_piece(quilt)
	else:
		for s in line + 1:         # Kissen wölben sich, wo die Naht schon sitzt
			var l := 0.0 if s == 0 else _on_piece((SEAMS[s - 1] + SEAMS[s]) / 2.0, 0.5).x
			var r := PIECE.x if s == 2 else _on_piece((SEAMS[s] + SEAMS[s + 1]) / 2.0, 0.5).x
			var y: float = PIECE.y if s < line else _on_piece(SEAMS[s], _s["v"]).y if _s["v"] > 0.0 else 0.0
			var part := Rect2(l, 0, r - l, y)
			var tex := _tex(quilt)
			if y > 0.0:
				_cv.draw_texture_rect_region(tex, part, Rect2(part.position * tex.get_size() / PIECE, part.size * tex.get_size() / PIECE))
	for s in 3:
		var to: float = 1.0 if s < line else _s["v"] if s == line else 0.0
		var v := to
		while s >= line and v < 0.99:
			_cv.draw_line(_on_piece(SEAMS[s], v), _on_piece(SEAMS[s], minf(v + 0.02, 1.0)), Color(CHALK, 0.9 if s == line else 0.33), 2.5, true)
			v += 0.04
		v = 0.0
		while v + 0.022 <= to:
			_thread(_cv, _on_piece(SEAMS[s], v), _on_piece(SEAMS[s], v + 0.022), THREAD, 2.6)
			v += 0.036


func _sew_over() -> void:
	if _s["line"] >= 3:
		return
	var p := _on_piece(SEAMS[_s["line"]], _s["v"])
	if not _down:
		_mark(p, 20.0 + 6.0 * sin(_t * 5.0))
	var eye := p + Vector2(26, -54)
	var pts := PackedVector2Array()
	for i in 13:
		var k := i / 12.0
		pts.append(p.lerp(p + Vector2(-46, -60), k).lerp((p + Vector2(-46, -60)).lerp(eye, k), k))
	_top.draw_polyline(pts, THREAD, 2.0, true)
	_top.draw_line(p + Vector2(1, 3), eye + Vector2(1, 3), Color(0, 0, 0, 0.5), 6.0, true)
	_top.draw_polyline_colors([p, eye], [Color.WHITE, Color(0.43, 0.42, 0.41)], 5.0, true)


# --- Leder härten: in der Hitze halten, loslassen, wenn es sich zusammenzieht -------------------------

func _leather_start() -> Dictionary:
	return {"h": 0.0}


func _leather_down(_p: Vector2) -> void:
	Sfx.play("splash")


func _leather_up(_p: Vector2) -> void:
	var h: float = _s["h"]
	if h < 0.6:
		return             # noch weich: weiter erhitzen
	Sfx.play("hammer")
	_steam(12)
	_finish(1.0 - maxf(0.0, absf(h - 0.72) - 0.05) / 0.14 if h <= 0.84 else 0.1, 0.9)


func _leather_tick(dt: float) -> void:
	if _done:
		return
	_s["h"] = minf(1.0, _s["h"] + dt * 0.27) if _down else maxf(0.0, _s["h"] - dt * 0.12)
	if _down and randf() < dt * (4.0 + _s["h"] * 16.0):
		_steam(1)
	if _s["h"] >= 1.0:
		_down = false
		_leather_up(_at)


func _leather_draw() -> void:
	var h: float = _s["h"]
	var c := PIECE / 2.0
	_cv.draw_circle(c, 298.0, Color(0.05, 0.04, 0.04, 0.95), true, -1.0, true)
	_cv.draw_texture_rect(_soft, Rect2(c - Vector2.ONE * 290.0, Vector2.ONE * 580.0), false, Color(0.12 + 0.3 * h, 0.1 + 0.08 * h, 0.09))
	for i in 4:
		var r := fmod(_t * 38.0 + i * 62.0, 250.0)
		_cv.draw_arc(c + Vector2(0, 10), 40.0 + r * 0.9, 0, TAU, 48, Color(0.82, 0.75, 0.65, 0.13 * (1.0 - r / 250.0)), 2.0, true)
	var k := 0.86 * (1.0 - 0.05 * maxf(0.0, h - 0.3))
	var at := Vector2(0, 12 if _down and not _done else 0)
	var burnt := Color.WHITE.darkened(clampf((h - 0.84) * 4.0, 0.0, 0.8))
	var n := "b_%s_leather" % job["zone"]
	_piece(n + "0", burnt, at, k)
	_piece(n + "1", Color(burnt, minf(1.0, h / 0.6 * 1.6)), at, k)
	_piece(n + "2", Color(burnt, 1.0 if _done else clampf((h / 0.6 - 0.55) / 0.45, 0.0, 1.0)), at, k)


func _leather_over() -> void:
	var c := PIECE / 2.0
	var arc := func(a: float, b: float, col: Color, w: float) -> void:
		if b > a:
			_top.draw_arc(c, 268.0, PI * (0.8 + 1.4 * a), PI * (0.8 + 1.4 * b), 64, col, w, true)
	var h: float = _s["h"]
	arc.call(0.0, 1.0, Color(0, 0, 0, 0.67), 16.0)
	arc.call(0.6, 0.84, Color(0.54, 0.35, 0.18), 10.0)
	arc.call(0.67, 0.77, Color(1.0, 0.76, 0.48), 10.0)
	arc.call(0.0, h, Color(1.0, 0.29, 0.16) if h > 0.84 else Color(1.0, 0.95, 0.86), 4.0)
	_top.draw_circle(c + Vector2.from_angle(PI * (0.8 + 1.4 * h)) * 268.0, 9.0, Color.WHITE, true, -1.0, true)


# --- Kette knüpfen: über die offenen Ringe ziehen, Reihe um Reihe ---------------------------------------

func _mail_start() -> Dictionary:
	var rings := []
	for r in 7:
		for c in 5:
			rings.append({"at": Vector2(280.0 + (c - 2.25 + (0.5 if r % 2 else 0.0)) * RING * 1.86, 150.0 + r * RING * 1.12),
					"r": r, "c": c, "shut": r < 3, "t": 9.0})
	return {"rings": rings, "pulls": 0, "row": 3}


func _mail_down(_p: Vector2) -> void:
	_s["pulls"] += 1


func _mail_move(p: Vector2) -> void:
	for q in _s["rings"]:
		if not q["shut"] and q["r"] == _s["row"] and p.distance_to(q["at"]) < RING:
			q["shut"] = true
			q["t"] = 0.0
			Sfx.play("chain", -4.0, 0.03, 0.0, 1.1 + q["c"] * 0.06)
			_spark(q["at"] + Vector2(RING * 0.7, 0), 5, 0.4, Color(1.0, 0.78, 0.55))
	if _s["rings"].all(func(q): return q["shut"] or q["r"] != _s["row"]):
		_s["row"] += 1
		if _s["row"] == 7:
			_finish(1.0 - maxf(0.0, _s["pulls"] - 4) * 0.14, 0.9)


func _mail_tick(dt: float) -> void:
	for q in _s["rings"]:
		q["t"] += dt


func _mail_draw() -> void:
	_board(Rect2(30, 82, 500, 480))
	var ring := func(q: Dictionary) -> Array:
		var s := RING * 2.6 * (1.18 - 0.72 * minf(q["t"], 0.25) if q["shut"] and q["t"] < 0.25 else 1.0)
		return [_tex(("ringb" if q["r"] % 2 else "ringa") if q["shut"] else "ringo"), Rect2(q["at"] - Vector2.ONE * s / 2.0, Vector2.ONE * s)]
	var rings: Array = _s["rings"]
	for q in rings:
		var d: Array = ring.call(q)
		_cv.draw_texture_rect(d[0], d[1], false, Color(1, 1, 1, 1.0 if q["shut"] or q["r"] == _s["row"] else 0.4))
	for q in rings:                # jeder Ring greift durch die nächste Reihe: an einer der zwei Kreuzungen liegt er oben
		for p in rings:
			var to: Vector2 = p["at"] - q["at"]
			if not (q["shut"] and p["shut"] and p["r"] == q["r"] + 1 and absf(to.x) < RING * 1.3):
				continue
			var cross: Vector2 = (q["at"] + p["at"]) / 2.0 + Vector2(-to.y, to.x).normalized() * sqrt(RING * RING - to.length_squared() / 4.0)
			var d: Array = ring.call(q)
			var pts := PackedVector2Array()
			var uvs := PackedVector2Array()
			for i in 14:
				var e := cross + Vector2.from_angle(i * TAU / 14.0) * RING * 0.3
				pts.append(e)
				uvs.append((e - d[1].position) / d[1].size)
			_cv.draw_colored_polygon(pts, Color.WHITE, uvs, d[0])


func _mail_over() -> void:
	if _down or _s["row"] > 6:
		return
	var e := fmod(_t, 1.6) / 1.6
	_mark(_s["rings"][_s["row"] * 5]["at"] + Vector2(e * RING * 6.3, 0), 22.0, 1.0 - e)


# --- Lamellen schnüren: den Riemen durch jedes Loch ziehen ----------------------------------------------

func _lamellar_start() -> Dictionary:
	var holes := []
	for i in 10:
		holes.append(Vector2(72 + 94 * (i / 2) + 40 * (i % 2), 290 if i % 2 else 222))
	for i in 10:
		holes.append(Vector2(holes[9 - i].x, 450 if i % 2 else 382))
	return {"holes": holes, "n": 0, "pulls": 0}


func _lamellar_down(_p: Vector2) -> void:
	_s["pulls"] += 1


func _lamellar_move(p: Vector2) -> void:
	while _s["n"] < 20 and p.distance_to(_s["holes"][_s["n"]]) < 36.0:
		_s["n"] += 1
		Sfx.play("pick", -8.0, 0.02, 0.0, 0.8 + _s["n"] * 0.02)
		if _s["n"] % 5 == 0:
			Sfx.play("chain", -8.0, 0.05, 0.0, 0.8)
	if _s["n"] == 20:
		Sfx.play("hammer")
		_finish(1.0 - maxf(0.0, _s["pulls"] - 1) * 0.16, 0.8)


func _lamellar_draw() -> void:
	_board(Rect2(14, 50, 532, 530))
	for r in [2, 1, 0]:
		for c in 5:
			_cv.draw_texture_rect(_tex("lam"), Rect2(32 + c * 94, 42 + r * 160 + maxf(0.0, 1.0 - _t * 3.0 - r * 0.1) * 20.0, 120, 240), false)
	var h: Array = _s["holes"]
	for i in range(1, _s["n"]):
		_thread(_cv, h[i - 1], h[i], THONG[(i + 1) % 2], 8.0)
	for i in 20:
		_cv.draw_circle(h[i], 6.0, Color.BLACK, true, -1.0, true)
		if i >= _s["n"]:
			_cv.draw_circle(h[i], 8.0 if i == _s["n"] else 4.0, Color(GLOW, 1.0 if i == _s["n"] else 0.35), true, -1.0, true)


func _lamellar_over() -> void:
	if _s["n"] >= 20:
		return
	var h: Array = _s["holes"]
	_mark(h[_s["n"]], 18.0 + 5.0 * sin(_t * 6.0))
	if _s["n"] > 0 and _down:
		_thread(_top, h[_s["n"] - 1], _at, THONG[0], 8.0)


# --- Platte schmieden: fünf Schläge im Takt, dann abschrecken ------------------------------------------

func _plate_start() -> Dictionary:
	Sfx.play("ignite")
	return {"n": 0, "heat": 1.0, "ring": -1.0, "sum": 0.0, "blow": 9.0, "at": Vector2.ZERO, "quench": false}


func _plate_down(p: Vector2) -> void:
	if _s["n"] > 4 or _s["ring"] < 0.12:
		return
	var at := _on_piece(BLOWS[_s["n"]].x, BLOWS[_s["n"]].y)
	var d := p.distance_to(at)
	if d <= 110.0:
		_plate_hit(at, maxf(0.0, 1.0 - maxf(0.0, absf(_s["ring"] - 0.8) - 0.07) / 0.32) * (1.0 - maxf(0.0, d - 45.0) / 130.0))


func _plate_hit(at: Vector2, score: float) -> void:
	var good := score > 0.75
	_s["sum"] += score
	_s["at"] = at
	_s["blow"] = 0.0
	_s["n"] += 1
	_s["ring"] = -0.28
	_shake = 11.0 if good else 5.0
	Sfx.play("anvil", 0.0 if good else -7.0, 0.06)
	_spark(at, 46 if good else 14, 1.15 if good else 0.6)
	Input.vibrate_handheld(24 if good else 9)
	if _s["n"] < 5:
		return
	var mine := _s
	await get_tree().create_timer(0.55).timeout
	if not is_same(_s, mine):
		return
	Sfx.play("splash", 3.0)
	_steam(26)
	_s["quench"] = true
	_finish(_s["sum"] / 5.0, 1.3)


func _plate_tick(dt: float) -> void:
	_s["ring"] += dt
	_s["blow"] += dt
	_s["heat"] = maxf(0.0, _s["heat"] - dt * 2.4) if _s["quench"] else maxf(0.5, 1.0 - _s["n"] * 0.09 - _t * 0.012)
	if _s["n"] < 5 and _s["ring"] > 1.25:
		_plate_hit(_on_piece(BLOWS[_s["n"]].x, BLOWS[_s["n"]].y), 0.15)     # zu lange gewartet: der Schmied schlägt zu
	if randf() < dt * 7.0 and not _s["quench"]:
		_parts.append({"at": Vector2(randf_range(120, 440), 480), "v": Vector2(randf_range(-20, 20), randf_range(-180, -90)),
				"life": 1.2, "t": 0.0, "col": Color(1.0, 0.55, 0.24), "r": 1.5, "fall": 0.0})


func _plate_draw() -> void:
	_cv.draw_texture_rect(_soft, Rect2(-60, -10, 680, 680), false, Color(1.0, 0.43, 0.12, 0.42 * _s["heat"]))
	var n := "b_%s_plate%d" % [job["zone"], mini(_s["n"], 4)]
	_shadow(n)
	_piece(n)


func _plate_over() -> void:
	if _s["n"] < 5 and _s["ring"] > 0.0:
		var p := _on_piece(BLOWS[_s["n"]].x, BLOWS[_s["n"]].y)
		var r := 27.0 + 95.0 * maxf(0.0, 1.0 - _s["ring"] / 0.8)
		var now := absf(_s["ring"] - 0.8) < 0.13
		_top.draw_circle(p, 15.0 if now else 8.0, Color(1, 1, 1, 1.0 if now else 0.4), true, -1.0, true)
		_top.draw_arc(p, r, 0, TAU, 48, Color(0, 0, 0, 0.65), 9.0, true)
		_top.draw_arc(p, r, 0, TAU, 48, Color.WHITE if now else Color(1.0, 0.89, 0.72), 5.0, true)
		_mark(p, 27.0)
	if _s["blow"] < 0.3:
		var t: float = _s["blow"] / 0.3
		_top.draw_set_transform(_off + (_s["at"] + Vector2(4, 150)) * _scale, 0.1 - t * 0.35, Vector2.ONE * _scale)
		_top.draw_texture_rect(_tex("hammer"), Rect2(-185, -195 - t * 70.0, 370, 370), false, Color(1, 1, 1, 1.0 - t * t))
		_begin_draw(_top)


# --- Festmachen: auf den Körper ziehen (oder die Stelle antippen) ---------------------------------------

func _fasten_start() -> Dictionary:
	return {}


func _fasten_draw() -> void:
	if _ghost.visible or _done:
		return
	var n := _piece_name(job["zone"], job["sh"])
	_shadow(n)
	_piece(n, Color.WHITE, Vector2(0, sin(_t * 3.0) * 4.0))
