## Gemeinsame Hilfen für große, handyfreundliche Knöpfe und Texte.
class_name UiStyle
extends RefCounted


## Knöpfe im Stil „Glutlinie“ (23.12., Max' Wahl, look/knoepfe/): glut_box.gd, dress(). Runde Rahmen je Skillart aus Max'
## Midjourney-Bildern (docs/konzept/ki/ui/, zugeschnitten mit tools/ui/zuschneiden.py).
const EMBER := Color(1.0, 0.6, 0.29)
const BONE := Color(0.92, 0.88, 0.81)
const RED := Color(0.93, 0.24, 0.20)   # Blut, kälter als die Glut: nur der Knopf zum Schließen
static var _tex := {}


static func _bild(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load("res://assets/ui/%s.png" % name)
	return _tex[name]


## Runder Knopf (Dash, Angriff …), zum Zeichnen in _draw(): dunkle Scheibe mit feinem Ring.
static func draw_knob(ci: CanvasItem, center: Vector2, radius: float, tint: Color) -> void:
	ci.draw_circle(center, radius, Color(0.03, 0.035, 0.05, 0.62), true, -1.0, true)
	ci.draw_arc(center, radius - 1.0, 0.0, TAU, 64, Color(Color(BONE).lerp(Color(tint, 1.0), 0.6), clampf(tint.a * 1.3, 0.3, 1.0)), 2.0, true)


## Runder Rahmen der Skillart (Angriff spitz, Modifikator mit Rauten, Aura Steinring, Segen Kapellenbogen).
static func skill_frame(id: String) -> Texture2D:
	match SkillData.DEFS[id]["type"] if SkillData.DEFS.has(id) else "":
		SkillData.ATTACK: return _bild("skill_angriff")
		SkillData.MODIFIER: return _bild("skill_modifikator")
		SkillData.AURA: return _bild("skill_aura")
		SkillData.SUPPORT: return _bild("skill_segen")
	return null


## Gebäude-Menü im Stil von Max' Midjourney-Vorlage (17.12.): Glut-Leiste oben, Leiste unten, Steingrund.
## Bild aus tools/ui/menue_vorlage.py; SHEET_RAND = Ränder links, oben, rechts, unten in px.
const SHEET_RAND := [28, 125, 39, 91]
static func sheet() -> StyleBox:
	var sb := StyleBoxTexture.new()
	sb.texture = _bild("menue_rahmen")
	sb.texture_margin_left = SHEET_RAND[0]
	sb.texture_margin_top = SHEET_RAND[1]
	sb.texture_margin_right = SHEET_RAND[2]
	sb.texture_margin_bottom = SHEET_RAND[3]
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return sb


## Gemaltes Bild aus 3D-Modellen: gebaeude/<modell>, koepfe/<figur>. Ohne Bild: null.
static func art(path: String) -> Texture2D:
	if not _tex.has(path):
		var p := "res://assets/ui/%s.webp" % path
		_tex[path] = load(p) if ResourceLoader.exists(p) else null
	return _tex[path]


## Hochformat-Karte mit Goldrand (Form- und Skillkarten, 17.12.) – füllt rect ganz aus.
static func draw_card(ci: CanvasItem, rect: Rect2) -> void:
	ci.draw_texture_rect(_bild("karte"), rect, false)


## Hintergrund der Vollbild-Menüs: dunkler Rauch, Glut am unteren Rand.
static func backdrop(parent: Control) -> void:
	var t := TextureRect.new()
	t.texture = art("menue_grund")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.modulate = Color(1, 1, 1, 0.97)
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)


