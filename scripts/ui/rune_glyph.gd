## Zeichen einer Rune (eigene Striche aus rune_data.gd), im Code gezeichnet.
extends Control

var rune_id := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if not RuneData.DEFS.has(rune_id):
		return
	var col: Color = RuneData.TIER_COLORS[RuneData.tier(rune_id)]
	var s := minf(size.x, size.y)
	var off := (size - Vector2(s, s)) * 0.5 + Vector2(s, s) * 0.12
	var k := s * 0.76
	for st in RuneData.DEFS[rune_id]["glyph"]:
		draw_line(off + Vector2(st[0], st[1]) * k, off + Vector2(st[2], st[3]) * k, col, maxf(s * 0.09, 2.0), true)
