## Die Chronik am Laufende: eine Seite 1080 × 1920 (zugleich das Bild zum Teilen). Oben der beste Augenblick, darunter die
## Palisade (ein Pfahl je Nacht, so hoch, wie das Tor noch stand), wer das Tor hielt, wer fiel, und was ein Überlebender sagt.
class_name ChroniclePage
extends Control

const W := 1080.0
const H := 1920.0
const TITLE := preload("res://assets/ui/fonts/Ashen.otf")
const BODY := preload("res://assets/ui/fonts/Alegreya.ttf")
const PIC := Rect2(0, 0, W, 960)
const WALL := Rect2(80, 1066, W - 160, 270)
const BONE := Color(0.93, 0.89, 0.81)
const DIM := Color(0.62, 0.61, 0.60)
const EMBER := Color(1.0, 0.5, 0.18)
const RED := Color(0.86, 0.20, 0.13)

var d := {}                        # Chronicle.finish(): title, sub, nights, moment, holder, dead, quote, mask, picture
var t := 1.0:                      # Einblenden 0–1: Bild brennt sich frei, dann Nacht für Nacht, zuletzt die Namen
	set(v):
		t = v
		_pic.material.set_shader_parameter("burn", clampf(t / 0.25, 0.0, 1.0))
		_wall.material.set_shader_parameter("burn", clampf((t - 0.25) / 0.45, 0.0, 1.0))
		queue_redraw()
var _pic := TextureRect.new()
var _wall := ColorRect.new()


func _init() -> void:
	size = Vector2(W, H)
	for c in [_pic, _wall]:
		c.material = ShaderMaterial.new()
		c.show_behind_parent = true
		c.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(c)
	_pic.material.shader = load("res://shaders/chronik_bild.gdshader")
	_wall.material.shader = load("res://shaders/chronik_pfaehle.gdshader")
	_pic.position = PIC.position
	_pic.size = PIC.size
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_wall.position = WALL.position
	_wall.size = WALL.size


func show_run(run: Dictionary) -> void:
	d = run
	_pic.texture = d["picture"]
	var low := PackedFloat32Array()
	var mark := PackedFloat32Array()
	for n in d["nights"]:
		low.append(n["low"])
		mark.append(0.0 if n["held"] else 1.0)
	while low.size() < maxi(d["goal"], low.size()):
		low.append(-1.0)
		mark.append(0.0)
	_wall.material.set_shader_parameter("count", low.size())
	low.resize(64)
	mark.resize(64)
	_wall.material.set_shader_parameter("low", low)
	_wall.material.set_shader_parameter("mark", mark)
	_wall.material.set_shader_parameter("ratio", WALL.size.x / WALL.size.y)
	t = t