## Gemaltes Bild als Teil eines Menüs. fade: Anteil, über den es rechts ausläuft.
static func picture(path: String, size: Vector2, fade := 0.0, dim := 1.0, zoom := 1.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var tex := art(path)
		if tex == null:
			return
		var ts := tex.get_size()
		var k := maxf(c.size.x / ts.x, c.size.y / ts.y) * zoom
		var uv := c.size / (ts * k)
		var u0 := (Vector2.ONE - uv) / 2.0
		var full := Color(dim, dim, dim)
		for part in [[0.0, 1.0 - fade, full, full], [1.0 - fade, 1.0, full, Color(full, 0.0)]]:
			if part[1] > part[0]:
				var a: float = part[0]
				var b: float = part[1]
				c.draw_polygon([Vector2(a, 0) * c.size, Vector2(b, 0) * c.size, Vector2(b, 1) * c.size, Vector2(a, 1) * c.size],
						[part[2], part[3], part[3], part[2]],
						[u0 + Vector2(a, 0) * uv, u0 + Vector2(b, 0) * uv, u0 + Vector2(b, 1) * uv, u0 + Vector2(a, 1) * uv], tex))
	return c


## Symbol: Ware (waren/) oder Linien-Symbol (symbole/). Ohne Bäume heißt Holz „Bone“.
static func icon(id: String, px: int) -> TextureRect:
	var t := TextureRect.new()
	var ware := "res://assets/ui/waren/%s.svg" % ("knochen" if id == "holz" and Run.treeless() else id)
	t.texture = load(ware if ResourceLoader.exists(ware) else "res://assets/ui/symbole/%s.svg" % id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Preis in Bildern: je Ware Symbol und Zahl, rot, was fehlt.
static func price(cost: Dictionary, have: Callable, dim := 1.0) -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 4)
	for g in cost:
		var i := icon(g, 30)
		i.modulate.a = dim
		row.add_child(i)
		var l := label(str(cost[g]), 22, Color(BONE, dim) if have.call(g) >= cost[g] else Color(0.86, 0.3, 0.18))
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.custom_minimum_size.x = 34
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
	return row


## Überschrift eines Abschnitts: knochenfarben, dahinter eine auslaufende Glutlinie.
static func section(text: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var l := label(text, 26, Color(0.96, 0.78, 0.56))
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(l)
	var line := Control.new()
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.draw.connect(func() -> void:
		var y := line.size.y / 2.0
		line.draw_polygon([Vector2(0, y), Vector2(line.size.x, y), Vector2(line.size.x, y + 1.5), Vector2(0, y + 1.5)],
				[Color(EMBER, 0.6), Color(EMBER, 0.0), Color(EMBER, 0.0), Color(EMBER, 0.6)]))
	row.add_child(line)
	return row


## Einen Knopf einkleiden. col tönt nur die Linie; on = gewählt/eingeschaltet (glimmt), main = wichtigster Knopf (Glut-Füllung).
static func dress(b: Button, col: Color, on := false, main := false) -> void:
	var line := Color(0.79, 0.73, 0.6).lerp(Color(col, 1.0), 0.5)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := GlutBox.new()
		sb.line = Color(line, 0.6)
		if main:
			sb.fill = Color(0.42, 0.17, 0.06, 0.92)
			sb.line = EMBER
			sb.line_h = 2.0
		elif on:
			sb.line = Color(1.0, 0.75, 0.5)
			sb.line_h = 2.5
			sb.glow = Color(EMBER, 0.32)
		match st:
			"hover":
				sb.line = EMBER
				sb.line_h = 2.5
			"pressed":
				sb.line = Color(1.0, 0.75, 0.5)
				sb.line_h = 2.5
				sb.glow = Color(EMBER, 0.42)
			"disabled":
				sb.fill = Color(0.09, 0.095, 0.11, 0.7)
				sb.line = Color(line, 0.15)
				sb.glow = Color.TRANSPARENT
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(1.0, 0.82, 0.62) if on or main else BONE)
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.86, 0.69))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.72, 0.43))
	b.add_theme_color_override("font_disabled_color", Color(BONE, 0.35))


