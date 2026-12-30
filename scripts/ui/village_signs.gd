## Zeichen im Dorf (30.12., Max: „Ich kenne mich irgendwann gar nicht mehr aus“). Jedes Gebäude außer den Wohnhäusern trägt ein
## rundes Zeichen (BuildingData.SIGNS), die Ringfarbe zeigt seine Aufgabe; fehlt ihm eine Zutat, glüht es rot und zeigt sie.
## Einen Namen hat nur das nächste Gebäude. Zoomt man im Dorf weit heraus (Config.village_view), wird daraus der Dorfblick: das
## Bild dunkler, alle Namen, was außerhalb liegt am Rand, ein Tipp öffnet das Gebäude-Menü.
extends Control

const R := 21.0                    # Halbmesser eines Zeichens nah am Helden …
const R_FAR := 25.0                # … und im Dorfblick
const BONE := Color(0.93, 0.89, 0.82)
const RED := Color(1, 0.28, 0.14)
const TAP := 16.0                  # so weit darf ein Finger beim Tippen wandern

@export var player: Node3D
@export var fortress: Node3D

var far := 0.0                     # 0 = nah, 1 = Dorfblick
var _off := {}                     # Gebäude -> so weit ist sein Zeichen vor den anderen ausgewichen
var _at := {}                      # Gebäude -> wo es gerade steht
var _icons := {}
var _label_t := 0.0
var _finger := -1
var _down := Vector2.ZERO
var _down_ms := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # auch beim Setzen (pausiert)
	for f in BuildingData.SIGNS.values().map(func(s): return s[0]) + ["symbole/build"]:
		_icons[f] = load("res://assets/ui/%s.svg" % f)


func _process(delta: float) -> void:
	var inside: bool = player.is_alive() and Hex.is_inside(player.global_position) and not Lights.below
	var goal := smoothstep(Config.village_view, Config.village_view + 4.0, Config.camera_width) * (1.0 - UiStyle.fight) if inside else 0.0
	far = move_toward(far, goal, delta * 4.0)
	visible = inside and (not get_tree().paused or _placing())
	_label_t -= delta
	if _label_t <= 0.0:
		_label_t = 0.25
		_names()
	if visible:
		_lay_out()
		queue_redraw()


func _placing() -> bool:
	return fortress.construction.placing != ""


## Schrift über den Gebäuden: nur Baustellen und das nächste Gebäude am Helden, im Dorfblick gar keine.
func _names() -> void:
	var best: Building = null
	var best_d := Config.label_near
	for b: Building in fortress.buildings:
		var d := b.global_position.distance_to(player.global_position)
		if b.built and BuildingData.SIGNS.has(b.kind) and d < best_d:
			best_d = d
			best = b
	var plain := far < 0.5 and not _placing()
	for b: Building in fortress.buildings:
		b.signs.show_name(plain and (b == best or not b.built))
		b.signs.show_wares(far < 0.5)


## Freier Teil des Bilds: unter der oberen Leiste, über den Knöpfen, links von Zoom und Daybreak.
func _room() -> Rect2:
	var top: float = get_tree().get_first_node_in_group("hud").top_end + R_FAR + 14.0
	var right := UiStyle.right_edge(size) - (R_FAR + 100.0 if UiStyle.is_phone() else 130.0)
	return Rect2(R_FAR + 30.0, top, right - R_FAR - 30.0, UiStyle.bottom(size) - 690.0 - top)


## Zeichen weichen einander und dem Helden aus. Der Versatz bleibt von Bild zu Bild erhalten, so gleiten sie ruhig an ihren Platz.
func _lay_out() -> void:
	var cam := get_viewport().get_camera_3d()
	var names := far > 0.5 or _placing()
	var edge := far > 0.5 and not _placing()
	var room := _room()
	var list: Array[Building] = []
	var ps := PackedVector2Array()
	var home := PackedVector2Array()
	for b: Building in fortress.buildings:
		if not BuildingData.SIGNS.has(b.kind) or not (b.built or names) or b == fortress.construction.moving:
			continue
		var p := cam.unproject_position(b.global_position + Vector3(0, b._label.position.y, 0))
		if edge:
			p = p.clamp(room.position, room.end)
		elif not Rect2(Vector2.ZERO, size).grow(R).has_point(p):
			continue
		elif b._label.visible:
			p.y -= R + 24.0            # über seinem Namen
		list.append(b)
		home.append(p)
		ps.append(p + _off.get(b, Vector2.ZERO) * 0.92)
	var gap := Vector2(108, 74) if names else Vector2(R, R) * 2.3
	var hero := cam.unproject_position(player.global_position + Vector3(0, 1.0, 0))
	for k in 3:
		for i in ps.size():
			for j in range(i + 1, ps.size()):
				var d := (ps[j] - ps[i]) / gap
				var l := d.length()
				if l < 1.0:
					var push := (d / l if l > 0.05 else Vector2.RIGHT.rotated(i)) * (1.0 - l) * 0.5 * gap
					ps[i] -= push
					ps[j] += push
			if not _placing() and not list[i]._label.visible:   # mit Name steht es schon weit genug oben
				var h := ps[i] - hero
				var free := R + 48.0
				if h.length() < free:
					ps[i] += (h.normalized() if h.length() > 1.0 else Vector2.UP) * (free - h.length())
			if edge:
				ps[i] = ps[i].clamp(room.position, room.end)
	_at.clear()
	_off.clear()
	for i in list.size():
		_at[list[i]] = ps[i]
		_off[list[i]] = ps[i] - home[i]


