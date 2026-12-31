## Schwebende Schadenszahl über einem Getroffenen.
extends Label3D

var _t := 0.0
var _px := 0.0012                  # 60. Chat: schwere Treffer springen groß auf und setzen sich


func setup(amount: float, col: Color, small := false, big := false) -> void:
	add_to_group("no_photo")   # nicht auf dem Foto der Chronik
	text = str(roundi(amount))
	modulate = col
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	fixed_size = true
	font_size = 22 if small else (38 if big else 26)   # Rufe wie „hilft!“ klein; 60. Chat: normale Treffer ruhiger
	outline_size = 8 if small else 12
	if big:
		modulate = Color(1.0, 0.86, 0.68)
		_px = 0.0016
	pixel_size = _px * (1.8 if big else 1.0)
	outline_modulate = Color(0, 0, 0, 0.9)


func _process(delta: float) -> void:
	_t += delta
	pixel_size = lerpf(pixel_size, _px, minf(delta * 18.0, 1.0))
	position.y += delta * 1.5
	modulate.a = clampf(1.5 - _t * 1.8, 0.0, 1.0)
	if _t > 0.8:
		queue_free()