## Fläche hinter Text (Karten, Hinweise): ruhig dunkel mit feiner Linie unten.
static func panel() -> StyleBox:
	var sb := GlutBox.new(16.0)
	sb.fill = Color(0.055, 0.06, 0.075, 0.9)
	sb.line = Color(0.79, 0.73, 0.6, 0.4)
	sb.fade = Vector2.ZERO
	return sb


static func button(text: String, col: Color, font_size := 28, min_size := Vector2(0, 90), main := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", font_size)
	dress(b, col, false, main)
	b.focus_mode = Control.FOCUS_NONE
	_juice(b)
	return b


## Knopf mit Linien-Symbol (assets/ui/symbole/): label "" = nur das Symbol auf weichem Dunkel (oben rechts), sonst Symbol über
## dem Wort (Menü-Reihe, siehe place_in_row).
static func icon_button(symbol: String, label := "") -> Button:
	var b := button(label, BONE, 16, Vector2.ZERO)
	iconize(b, symbol)
	return b


static func iconize(b: Button, symbol: String) -> void:
	var alone := b.text == ""
	b.icon = load("res://assets/ui/symbole/%s.svg" % symbol)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER if alone else VERTICAL_ALIGNMENT_TOP
	b.add_theme_constant_override("icon_max_width", 30 if alone else 32)
	b.add_theme_constant_override("h_separation", 2)
	if not alone:
		var tight := FontVariation.new()   # die Schrift hat viel Luft über und unter den Zeilen
		tight.base_font = load("res://assets/ui/fonts/text.tres")
		tight.spacing_top = -8
		tight.spacing_bottom = -4
		b.add_theme_font_override("font", tight)
	b.add_theme_color_override("icon_normal_color", BONE)
	b.add_theme_color_override("icon_hover_color", Color(1.0, 0.86, 0.69))
	b.add_theme_color_override("icon_pressed_color", Color(1.0, 0.72, 0.43))
	for st in ["normal", "hover", "pressed"]:
		var sb: GlutBox = b.get_theme_stylebox(st)
		sb.set_content_margin_all(6)
		sb.fill = Color(0.03, 0.035, 0.05, 0.6 if alone else 0.0)
		if st == "normal":
			sb.line = Color.TRANSPARENT
	b.add_to_group("touch_blockers")


## Die Symbole oben rechts untereinander: 0 Sounds · 1 Values · 2 Save · 3 Menu · 4 Update (nur App). Unsichtbar, solange das Spiel
## steht (außer always).
static func place_corner(b: Button, i: int, always := false) -> void:
	if not b.is_inside_tree():
		return
	b.size = Vector2(54, 54)
	b.position = Vector2(right_edge(b.get_viewport_rect().size) - 60.0, 4.0 + i * 58.0 + safe_top(b.get_viewport()))
	var show := always or not b.get_tree().paused and (i >= 3 or not FirstNight.on())   # erste Nacht: nur „Menu“
	if b.visible != show:   # nur bei Bedarf ändern, sonst geht ein Fingertipp verloren
		b.visible = show


## Knopf zum Schließen („Close“) oder einen Schritt zurück („Back“): überall gleich groß und immer unten rechts (31.12., Max).
## In einer Knopfreihe immer der letzte. Schrift immer rot (2.1.2027, Max).
const CLOSE := Vector2(190, 92)
static func close_button(cb: Callable, text := "Close") -> Button:
	var b := button(text, BONE, 26, CLOSE)
	b.add_theme_color_override("font_color", RED)
	b.add_theme_color_override("font_hover_color", RED.lightened(0.25))
	b.add_theme_color_override("font_pressed_color", RED.darkened(0.2))
	b.pressed.connect(cb)
	return b


## Derselbe Knopf frei in der Ecke einer Fläche, die keine Knopfreihe hat.
static func corner_close(parent: Control, cb: Callable, margin: float) -> Button:
	var b := close_button(cb)
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	b.offset_left = -margin - CLOSE.x
	b.offset_top = -margin - CLOSE.y
	b.offset_right = -margin
	b.offset_bottom = -margin
	parent.add_child(b)
	return b


## Fußleiste eines Vollbild-Menüs, rechtsbündig. Mit cb steht der Knopf zum Schließen gleich darin.
static func foot(parent: Control, cb := Callable(), text := "Close") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 16)
	row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	keep_in_column(row, 24)
	row.offset_top = -30 - CLOSE.y
	row.offset_bottom = -30
	parent.add_child(row)
	if cb:
		row.add_child(close_button(cb, text))
	return row


