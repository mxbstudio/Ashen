## Gemeinsame Hilfen für große, handyfreundliche Knöpfe und Texte.
class_name UiStyle
extends RefCounted


## Stil der Bedienung (Probe 47. Chat: eisen / glut / basalt; im Web zum Vergleichen „?stil=glut“ an die Adresse).
static var stil := _stil_waehlen()


static func _stil_waehlen() -> String:
	var q := OS.get_environment("UI_STIL")
	if OS.has_feature("web"):
		q = str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('stil') || ''"))
	return q if q in ["eisen", "glut", "basalt"] else "eisen"
static var _tex := {}
static var _box_cache := {}


static func _bild(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load("res://assets/ui/%s/%s.png" % [stil, name])
	return _tex[name]


## Runder Knopf (Dash, Angriff …) im gewählten Stil, zum Zeichnen in _draw().
static func draw_knob(ci: CanvasItem, center: Vector2, radius: float, tint: Color) -> void:
	var m := Color.WHITE.lerp(Color(tint, 1.0), 0.35)
	m.a = clampf(tint.a * 1.4, 0.35, 1.0)
	ci.draw_texture_rect(_bild("knopf"), Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, m)


## Rahmen im gewählten Stil. col (Füllung) und border (Rahmen) tönen ihn nur leicht; weißer Rahmen ab 3 px = aktiv.
static func box(col: Color, border := Color(1, 1, 1, 0.25), width := 2) -> StyleBox:
	var key := [col, border, width]
	if _box_cache.has(key):
		return _box_cache[key]
	var sb := StyleBoxTexture.new()
	sb.texture = _bild("rahmen_aktiv" if width >= 3 and border.s < 0.1 and border.v > 0.95 else "rahmen")
	sb.set_texture_margin_all(24)
	sb.set_content_margin_all(12)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	var tint := Color(border, 1.0).lerp(Color(col, 1.0), 0.5)
	var m := Color.WHITE.lerp(tint, 0.3)
	if tint.s < 0.15 and tint.v < 0.6:   # ausgegraut
		m = Color(0.55, 0.55, 0.55)
	m.a = clampf(0.55 + col.a * 1.2, 0.6, 1.0)
	sb.modulate_color = m
	if _box_cache.size() > 500:   # die HUD zeichnet laufend; Cache nicht endlos wachsen lassen
		_box_cache.clear()
	_box_cache[key] = sb
	return sb


static func title_font() -> Font:
	return load("res://assets/ui/fonts/%s" % ("Almendra-Bold.ttf" if stil == "glut" else "Cinzel.ttf"))


static func button(text: String, col: Color, font_size := 28, min_size := Vector2(0, 90)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_stylebox_override("normal", box(Color(col, 0.35), Color(col, 0.8)))
	b.add_theme_stylebox_override("hover", box(Color(col, 0.45), Color(col, 1.0)))
	b.add_theme_stylebox_override("pressed", box(Color(col, 0.7), Color.WHITE, 3))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", box(Color(0.25, 0.25, 0.25, 0.35), Color(0.5, 0.5, 0.5, 0.4)))
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.25))
	b.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.focus_mode = Control.FOCUS_NONE
	return b


## Spalte für Anzeigen und Menüs: höchstens so breit wie ein Hochformat-Bildschirm (3:4 der Höhe), mittig.
## Auf Breitbild-Monitoren (z. B. 21:9) rückt so alles zusammen statt an die Ränder.
static func column(vp: Vector2) -> Rect2:
	var w := minf(vp.x, vp.y * 0.75)
	return Rect2((vp.x - w) / 2.0, 0.0, w, vp.y)


## Vollbild-Menü auf die Spalte begrenzen: linker/rechter Abstand = Rand der Spalte + margin.
static func fit_column(ctrl: Control, margin: float) -> void:
	var col := column(ctrl.get_viewport_rect().size)
	ctrl.offset_left = col.position.x + margin
	ctrl.offset_right = -(col.position.x + margin)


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
	if font_size >= 30:
		l.add_theme_font_override("font", title_font())
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Kurzbeschreibung eines Skills für Karten/Details.
static func skill_text(id: String) -> String:
	var d: Dictionary = SkillData.DEFS[id]
	var kind := SkillData.type_name(id)
	if SkillData.is_aura(id):
		return "%s\n%s · %s · wirkt ständig\n%s" % [d["name"], kind, d.get("elem", ""), d["desc"]]
	return "%s\n%s · %s · %.1f s\n%s" % [d["name"], kind, d.get("elem", ""), SkillData.cast_time(id), d["desc"]]
