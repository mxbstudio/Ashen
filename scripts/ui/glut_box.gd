## Rahmen im Stil „Glutlinie“ (23.12., Max' Wahl): weiche Dunkelheit, die links und rechts ausläuft, darunter eine feine Linie;
## gedrückt steigt Glut von ihr auf. Fertige Zustände macht UiStyle.dress().
class_name GlutBox
extends StyleBox

var fill := Color(0.12, 0.125, 0.15, 0.88)
var line := Color.TRANSPARENT
var line_h := 1.5
var glow := Color.TRANSPARENT      # Glut, von der Linie aus nach oben auslaufend
var fade := Vector2(48, 48)        # Auslauf links/rechts in Einheiten (höchstens 18 % der Breite); 0 = harte Kante


func _init(margin := 12.0) -> void:
	set_content_margin_all(margin)


func _draw(ci: RID, r: Rect2) -> void:
	var a := r.position
	var b := r.end
	var x1 := a.x + minf(fade.x, r.size.x * 0.18)
	var x2 := b.x - minf(fade.y, r.size.x * 0.18)
	var out := Color(fill, 0.0)
	_quad(ci, a.x, x1, a.y, b.y, out, fill, out, fill)
	_quad(ci, x1, x2, a.y, b.y, fill, fill, fill, fill)
	_quad(ci, x2, b.x, a.y, b.y, fill, out, fill, out)
	var m := (a.x + b.x) / 2.0
	if glow.a > 0.0:
		var g0 := Color(glow, 0.0)
		var top := maxf(a.y, b.y - 90.0)
		RenderingServer.canvas_item_add_triangle_array(ci, PackedInt32Array([0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 5]),
				PackedVector2Array([Vector2(m, b.y), Vector2(a.x, b.y), Vector2(a.x, top), Vector2(m, top), Vector2(b.x, top), b]),
				PackedColorArray([glow, g0, g0, g0, g0, g0]))
	if line.a > 0.0:
		var l0 := Color(line, 0.0)
		_quad(ci, a.x, m, b.y - line_h, b.y, l0, line, l0, line)
		_quad(ci, m, b.x, b.y - line_h, b.y, line, l0, line, l0)


## Rechteck mit Farben oben links, oben rechts, unten links, unten rechts.
func _quad(ci: RID, x0: float, x1: float, y0: float, y1: float, tl: Color, tr: Color, bl: Color, br: Color) -> void:
	if x1 - x0 > 0.01:
		RenderingServer.canvas_item_add_polygon(ci, PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]),
				PackedColorArray([tl, tr, br, bl]))