## 18.12. (Max, Reel „Make buttons juicy“): 1 Hover hebt minimal an (PC), 2 Drücken sinkt ein,
## 3 Loslassen blitzt warm auf, 4 federt sanft zurück, 5 ein paar Glutfunken sprühen seitlich weg.
static func _juice(b: Button) -> void:
	b.resized.connect(func() -> void: b.pivot_offset = b.size / 2.0)
	var to := func(sc: float, mod: Color, t: float) -> void:
		var tw := b.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2.ONE * sc, t)
		tw.tween_property(b, "self_modulate", mod, t)
	b.mouse_entered.connect(func() -> void:
		if not b.disabled and not is_phone():
			to.call(1.03, Color.WHITE, 0.12))
	b.mouse_exited.connect(func() -> void: to.call(1.0, Color.WHITE, 0.15))
	b.button_down.connect(func() -> void: to.call(0.95, Color(0.85, 0.83, 0.8), 0.06))
	b.button_up.connect(func() -> void:   # abgebrochen (z. B. Wischen in Listen): nicht eingedrückt stehen bleiben
		var tw := b.create_tween()   # hängt am Knopf: wird der Knopf gelöscht (Karten), stirbt die Wartezeit mit
		tw.tween_interval(0.4)
		tw.tween_callback(func() -> void:
			if b.scale.x < 0.97:
				to.call(1.0, Color.WHITE, 0.12)))
	b.pressed.connect(func() -> void:
		var fl := ColorRect.new()   # kurzer warmer Blitz (additiv, Farben über 1 schneidet die Oberfläche ab) …
		fl.color = Color(1.0, 0.55, 0.2, 0.4)
		fl.material = _add_mat()
		fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fl.set_anchors_preset(Control.PRESET_FULL_RECT)
		b.add_child(fl)
		b.self_modulate = Color.WHITE
		var tw := b.create_tween().set_parallel()
		tw.tween_property(fl, "color:a", 0.0, 0.3)
		b.scale = Vector2.ONE * 1.05            # … und federt zurück
		tw.tween_property(b, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.chain().tween_callback(fl.queue_free)
		_embers(b))


static var _add: CanvasItemMaterial


static func _add_mat() -> CanvasItemMaterial:
	if _add == null:
		_add = CanvasItemMaterial.new()
		_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add


static func _embers(b: Control) -> void:
	if Config.impact <= 0.0 or not b.is_inside_tree():
		return
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 16
	p.lifetime = 0.6
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(b.size.x * 0.45, b.size.y * 0.2)
	p.direction = Vector2.UP
	p.spread = 70.0
	p.gravity = Vector2(0, -60)
	p.initial_velocity_min = 90.0
	p.initial_velocity_max = 170.0
	p.damping_min = 50.0
	p.damping_max = 80.0
	p.scale_amount_min = 3.0
	p.scale_amount_max = 5.0
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.8, 0.45, 1.0))
	fade.set_color(1, Color(1.0, 0.35, 0.08, 0.0))
	p.color_ramp = fade
	p.position = b.size / 2.0
	p.z_index = 5
	b.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


