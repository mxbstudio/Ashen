## Karte eines Skills (16.12.) im Stil der Form-Karten: dunkle Hochformat-Karte mit hellem Rand, Max' Zeichen in der
## Farbe der Skillart, darunter Name und Stufe. Ohne Zeichen (z. B. Sichelhieb) steht nur der Name groß da.
class_name SkillCard
extends Control

var id := ""
var level := 1
var branch := ""
var top := ""     # kleine Zeile oben (Feldnummer, „NEU“)
var title := ""   # Name ohne Skill (Bonus beim Stufenaufstieg)


static func make(skill: String, lvl: int, br: String, min_size: Vector2, top_text := "") -> SkillCard:
	var c := SkillCard.new()
	c.id = skill
	c.level = lvl
	c.branch = br
	c.top = top_text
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
	var font := get_theme_default_font()
	var dim := Color(1, 1, 1, 0.45)
	if top != "":
		draw_string(font, card.position + Vector2(w * 0.1, w * 0.17), top, HORIZONTAL_ALIGNMENT_LEFT, -1, int(w * 0.1), dim)
	if id == "":
		draw_string(font, Vector2(card.position.x, card.get_center().y), title if title != "" else "empty",
				HORIZONTAL_ALIGNMENT_CENTER, w, int(w * 0.13), Color(0.92, 0.88, 0.82) if title != "" else dim)
		return
	var tex := SkillData.icon(id, branch)
	if tex:
		var s := w * 0.66
		var at := Vector2(card.get_center().x - s / 2.0, card.position.y + w * 0.17)
		var tint := SkillData.icon_tint(id)
		draw_texture_rect(tex, Rect2(at - Vector2(s, s) * 0.06, Vector2(s, s) * 1.12), false, Color(tint, 0.25))   # Glut
		draw_texture_rect(tex, Rect2(at, Vector2(s, s)), false, tint)
	var title := SkillData.short_with_level(id, level)
	var fs := int(w * (0.12 if tex else 0.15))
	fs = mini(fs, int(fs * w * 0.9 / maxf(1.0, font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)))
	var y := card.end.y - w * 0.24 if tex else card.get_center().y
	draw_string(font, Vector2(card.position.x, y), title, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(0.92, 0.88, 0.82))
	var br := SkillData.branch_name(id, branch)
	if br != "":
		var bs := mini(int(w * 0.09), int(w * 0.09 * w * 0.9 / maxf(1.0, font.get_string_size(br, HORIZONTAL_ALIGNMENT_LEFT, -1, int(w * 0.09)).x)))
		draw_string(font, Vector2(card.position.x, y + w * 0.12), br, HORIZONTAL_ALIGNMENT_CENTER, w, bs, dim)
