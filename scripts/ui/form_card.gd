## Karte einer Reichweiten-Form (16.12., Kartendesign Max): dunkle Hochformat-Karte mit hellem Rand, die Waben in
## ihren Schadensfarben (Gelb, Orange, Rot, Lila), der Held als kleines Doppel-Sechseck. Wird aus FormPatterns
## gezeichnet – neue Formen und Stufen brauchen kein Bild. plain = Grundform: alle Waben in Glut-Orange.
class_name FormCard
extends Control

const HERO := Color(0.87, 0.32, 0.02)

var form := "ring"
var level := 1
var plain := false
var note := ""
var users := []   # Kampfschule (17.12.): eigene Skills, die die Form nutzen können – als Zeichen auf der Karte
var others := -1  # wie viele Skills sonst noch passen (-1 = Zeile ausblenden)


static func make(f: String, lvl: int, min_size: Vector2, is_plain := false, text := "") -> FormCard:
	var c := FormCard.new()
	c.form = f
	c.level = clampi(lvl, 1, 3)
	c.plain = is_plain
	c.note = text
	c.custom_minimum_size = min_size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _draw() -> void:
	var w := minf(size.x, size.y / 1.4)
	var card := Rect2((size.x - w) / 2.0, (size.y - w * 1.4) / 2.0, w, w * 1.4)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.13, 0.13)
	sb.set_corner_radius_all(int(w * 0.07))
	draw_style_box(sb, card)
	var frame := StyleBoxFlat.new()
	frame.draw_center = false
	frame.border_color = Color(0.62, 0.62, 0.62, 0.8)
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(int(w * 0.05))
	draw_style_box(frame, card.grow(-w * 0.04))
	# Waben in den oberen drei Vierteln, Held bei (0, 0)
	var pat: Array = FormPatterns.CELLS[form][level - 1]
	var pts := [Vector2.ZERO]
	for p in pat:
		pts.append(_px(p[0], p[1]))
	var lo: Vector2 = pts[0]
	var hi: Vector2 = pts[0]
	for p in pts:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var strip := 0.0 if others < 0 else w * 0.24   # Platz für die Zeichen-Zeile
	var area := Rect2(card.position + Vector2(w * 0.1, w * 0.12), Vector2(w * 0.8, w * 0.98 - strip))
	var s := minf(w * 0.11, minf(area.size.x / (hi.x - lo.x + 2.0), area.size.y / (hi.y - lo.y + sqrt(3.0))))
	var at := func(v: Vector2) -> Vector2: return area.get_center() + (v - (lo + hi) / 2.0) * s
	if form == "chain":   # Sprünge vom Helden von Ziel zu Ziel
		for i in pts.size() - 1:
			draw_line(at.call(pts[i]), at.call(pts[i + 1]), Color(0.6, 0.25, 0.07), maxf(1.0, s * 0.06))
	for i in pat.size():
		draw_colored_polygon(_hex(at.call(pts[i + 1]), s * 0.92), SkillData.TIER_COLORS[2 if plain else pat[i][2]])
	var h: Vector2 = at.call(Vector2.ZERO)
	draw_polyline(_hex(h, maxf(s * 0.2, 4.0), true), HERO, maxf(1.5, s * 0.06))
	draw_polyline(_hex(h, maxf(s * 0.08, 1.6), true), HERO, maxf(1.2, s * 0.05))
	var font := get_theme_default_font()
	if others >= 0:
		_draw_users(font, card, w)
	# Name und Stufe unten
	var title: String = SkillData.form_name(form) + ("" if plain else " " + SkillData.ROMAN[level])
	var fs := int(w * 0.11)
	fs = mini(fs, int(fs * w * 0.9 / maxf(1.0, font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)))
	draw_string(font, Vector2(card.position.x, card.end.y - w * 0.2), title, HORIZONTAL_ALIGNMENT_CENTER, w, fs,
			Color(0.92, 0.88, 0.82))
	if note != "":
		draw_string(font, Vector2(card.position.x, card.end.y - w * 0.08), note, HORIZONTAL_ALIGNMENT_CENTER, w,
				int(fs * 0.8), Color(1, 1, 1, 0.5))


## Zeichen der passenden eigenen Skills über dem Namen, dahinter „+N“ für die übrigen passenden Skills.
func _draw_users(font: Font, card: Rect2, w: float) -> void:
	var y := card.end.y - w * 0.5
	var ic := w * 0.2
	var fs := int(w * 0.075)
	var tail := "+%d" % others if others > 0 else ""
	if users.is_empty():
		tail = "none of your skills" + (" (+%d)" % others if others > 0 else "")
	var tw := font.get_string_size(tail, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if tail != "" else 0.0
	var x := card.get_center().x - (users.size() * ic + tw + (w * 0.03 if tail != "" and users.size() > 0 else 0.0)) / 2.0
	for id in users:
		var tex := SkillData.icon(id)
		var tint := SkillData.icon_tint(id)
		if tex:
			draw_texture_rect(tex, Rect2(Vector2(x, y), Vector2(ic, ic)), false, tint)
		else:
			draw_string(font, Vector2(x, y + ic * 0.65), SkillData.DEFS[id]["short"].left(2), HORIZONTAL_ALIGNMENT_CENTER, ic, fs, tint)
		x += ic
	if tail != "":
		draw_string(font, Vector2(x + (w * 0.03 if users.size() > 0 else 0.0), y + ic * 0.62), tail,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.5))


static func _px(q: int, r: int) -> Vector2:
	return Vector2(1.5 * q, sqrt(3.0) * (r + q / 2.0))


static func _hex(c: Vector2, r: float, closed := false) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in (7 if closed else 6):
		var a := TAU * i / 6.0
		out.append(c + Vector2(cos(a), sin(a)) * r)
	return out
