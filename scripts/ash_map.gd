## Aschekarte (24.12.): kleines Bild vom Boden rund um den Bildausschnitt für aschewelt.gdshader. R = Spuren und freie
## Erde (Fußabdrücke von Held, Bewohnern und Gegnern, Wege, Äcker), G = an Wänden hochgewehte Asche, B = weicher Schatten
## der Gebäude. Achsen wie die Lichtkarte; die Mitte springt in SNAP-Schritten, damit nichts flimmert.
class_name AshMap
extends SubViewport

const M_PER_PX := 0.045
const SNAP := 2.0
const TRACKS := 420              # so viele Fußabdrücke gleichzeitig (die ältesten fallen weg)
const FILL := 30.0               # s, bis neue Asche einen Abdruck wieder zugeweht hat
const STEP := 0.45               # m je Schritt
const CORNERS := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]

var center := Vector2.INF
var extent := Vector2.ONE

var _root := Node2D.new()
var _axis_r := Vector2.RIGHT
var _axis_f := Vector2.UP
var _wait := 0.0
var _now := 0.0
var _feet := {}                  # Figur -> [letzte Schrittstelle, linker Fuß]
var _tracks: Array[Array] = []   # [Stelle, Winkel, Größe, Zeit, Tiefe]
var _next := 0
var _stamp: ImageTexture


func _ready() -> void:
	disable_3d = true
	transparent_bg = true   # sonst füllt Godot mit Grau
	render_target_update_mode = UPDATE_DISABLED
	add_child(_root)
	var bodies := ShaderMaterial.new()
	bodies.shader = preload("res://shaders/ash_map_haus.gdshader")
	bodies.set_shader_parameter("noise_tex", preload("res://assets/look/rausch.png"))
	var ways := ShaderMaterial.new()
	ways.shader = preload("res://shaders/ash_map_weg.gdshader")
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_layer(bodies, _draw_bodies)
	_layer(ways, _draw_ways)
	_layer(add, _draw_tracks)
	_stamp = _make_stamp()


func _layer(m: Material, paint: Callable) -> void:
	var n := Node2D.new()
	n.material = m
	n.draw.connect(paint.bind(n))
	_root.add_child(n)


## Fußabdruck: weiche Mulde (R), ringsum ein flacher Wall (G). Nicht ganz bis zur Erde, sonst wirken die Ränder gestanzt.
func _make_stamp() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			img.set_pixel(x, y, Color(0.6 * exp(-d * d * 7.0) * smoothstep(1.0, 0.7, d), 0.07 * smoothstep(0.3, 0.65, d) * smoothstep(1.0, 0.65, d), 0.0))
	return ImageTexture.create_from_image(img)


## Von darkness.gd jedes Bild: Lage der Lichtkarte (Mitte, Achsen, Größe).
func follow(c: Vector2, right: Vector2, fwd: Vector2, size_m: Vector2, delta: float) -> void:
	_now += delta
	_wait -= delta
	_axis_r = right
	_axis_f = fwd
	var k := Vector2(snappedf(c.dot(right), SNAP), snappedf(c.dot(fwd), SNAP))
	var at := right * k.x + fwd * k.y
	var px: float = M_PER_PX * Config.eco(1.0, 1.6)
	var res := Vector2i(((size_m + Vector2.ONE * SNAP) / px / 32.0).ceil()) * 32
	if _wait > 0.0 and at == center and res == size:
		return
	_wait = Config.eco(0.1, 0.2)
	center = at
	size = res
	extent = Vector2(res) * px
	_root.transform = Transform2D(Vector2(right.x, -fwd.x) / px, Vector2(right.y, -fwd.y) / px, Vector2.ZERO)
	_root.position = Vector2(res) * 0.5 - _root.transform.basis_xform(center)
	_walk()
	for n in _root.get_children():
		n.queue_redraw()
	render_target_update_mode = UPDATE_ONCE


func _inside(p: Vector2, margin: float) -> bool:
	var d := p - center
	return absf(d.dot(_axis_r)) < extent.x * 0.5 + margin and absf(d.dot(_axis_f)) < extent.y * 0.5 + margin


## Wer im Bild ein Stück gelaufen ist, hinterlässt links und rechts Abdrücke.
func _walk() -> void:
	var seen := {}
	var hero := get_tree().get_first_node_in_group("player")
	for f in figures():
		var p := Vector2(f.global_position.x, f.global_position.z)
		var old: Array = _feet.get(f, [p, false])
		var way: Vector2 = p - old[0]
		var n := int(way.length() / STEP)
		if n > 12:   # versetzt (Heimweg, neu erschienen)
			old = [p, false]
			n = 0
		var dir := way.normalized()
		for i in n:
			old[0] += dir * STEP
			old[1] = not old[1]
			_press(old[0] + dir.orthogonal() * (0.13 if old[1] else -0.13), dir.angle(), Vector2(0.36, 0.23), 1.0 if f == hero else 0.55)
		seen[f] = old
	_feet = seen


func _press(p: Vector2, angle: float, half: Vector2, depth: float) -> void:
	var t := [p, angle, half, _now, depth]
	if _tracks.size() < TRACKS:
		_tracks.append(t)
	else:
		_tracks[_next] = t
		_next = (_next + 1) % TRACKS