## Spalte für Anzeigen und Menüs: höchstens so breit wie ein Hochformat-Bildschirm (3:4 der Höhe), mittig.
## Auf Breitbild-Monitoren (z. B. 21:9) rückt so alles zusammen statt an die Ränder.
static func column(vp: Vector2) -> Rect2:
	var w := minf(vp.x, vp.y * 0.75)
	return Rect2((vp.x - w) / 2.0, 0.0, w, vp.y)


## 54. Chat (Max, Handy-App: Kamera-Loch oben und runde Ecken schneiden Text ab): so weit rückt alles nach unten,
## was am oberen Rand steht (in Spiel-Einheiten). Android: Höhe des Kamera-Ausschnitts laut Gerät (sichere Fläche),
## mindestens 24 für die runden Ecken. Browser/PC: 0 – der Browser hält die Seite selbst aus diesen Bereichen heraus.
static func safe_top(vp: Viewport) -> float:
	if not OS.has_feature("android"):
		return 0.0
	var win := DisplayServer.window_get_size()
	if win.y <= 0:
		return 0.0
	var px := DisplayServer.get_display_safe_area().position.y - DisplayServer.window_get_position().y
	return maxf(px * vp.get_visible_rect().size.y / win.y, 24.0)


## Vollbild-Menü auf die Spalte begrenzen: linker/rechter Abstand = Rand der Spalte + margin.
## Oben verankerte Teile rücken zusätzlich unter das Kamera-Loch (safe_top).
static func fit_column(ctrl: Control, margin: float) -> void:
	var col := column(ctrl.get_viewport_rect().size)
	ctrl.offset_left = col.position.x + margin
	ctrl.offset_right = -(col.position.x + margin)
	if ctrl.anchor_top == 0.0:
		if not ctrl.has_meta("top0"):
			ctrl.set_meta("top0", ctrl.offset_top)
		ctrl.offset_top = ctrl.get_meta("top0") + safe_top(ctrl.get_viewport())


## Menü-Inhalt dauerhaft auf die Spalte begrenzen (wird laufend angepasst, auch bei Größenänderung).
static func keep_in_column(ctrl: Control, margin: float) -> void:
	ctrl.set_meta("col_margin", margin)
	ctrl.add_to_group("column_fit")


## Alle Menü-Inhalte an die Spalte anpassen (läuft jedes Bild, auch im Pausenzustand – siehe bar_toggle.gd).
static func update_columns(tree: SceneTree) -> void:
	apply_ui_scale(tree)
	for c in tree.get_nodes_in_group("column_fit"):
		if c.is_inside_tree():
			fit_column(c, c.get_meta("col_margin"))


## Bedienung am PC kleiner (Wunsch Max): verkleinert alle Knöpfe, Menüs und die Skill-Leiste auf einmal.
## Die Anzeigen rechnen mit der (dadurch größeren) Bildschirmfläche weiter wie bisher. Am Handy immer 1.
static func apply_ui_scale(tree: SceneTree) -> void:
	var k: float = 1.0 if is_phone() else clampf(Config.ui_scale_pc, 0.4, 1.5)
	var w := tree.root
	if w and absf(w.content_scale_factor - k) > 0.001:
		w.content_scale_factor = k


## Echtes Handy/Tablet? (Dann keine Tasten-Hinweise.)
static func is_phone() -> bool:
	return OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("android") or OS.has_feature("ios")


## Tasten-Hinweis für den PC, z. B. "  [E]" (am Handy leer).
## Menü-Knöpfe in einer Reihe direkt über der Erfahrungsleiste (Wunsch Max, dreizehnter Chat):
## 0 Leiste umbauen · 1 Bewohner · 2 Lager · 3 Bauen · 4 Ausrüstung. Gibt Lage und Größe des Knopfs zurück.
static func menu_row(vp: Vector2, i: int) -> Rect2:
	var col := column(vp)
	var n := 5
	var w := (col.size.x - 20.0) / n   # lückenlos: die fünf Knöpfe stehen auf einem Band (hud.gd _draw)
	var h := 72.0
	var y := bottom(vp) - 360.0 - 46.0 - 10.0 - h   # Skill-Leiste beginnt bei bottom − 360, die EP-Leiste 46 darüber
	return Rect2(col.position.x + 10.0 + i * w, y, w, h)