func _draw() -> void:
	if d.is_empty():
		return
	var a := smoothstep(0.1, 0.25, t)
	_text(TITLE, "ASHEN", Vector2(0, 62), 30, Color(BONE, 0.8 * a), 0, W, 10)
	_text(TITLE, d["title"].to_upper(), Vector2(0, 966), 78, Color(BONE if d["won"] else Color(0.93, 0.42, 0.30), a), 0, W, 5)
	_text(BODY, d["sub"], Vector2(0, 1020), 34, Color(DIM, a), 0, W)
	# Palisade: Zahlen und Tote unter den Pfählen
	var cnt := maxi(d["goal"], d["nights"].size())
	var step := WALL.size.x / cnt
	var shown := int(clampf((t - 0.25) / 0.45, 0.0, 1.0) * cnt)
	for i in range(d["nights"].size(), cnt if cnt <= 24 else 0):
		_text(TITLE, str(i + 2), Vector2(WALL.position.x + step * (i + 0.5) - 40, WALL.end.y + 34), 22, Color(DIM, 0.22 * a), 0, 80)
	for i in d["nights"].size():
		if i >= shown:
			break
		var n: Dictionary = d["nights"][i]
		var x: float = WALL.position.x + step * (i + 0.5)
		var y := WALL.end.y + 34
		if cnt <= 24 or int(n["n"]) % 5 == 0 or n["boss"] != "" and cnt < 40:
			_text(TITLE, str(int(n["n"])), Vector2(x - 40, y), 22, Color(RED, 1.0) if not n["held"] else (Color(EMBER, 0.95) if n["boss"] != "" else Color(DIM, 0.75)), 0, 80)
		if n["dead"] > 3:   # viele: ein Kreuz mit Zahl
			_cross(Vector2(x, y + 30))
			_text(TITLE, str(int(n["dead"])), Vector2(x - 40, y + 66), 22, RED, 0, 80)
			continue
		for k in mini(n["dead"], 3):   # je Toter ein Grabkreuz
			_cross(Vector2(x + (k - (mini(n["dead"], 3) - 1) * 0.5) * 14, y + 30))
	# Bester Augenblick: Unterschrift im Bild
	var b := smoothstep(0.72, 0.8, t)
	_text(BODY, d["moment"], Vector2(0, 770), 35, Color(BONE, b), 0, W)
	# Zwei Spalten
	b = smoothstep(0.78, 0.88, t)
	var top := 1500.0
	_text(TITLE, "HELD THE GATE", Vector2(80, top), 25, Color(EMBER, b), -1, 430, 3)
	_text(TITLE, d["holder"][0], Vector2(80, top + 56), 46, Color(BONE, b), -1, 430, 2)
	_block(d["holder"][1], Vector2(80, top + 98), 430, 30, Color(DIM, b))
	_text(TITLE, d["dead_title"].to_upper(), Vector2(566, top), 25, Color(RED if d["dead"].size() > 0 else EMBER, b), -1, 434, 3)
	var y0 := top + 52
	for e in d["dead"]:
		draw_string(BODY, Vector2(566, y0), e[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 33, Color(BONE, b))
		var w := BODY.get_string_size(e[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 33).x
		draw_string(BODY, Vector2(566 + (w + 12 if w > 0 else 0.0), y0), e[1], HORIZONTAL_ALIGNMENT_LEFT, 434 - w - 12, 28, Color(DIM, b))
		y0 += 41
	# Letztes Wort
	b = smoothstep(0.9, 1.0, t)
	if d["mask"]:
		var ms: Vector2 = Vector2(d["mask"].get_size()) * (150.0 / d["mask"].get_height())
		draw_texture_rect(d["mask"], Rect2(Vector2(80, 1728), ms), false, Color(Color.WHITE if d["won"] else Color(0.8, 0.74, 0.7), b))
		var q := "“%s”" % d["quote"][0]
		var qh := BODY.get_multiline_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, 774, 37).y
		_block(q, Vector2(226, 1794 - qh * 0.5 + 18), 774, 37, Color(BONE, b))
		_text(BODY, d["quote"][1], Vector2(226, 1794 + qh * 0.5 + 24), 28, Color(DIM, b), -1, 774)


func _text(f: Font, s: String, at: Vector2, px: int, c: Color, align: int, w: float, gap := 0) -> void:
	var v := f
	if gap > 0:
		v = FontVariation.new()
		v.base_font = f
		v.spacing_glyph = gap
	var sz := px
	while sz > 14 and v.get_string_size(s, 0, -1, sz).x > w:   # lange Namen: kleiner statt abgeschnitten
		sz -= 1
	draw_string(v, at + Vector2(0, 3), s, HORIZONTAL_ALIGNMENT_CENTER if align == 0 else HORIZONTAL_ALIGNMENT_LEFT, w, sz, Color(0, 0, 0, c.a * 0.8))
	draw_string(v, at, s, HORIZONTAL_ALIGNMENT_CENTER if align == 0 else HORIZONTAL_ALIGNMENT_LEFT, w, sz, c)


func _block(s: String, at: Vector2, w: float, px: int, c: Color) -> void:
	draw_multiline_string(BODY, at, s, HORIZONTAL_ALIGNMENT_LEFT, w, px, -1, c)


func _cross(p: Vector2) -> void:
	draw_line(p + Vector2(0, -10), p + Vector2(0, 11), RED, 3.0, true)
	draw_line(p + Vector2(-5, -4), p + Vector2(5, -4), RED, 2.5, true)