## Alle Figuren im Bild, der Held zuerst.
func figures() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for g in ["player", "residents", "enemies"]:
		for f in get_tree().get_nodes_in_group(g):
			if f.is_visible_in_tree() and _inside(Vector2(f.global_position.x, f.global_position.z), 0.0):
				out.append(f)
	return out


func _draw_tracks(n: Node2D) -> void:
	for t in Outland.trails():   # Pfade zu den Wegmarken: ausgetreten
		_soft_line(n, t)
	for b in get_tree().get_nodes_in_group("buildings"):   # Äcker: umgegrabene Erde statt Asche
		if b.kind == "farm" and b.built and _inside(Vector2(b.global_position.x, b.global_position.z), 12.0):
			n.draw_set_transform(Vector2(b.global_position.x, b.global_position.z))
			for s in b.plots:
				var d := Vector2.from_angle(deg_to_rad(30.0 + 60.0 * s))
				var t := d.orthogonal() * tan(PI / 6.0)
				n.draw_colored_polygon(PackedVector2Array([(d - t) * Config.farm_yard, (d - t) * Config.yard_reach,
						(d + t) * Config.yard_reach, (d + t) * Config.farm_yard]), Color(0.9, 0, 0))
	for t in _tracks:
		var k: float = 1.0 - (_now - t[3]) / FILL
		if k > 0.0 and _inside(t[0], 1.0):
			n.draw_set_transform(t[0], t[1])
			n.draw_texture_rect(_stamp, Rect2(-t[2], t[2] * 2.0), false, Color(k, k, k) * 0.9 * t[4])
	n.draw_set_transform(Vector2.ZERO)


## Ausgetretener Pfad: in der Mitte am tiefsten, zu Rändern und Enden hin weich auslaufend.
func _soft_line(n: Node2D, t: PackedVector2Array) -> void:
	const PROFILE := [[-2.0, 0.0], [-1.3, 0.2], [-0.6, 0.68], [0.6, 0.68], [1.3, 0.2], [2.0, 0.0]]
	var side := PackedVector2Array()
	var last := t.size() - 1
	for i in t.size():
		side.append((t[mini(i + 1, last)] - t[maxi(i - 1, 0)]).normalized().orthogonal())
	for i in last:
		var from := minf(1.0, t[i].distance_to(t[0]) / 3.0) * minf(1.0, t[i].distance_to(t[last]) / 3.0)
		var to := minf(1.0, t[i + 1].distance_to(t[0]) / 3.0) * minf(1.0, t[i + 1].distance_to(t[last]) / 3.0)
		for k in PROFILE.size() - 1:
			var a: Array = PROFILE[k]
			var b: Array = PROFILE[k + 1]
			n.draw_polygon([t[i] + side[i] * a[0], t[i] + side[i] * b[0], t[i + 1] + side[i + 1] * b[0], t[i + 1] + side[i + 1] * a[0]],
					[Color(a[1] * from, 0, 0), Color(b[1] * from, 0, 0), Color(b[1] * to, 0, 0), Color(a[1] * to, 0, 0)])


func _draw_ways(n: Node2D) -> void:
	for w in get_tree().get_nodes_in_group("ways"):
		n.draw_texture_rect(w._tex, Rect2(w.origin + Vector2(w.global_position.x, w.global_position.z), Vector2(w.w, w.h) * w.cell), false)


func _draw_bodies(n: Node2D) -> void:
	for b in get_tree().get_nodes_in_group("buildings"):
		if b.built and b.shadow_radius() > 0.0:
			var foot := [b.footprint() * 0.5, 2.2]
			if is_instance_valid(b.look):
				foot = b.look.get_child(0).mesh.get_meta("fuss", foot)
			_body(n, b.global_position, foot[0], foot[1])
	for h in get_tree().get_nodes_in_group("huts"):
		_body(n, h.global_position, h.half_size(), 2.6)
	var reach := extent.length() * 0.5
	for r in Lights.occluders_around(center, reach):
		if not r.is_in_group("buildings"):
			var s: float = r.shadow_radius()
			_body(n, r.global_position, Vector2(s, s) * 0.8, s * 1.3)
	var forest := get_tree().get_first_node_in_group("forest")
	if forest:
		var trees := []
		forest.shadow_circles(center, reach, trees)
		for t in trees:
			_body(n, Vector3(t.x, 0, t.y), Vector2(0.2, 0.2), 0.0, 0.45)


func _body(n: Node2D, p: Vector3, half: Vector2, height: float, drift := 1.0) -> void:
	var c := Vector2(p.x, p.z)
	var cast := Vector2(1.434, -1.086) * height
	var lo := (-half).min(cast - half) - Vector2.ONE * 2.2
	var hi := half.max(cast + half) + Vector2.ONE * 2.2
	if not _inside(c, (hi - lo).length()):
		return
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for k in CORNERS:
		var q := Vector2(lo.x if k.x < 0 else hi.x, lo.y if k.y < 0 else hi.y)
		pts.append(c + q)
		uvs.append(q / 32.0 + Vector2.ONE * 0.5)
	n.draw_colored_polygon(pts, Color(half.x / 16.0, half.y / 16.0, height / 16.0, drift), uvs)