## Unterkante für Leiste und Knöpfe darüber: am PC tiefer, dort liegen darunter keine Knöpfe für den Daumen.
static func bottom(vp: Vector2) -> float:
	return vp.y + (0.0 if is_phone() else 190.0)


## Rechter Rand für kleine Knöpfe: am PC ganz außen, am Handy die Spalte.
static func right_edge(vp: Vector2) -> float:
	return column(vp).end.x if is_phone() else vp.x


## 0 = ruhig, 1 = Kampf: dann verschwindet die Menü-Reihe (hud.gd blendet).
static var fight := 0.0


## Einen Menü-Knopf an seinen Platz in der Reihe setzen. Im Kampf blendet er aus und liegt außerhalb des Bilds, damit
## dort kein Fingertipp verloren geht.
static func place_in_row(b: Control, i: int) -> void:
	var r := menu_row(b.get_viewport_rect().size, i)
	b.custom_minimum_size = r.size
	b.size = r.size
	b.position = r.position + (Vector2(0, 9999) if fight >= 1.0 or not FirstNight.row(i) else Vector2.ZERO)
	b.modulate.a = (1.0 - fight) * (1.0 - Moments.veil)


static func key_hint(key: String) -> String:
	return "" if is_phone() else "  [%s]" % key


## In scrollbaren Menüs: Knöpfe lassen das Wischen an die Scroll-Liste durch (sonst scrollt man am Handy nur
## über die schmale Leiste). Ein normales Antippen löst den Knopf weiter aus. Nach jedem Neuaufbau aufrufen.
static func pass_touch(root: Node) -> void:
	for b in root.find_children("*", "BaseButton", true, false):
		b.mouse_filter = Control.MOUSE_FILTER_PASS


static func label(text: String, font_size := 26, col := Color(1, 1, 1, 0.9)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Glutfaden zwischen zwei Feldern, die eine Combo ergeben (HUD, Leisten-Menü): matt = passt, glühend = geladen, mit einem
## Funken bei k (0 … 1), der beim Ausholen zum zweiten Feld läuft. sag: so weit hängt er durch (< 0: Bogen nach oben).
static func draw_thread(on: CanvasItem, a: Vector2, b: Vector2, sag: float, alpha: float, loaded := false, k := 0.0, t := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		var u := i / 16.0
		pts.append(a.lerp(b, u) + Vector2(0, sag * 4.0 * u * (1.0 - u) + (2.5 * sin(t * 5.0 + u * 9.0) if loaded else 0.0)))
	if not loaded:
		on.draw_polyline(pts, Color(0.85, 0.36, 0.14, alpha), 3.0, true)
		return
	on.draw_polyline(pts, Color(1.0, 0.4, 0.1, 0.22 + 0.2 * k), 16.0, true)
	on.draw_polyline(pts, Color(1.0, 0.66, 0.3, 0.95), 4.0, true)
	var s := pts[clampi(roundi(k * 16.0), 0, 16)]
	on.draw_circle(s, 12.0, Color(1.0, 0.5, 0.15, 0.4))
	on.draw_circle(s, 5.0, Color(1.0, 0.95, 0.85))


## Kurzbeschreibung eines Skills für Karten/Details.
static func skill_text(id: String) -> String:
	var d: Dictionary = SkillData.DEFS[id]
	var kind := SkillData.type_name(id)
	if SkillData.is_aura(id):
		return "%s\n%s · %s · always active\n%s" % [d["name"], kind, d.get("elem", ""), d["desc"]]
	return "%s\n%s · %s · %.1f s\n%s" % [d["name"], kind, d.get("elem", ""), SkillData.cast_time(id), d["desc"]]
