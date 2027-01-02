## Karte der Gruft (25.12., Max): liegt durchsichtig um den Helden, ausgerichtet wie das Bild. Gezeigt wird, wo er schon war
## (GruftBau.seen); wo eine Kante fehlt, geht es weiter. An und aus: Knopf am rechten Rand oder Taste M.
extends Control

const PX := 20.0                   # Bildpunkte je Meter
const FLAT := 0.62                 # Boden schräg von oben gesehen
const LINE := Color(0.93, 0.85, 0.7, 0.75)
const FILL := Color(0.62, 0.66, 0.78, 0.13)

var gruft: Gruft

var _button: Button
var _shape: Node2D                 # Grundriss, wird nur neu gezeichnet, wenn mehr entdeckt ist
var _drawn := -1
var _mesh: ArrayMesh


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shape = Node2D.new()
	_shape.show_behind_parent = true
	_shape.draw.connect(_draw_shape)
	add_child(_shape)
	_button = UiStyle.icon_button("map")
	_button.custom_minimum_size = Vector2(72, 72)
	_button.pressed.connect(_toggle)
	add_child(_button)


func _toggle() -> void:
	Config.crypt_map = not Config.crypt_map
	Config.keep_as_default("crypt_map")
	Config.save_settings({"sfx": Sfx.volume_db})


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("crypt_map") and _button.visible:
		_toggle()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	var on: bool = gruft.plan() != null and not get_tree().paused
	if _button.visible != on:   # nur bei Bedarf ändern, sonst geht ein Fingertipp verloren
		_button.visible = on
	_button.size = _button.custom_minimum_size
	_button.position = Vector2(UiStyle.right_edge(size) - 72 - 16, size.y * 0.30 - 84)   # über dem Zoom
	_button.modulate.a = 1.0 if Config.crypt_map else 0.5
	_shape.visible = on and Config.crypt_map
	queue_redraw()
	if not _shape.visible:
		return
	var seen := gruft.plan().seen.size()
	if _drawn != seen:
		_drawn = seen
		_shape.queue_redraw()
	_shape.transform = _view()


## Von Metern (Grundriss) ins Bild: gedreht wie die Kamera, der Held bleibt an seiner Stelle.
func _view() -> Transform2D:
	var cam := get_viewport().get_camera_3d()
	var right := Vector2(cam.global_basis.x.x, cam.global_basis.x.z).normalized()
	var down := right.orthogonal() * -1.0
	var t := Transform2D(Vector2(right.x, down.x * FLAT) * PX, Vector2(right.y, down.y * FLAT) * PX, Vector2.ZERO)
	t.origin = cam.unproject_position(gruft.hero_at()) - t * gruft.hero_on_plan()
	return t


func _draw_shape() -> void:
	var plan := gruft.plan()
	if plan == null or plan.seen.is_empty():
		return
	var at := {}      # Ecke (gerundet) -> Stelle
	var next := {}    # Ecke am Rand -> Nachbarecken
	var walls := []   # Paare von Ecken
	var hexes := []
	for t: Vector2i in plan.seen:
		var c := GruftBau._ctr(t)
		var around := GruftBau._around(t)
		var keys := range(6).map(func(k): return Vector2i(((c + GruftBau.corner(k)) * 20.0).round()))
		for k in 6:
			at[keys[k]] = c + GruftBau.corner(k)
			var b: Vector2i = keys[(k + 1) % 6]
			if not plan.floor_tiles.has(around[GruftBau.SIDE[k]]):
				walls.append([keys[k], b])
				next.get_or_add(keys[k], []).append(b)
				next.get_or_add(b, []).append(keys[k])
		hexes.append([c, keys])
	for i in 4:       # die Zacken der Platten glätten
		var old := at.duplicate()
		for key in next:
			if next[key].size() == 2:
				at[key] = (old[key] * 2.0 + old[next[key][0]] + old[next[key][1]]) / 4.0
	var tris := PackedVector3Array()
	for h in hexes:
		for k in 6:
			for v: Vector2 in [h[0], at[h[1][k]], at[h[1][(k + 1) % 6]]]:
				tris.append(Vector3(v.x, v.y, 0.0))
	var lines := PackedVector2Array()
	for w in walls:
		lines.append(at[w[0]])
		lines.append(at[w[1]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = tris
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_shape.draw_mesh(_mesh, null, Transform2D.IDENTITY, FILL)
	if not lines.is_empty():
		_shape.draw_multiline(lines, Color(0, 0, 0, 0.45), 0.42)
		_shape.draw_multiline(lines, LINE, 0.2)


func _draw() -> void:
	if not _shape.visible:
		return
	var view := _view()
	for m in gruft.marks():
		var p: Vector2 = view * (m[0] as Vector2)
		if m[1] == "glass":
			_sign(p, Vector2(7, 11), m[2])
		elif m[1] == "stairs":   # Winkel nach unten
			for i in 2:
				var q := p + Vector2(0, i * 9 - 7)
				draw_polyline([q + Vector2(-10, -4), q + Vector2(0, 5), q + Vector2(10, -4)], Color(0, 0, 0, 0.6), 8.0)
				draw_polyline([q + Vector2(-10, -4), q + Vector2(0, 5), q + Vector2(10, -4)], m[2], 4.0)
		else:
			draw_circle(p, 9.0, Color(0, 0, 0, 0.6))
			draw_circle(p, 6.0, m[2])
	_sign(view * gruft.hero_on_plan(), Vector2(6, 6), Color(1, 1, 1, 0.9))


func _sign(p: Vector2, r: Vector2, col: Color) -> void:
	for e in [[r + Vector2(3, 3), Color(0, 0, 0, 0.6)], [r, col]]:
		draw_colored_polygon(PackedVector2Array([p - Vector2(0, e[0].y), p + Vector2(e[0].x, 0), p + Vector2(0, e[0].y), p - Vector2(e[0].x, 0)]), e[1])