func _draw() -> void:
	var font := get_theme_default_font()
	var cam := get_viewport().get_camera_3d()
	var names := far > 0.5 or _placing()
	if far > 0.0 and not _placing():
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.012, 0.02, far * lerpf(0.42, 0.12, fortress.night())))   # nachts ist es schon dunkel
	var r := lerpf(R, R_FAR, far)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
	for b: Building in _at:
		if not is_instance_valid(b):
			continue
		var p: Vector2 = _at[b]
		var s: Array = BuildingData.SIGNS[b.kind]
		var col: Color = BuildingData.SIGN_COLORS[s[1]][1]
		var lack: bool = b.built and not b.lacking.is_empty()
		if names:                      # Faden zum Gebäude; liegt es außerhalb, zeigt eine Spitze hin
			var to := cam.unproject_position(b.global_position + Vector3(0, 1.5, 0))
			var d := (to - p).normalized()
			if Rect2(Vector2.ZERO, size).has_point(to):
				if p.distance_to(to) > r + 6.0:
					draw_line(p + d * r, to, Color(col, 0.5), 1.5, true)
					draw_circle(to, 2.5, col, true, -1, true)
			else:
				var side := d.orthogonal() * 7.0
				draw_colored_polygon(PackedVector2Array([p + d * (r + 13.0), p + d * (r + 3.0) + side, p + d * (r + 3.0) - side]), col)
		if lack:
			draw_circle(p, r + 5.0 + 4.0 * pulse, Color(RED, 0.22), true, -1, true)
		draw_circle(p, r, Color(0.03, 0.032, 0.04, 0.93), true, -1, true)
		draw_arc(p, r, 0, TAU, 40, RED if lack else Color(col, 1.0 if b.built else 0.35), 2.4 if lack else 1.8, true)
		if not b.built:
			draw_arc(p, r, -PI / 2.0, -PI / 2.0 + TAU * maxf(b.site_fraction(), 0.01), 40, UiStyle.EMBER, 3.0, true)
		var icon: Texture2D = _icons[s[0] if b.built else "symbole/build"] if not b.has_forge() else _icons["waren/werkzeug"]
		draw_texture_rect(icon, Rect2(p - Vector2.ONE * r * 0.64, Vector2.ONE * r * 1.28), false, BONE)
		if lack:
			var q := p + Vector2(r, -r) * 0.78
			draw_circle(q, 13.0, Color(0.2, 0.03, 0.02), true, -1, true)
			draw_arc(q, 13.0, 0, TAU, 24, RED, 1.6, true)
			draw_texture_rect(load(BuildingSigns.WARE_ICON % b.lacking[0]), Rect2(q - Vector2.ONE * 9.0, Vector2.ONE * 18.0), false)
		if names:
			_text(font, p + Vector2(0, r + 17.0), _short(b), 17, BONE if b.built else Color(BONE, 0.6))
	if far > 0.5 and not _placing():
		_legend(font)


func _legend(font: Font) -> void:
	var w := 0.0
	for c in BuildingData.SIGN_COLORS:
		w += font.get_string_size(c[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 48.0
	var x := (size.x - w) / 2.0 + 14.0
	var y := UiStyle.bottom(size) - 604.0
	for c in BuildingData.SIGN_COLORS:
		draw_circle(Vector2(x, y - 6.0), 7.0, c[1], true, -1, true)
		draw_string_outline(font, Vector2(x + 15.0, y), c[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 7, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(x + 15.0, y), c[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, BONE)
		x += font.get_string_size(c[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 48.0


func _text(font: Font, at: Vector2, t: String, px: int, c: Color) -> void:
	at.x -= font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2.0
	draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, Color(0, 0, 0, 0.85))
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)


static func _short(b: Building) -> String:
	var t := b.display_name().get_slice(" with ", 0)
	for cut in ["'s Hut", " Pit", " Barn", "Wooden ", "Iron ", "Forester's "]:
		t = t.replace(cut, "")
	return t


## Was gerade fehlt, als kurze Zeilen für die obere Leiste (hud.gd) – nur im Dorfblick.
func troubles() -> Array:
	if far < 0.5:
		return []
	var out := []
	for b: Building in fortress.buildings:
		if b.built and not b.lacking.is_empty():
			var t := "%s: no %s" % [_short(b), " and ".join(b.lacking.map(func(g): return Goods.name_of(g).to_lower()))]
			if not t in out:
				out.append(t)
	return out if out.size() < 4 else out.slice(0, 3) + ["and %d more" % (out.size() - 3)]


## Kurzer Tipp auf ein Zeichen. Der Finger bleibt für Joystick und Zoom frei (hier wird nichts verschluckt).
func _input(event: InputEvent) -> void:
	if not event is InputEventScreenTouch:
		return
	if event.pressed:
		_finger = event.index if _finger == -1 and visible and far > 0.5 and not get_tree().paused and not _on_button(event.position) else -2
		_down = event.position
		_down_ms = Time.get_ticks_msec()
		return
	var tap: bool = event.index == _finger and event.position.distance_to(_down) < TAP and Time.get_ticks_msec() - _down_ms < 400
	_finger = -1
	if not tap or get_tree().paused:
		return
	var best: Building = null
	var best_d := R_FAR + 14.0
	for b in _at:
		if is_instance_valid(b) and b.built and _at[b].distance_to(_down) < best_d:
			best_d = _at[b].distance_to(_down)
			best = b
	if best:
		get_node("../BuildingPanel").open(best)
		get_viewport().set_input_as_handled()


func _on_button(p: Vector2) -> bool:
	return get_tree().get_nodes_in_group("touch_blockers").any(func(c): return c.is_visible_in_tree() and c.get_global_rect().has_point(p))
