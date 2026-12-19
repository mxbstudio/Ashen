## Gemeinsame Hilfen für große, handyfreundliche Knöpfe und Texte.
class_name UiStyle
extends RefCounted


## Bedienung im Diablo-Look (47. Chat): Max' Midjourney-Knöpfe (docs/konzept/ki/ui/, zugeschnitten mit
## tools/ui/zuschneiden.py) als 9-Slice-Rahmen für alle Knöpfe und Menüs, runde Rahmen je Skillart.
static var _tex := {}
static var _box_cache := {}
const STATES := ["normal", "hover", "gedrueckt", "gesperrt"]
const KNOPF_ECKE := 30   # Eckbreite der Knopf-Bilder in px (= ECKE in zuschneiden.py)


static func _bild(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load("res://assets/ui/%s.png" % name)
	return _tex[name]


## Runder Knopf (Dash, Angriff …), zum Zeichnen in _draw().
static func draw_knob(ci: CanvasItem, center: Vector2, radius: float, tint: Color) -> void:
	var m := Color.WHITE.lerp(Color(tint, 1.0), 0.35)
	m.a = clampf(tint.a * 1.4, 0.35, 1.0)
	ci.draw_texture_rect(_bild("knopf_rund"), Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, m)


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


## Hochformat-Karte mit Goldrand (Form- und Skillkarten, 17.12.) – füllt rect ganz aus.
static func draw_card(ci: CanvasItem, rect: Rect2) -> void:
	ci.draw_texture_rect(_bild("karte"), rect, false)


## Rahmen (Knopf oder Menü). col (Füllung) und border (Rahmen) tönen ihn nur leicht. Zustand: von selbst
## „gedrueckt“ bei weißem Rahmen ab 3 px, „gesperrt“ bei grauem; „hover“ nur ausdrücklich.
static func box(col: Color, border := Color(1, 1, 1, 0.25), width := 2, state := "") -> StyleBox:
	var tint := Color(border, 1.0).lerp(Color(col, 1.0), 0.5)
	if state == "":
		state = "gedrueckt" if width >= 3 and border.s < 0.1 and border.v > 0.95 else \
				("gesperrt" if tint.s < 0.15 and tint.v < 0.6 else "normal")
	var key := [col, border, width, state]
	if _box_cache.has(key):
		return _box_cache[key]
	var sb := StyleBoxTexture.new()
	sb.texture = _bild("knopf_" + state)
	sb.texture_margin_left = KNOPF_ECKE
	sb.texture_margin_right = KNOPF_ECKE
	sb.texture_margin_top = 16
	sb.texture_margin_bottom = 16
	sb.set_content_margin_all(12)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	var m := Color(0.6, 0.6, 0.6) if state == "gesperrt" else Color.WHITE.lerp(tint, 0.25)
	m.a = clampf(0.55 + col.a * 1.2, 0.6, 1.0)
	sb.modulate_color = m
	if _box_cache.size() > 500:   # die HUD zeichnet laufend; Cache nicht endlos wachsen lassen
		_box_cache.clear()
	_box_cache[key] = sb
	return sb


static func button(text: String, col: Color, font_size := 28, min_size := Vector2(0, 90)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_stylebox_override("normal", box(Color(col, 0.35), Color(col, 0.8)))
	b.add_theme_stylebox_override("hover", box(Color(col, 0.45), Color(col, 1.0), 2, "hover"))
	b.add_theme_stylebox_override("pressed", box(Color(col, 0.7), Color.WHITE, 3))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", box(Color(0.25, 0.25, 0.25, 0.35), Color(0.5, 0.5, 0.5, 0.4)))
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.25))
	b.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.focus_mode = Control.FOCUS_NONE
	_juice(b)
	return b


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
	var gap := 6.0
	var n := 5
	var w := (col.size.x - 20.0 - gap * (n - 1)) / n
	var h := 54.0
	var y := vp.y - 360.0 - 46.0 - 10.0 - h   # Skill-Leiste beginnt bei vp.y − 360, die EP-Leiste 46 darüber
	return Rect2(col.position.x + 10.0 + i * (w + gap), y, w, h)


## Einen Menü-Knopf an seinen Platz in der Reihe setzen.
static func place_in_row(b: Control, i: int) -> void:
	var r := menu_row(b.get_viewport_rect().size, i)
	b.custom_minimum_size = r.size
	b.size = r.size
	b.position = r.position


static func key_hint(key: String) -> String:
	return "" if is_phone() else "  [%s]" % key


## In scrollbaren Menüs: Knöpfe lassen das Wischen an die Scroll-Liste durch (sonst scrollt man am Handy nur
## über die schmale Leiste). Ein normales Antippen löst den Knopf weiter aus. Nach jedem Neuaufbau aufrufen.
static func pass_touch(root: Node) -> void:
	for b in root.find_children("*", "BaseButton", true, false):
		if not b.has_meta("draggable"):   # ziehbare Knöpfe (Skills) behalten den Finger für sich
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


## Kurzbeschreibung eines Skills für Karten/Details.
static func skill_text(id: String) -> String:
	var d: Dictionary = SkillData.DEFS[id]
	var kind := SkillData.type_name(id)
	if SkillData.is_aura(id):
		return "%s\n%s · %s · always active\n%s" % [d["name"], kind, d.get("elem", ""), d["desc"]]
	return "%s\n%s · %s · %.1f s\n%s" % [d["name"], kind, d.get("elem", ""), SkillData.cast_time(id), d["desc"]]
