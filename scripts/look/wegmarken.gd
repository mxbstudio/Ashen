## Wegmarken und Torschlucht (21.12., Max: „Karte lesbar, einzigartig, düster“). Entwurf:
## https://claude.ai/artifact/VFiA5jmqpW3nB8JJRwTFGG
## - Torschlucht: zwei Basaltgrate vor dem Tor mit je einem Schleichpfad (Kollision, unter der Dunkelheit).
## - Zehn Wegmarken, je Zone eine, mit eigener Silhouette und einer Akzentfarbe. Sie stehen als Mondsilhouette über der
##   Dunkelheits-Maske und haben einen eigenen Schein (darkness._update_cold, nur Bild – Kriecher ignorieren ihn).
## - Betritt der Held eine Zone, steht ihr Name kurz im Bild (hud.found); liegt eine Wegmarke außerhalb des Bildes,
##   schimmert ihre Farbe am Bildrand (shaders/randschein.gdshader).
## Nur in Läufen ab Run.map_v 1 (Schneisen ändern die Reihenfolge der Bäume im Spielstand). Formen sind Platzhalter
## aus Basalt-Säulen und dem Baum-Generator, bis Max' Midjourney-Bilder kommen.
class_name Wegmarken
extends Node3D

const EMBER := Color(1.0, 0.45, 0.15)
const MOON := Color(0.6, 0.72, 1.0)
const BOG := Color(0.35, 1.0, 0.6)
const BLOOD := Color(0.9, 0.12, 0.08)

## name, Zone (ZoneDefs-id, "" = Arena), Mitte, Form, Akzentfarbe
const MARKS := [
	["The Gallows Oak", "west", Vector3(-19.5, 0, -26.5), "oak", EMBER],
	["The Fallen Watch", "east", Vector3(20.5, 0, -29.5), "watch", MOON],
	["The Three Sisters", "mitte", Vector3(-1.0, 0, -51.0), "sisters", EMBER],
	["The Drowned Stones", "moor", Vector3(-21.5, 0, -63.5), "stones", BOG],
	["The Ribcage", "north", Vector3(21.0, 0, -58.5), "ribs", MOON],
	["The Chimneys", "aschfeld", Vector3(-38.0, 0, -30.5), "chimneys", EMBER],
	["The Crow Tree", "kraehen", Vector3(37.0, 0, -35.0), "crowtree", MOON],
	["The Ore Scar", "klippen", Vector3(38.5, 0, -85.0), "ore", EMBER],
	["The Weeping Stelae", "totenhain", Vector3(-13.0, 0, -103.5), "stelae", BOG],
	["The Captain's Pyre", "", Vector3(0, 0, -80), "pyre", BLOOD],
]
const CLEAR_R := 5.0               # so weit um eine Wegmarke wächst kein Baum (Arena: frei durch den Steinkreis)
const TITLE_R := 11.0              # so nah: Name erscheint (einmal je Besuch) …
const TITLE_RESET := 20.0          # … wieder, wenn er sich so weit entfernt hatte
const EDGE_RANGE := 45.0           # Randschein für Wegmarken bis so weit weg

## Torschlucht: Grate als Linien (x, z); zwischen dem 1. und 2. sowie dem 3. und 4. liegt je ein Schleichpfad.
const RIDGES := [
	[Vector2(-3.6, -13.6), Vector2(-4.6, -17), Vector2(-5.6, -20.4)],
	[Vector2(-7.2, -24.6), Vector2(-9.5, -27.5), Vector2(-12.5, -31.0), Vector2(-16, -33.5)],
	[Vector2(3.6, -13.6), Vector2(4.6, -17), Vector2(5.8, -21.2), Vector2(6.8, -23.0)],
	[Vector2(8.8, -26.8), Vector2(10.6, -29), Vector2(13.0, -31.5), Vector2(16.5, -33.8)],
]
const RIDGE_CLEAR := 2.2           # Bäume/Felsen so nah an einem Grat fallen weg

var _rng := RandomNumberGenerator.new()
var _body := StaticBody3D.new()
var _moon_mats: Array[ShaderMaterial] = []
var _std_mats: Array[StandardMaterial3D] = []
var _titled := {}                  # Index -> true, solange der Held in der Nähe war
var _edge: ShaderMaterial
var _player: Node3D
var _fort: Node


## Liegt p so nah an einem Grat oder einer Wegmarke, dass dort kein Baum/Felsen stehen darf? (world.gd)
static func blocks(p: Vector3) -> bool:
	if Run.map_v < 1:
		return false
	var q := Vector2(p.x, p.z)
	for r in RIDGES:
		for i in r.size() - 1:
			if Geometry2D.get_closest_point_to_segment(q, r[i], r[i + 1]).distance_to(q) < RIDGE_CLEAR:
				return true
	for m in MARKS:
		if m[3] != "pyre" and p.distance_to(m[2]) < CLEAR_R:
			return true
	return false


func _ready() -> void:
	_rng.seed = 2112
	add_child(_body)
	var st := _st()
	for r in RIDGES:
		_ridge(st, r)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Basalt.material()
	add_child(mi)
	for m in MARKS:
		call("_" + m[3], m[2], m[4])
		var n := Node3D.new()   # Schein in der Dunkelheit (darkness._update_cold)
		n.position = m[2] + Vector3(0, 0.5, 0)
		n.set_meta("r", 9.0 if m[3] == "pyre" else 7.0)
		n.set_meta("col", m[4])
		n.set_meta("k", 0.7)
		n.add_to_group("wegmarke")
		add_child(n)
	var cl := CanvasLayer.new()
	cl.layer = 0
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge = ShaderMaterial.new()
	_edge.shader = preload("res://shaders/randschein.gdshader")
	rect.material = _edge
	cl.add_child(rect)
	add_child(cl)


func _process(_delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		_fort = get_tree().get_first_node_in_group("fortress")
		if _player == null:
			return
	var p := _player.global_position
	# Mond nachts kalt, tags gedämpft (die Welt ist tags auch nur halb hell)
	var night: float = _fort.night() if _fort else 1.0
	var mc := Color(0.62, 0.6, 0.56).lerp(Color(0.55, 0.62, 0.8), night)
	for m in _moon_mats:
		m.set_shader_parameter("hero_pos", p)
		m.set_shader_parameter("moon_col", mc)
	for m in _std_mats:
		m.albedo_color = m.get_meta("base") * Color(mc.r, mc.g, mc.b) * 1.8
	_titles(p)
	_edges(p)


## Gebietstitel: einmal je Besuch, groß der Name der Wegmarke, klein die Zone.
func _titles(p: Vector3) -> void:
	for i in MARKS.size():
		var d := Vector2(p.x - MARKS[i][2].x, p.z - MARKS[i][2].z).length()
		if d < TITLE_R and not _titled.has(i):
			_titled[i] = true
			var zone := "The Captain's Arena"
			for z in ZoneDefs.ZONES:
				if z["id"] == MARKS[i][1]:
					zone = z["name"]
			get_tree().call_group("hud", "found", zone, MARKS[i][0], MARKS[i][4])
		elif d > TITLE_RESET:
			_titled.erase(i)


## Randschein: die drei nächsten Wegmarken außerhalb des Bildes leuchten schwach am Rand in ihrer Richtung.
func _edges(p: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	var size := get_viewport().get_visible_rect().size
	var list := []
	if cam and Config.look_cold:
		for m in MARKS:
			var d: float = Vector2(p.x - m[2].x, p.z - m[2].z).length()
			if d > EDGE_RANGE or cam.is_position_behind(m[2]):
				continue
			var sp := cam.unproject_position(m[2] + Vector3(0, 1.5, 0)) / size
			if sp.x > 0.0 and sp.x < 1.0 and sp.y > 0.0 and sp.y < 1.0:
				continue   # im Bild: dort zeigt sie sich selbst
			var k := 0.26 * (1.0 - smoothstep(EDGE_RANGE * 0.5, EDGE_RANGE, d))
			list.append([d, Vector2(clampf(sp.x, -0.04, 1.04), clampf(sp.y, -0.06, 1.06)), k, m[4]])
	list.sort_custom(func(a, b): return a[0] < b[0])
	var spots: Array[Vector4] = []
	var cols: Array[Color] = []
	for i in 3:
		if i < list.size():
			spots.append(Vector4(list[i][1].x, list[i][1].y, list[i][2], 0.3))
			cols.append(list[i][3])
		else:
			spots.append(Vector4.ZERO)
			cols.append(Color.BLACK)
	_edge.set_shader_parameter("spot", spots)
	_edge.set_shader_parameter("col", cols)


# --- Bausteine -----------------------------------------------------------------------------------------------

func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _rim(c: Vector2, r: float, corners := 6, flat := 1.0) -> PackedVector2Array:
	var rim := PackedVector2Array()
	var off := _rng.randf() * TAU
	for j in corners:
		var a := off + TAU * j / corners
		rim.append(c + Vector2(cos(a), sin(a) * flat) * r * _rng.randf_range(0.85, 1.1))
	return rim


## Säule (Basalt.column) mit beliebiger Lage: xf dreht/verschiebt sie (stehend: nur Verschiebung).
func _column(st: SurfaceTool, rim: PackedVector2Array, h: float, xf := Transform3D.IDENTITY) -> void:
	if xf == Transform3D.IDENTITY:
		Basalt.column(st, rim, h, _rng)
		return
	var tmp := _st()
	Basalt.column(tmp, rim, h, _rng)
	st.append_from(tmp.commit(), 0, xf)


func _solid(pos: Vector3, r: float) -> void:
	var s := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = 3.0
	s.shape = c
	s.position = pos + Vector3(0, 1.5, 0)
	_body.add_child(s)


## Mesh über der Dunkelheit: Basalt im Mondlicht (accent = Mitte des eigenen Scheins).
func _moon_mesh(st: SurfaceTool, accent: Vector3, col: Color, hole := 2.2) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/basalt_mond.gdshader")
	m.set_shader_parameter("side_tex", preload("res://assets/look/basalt_seite.png"))
	m.set_shader_parameter("top_tex", preload("res://assets/look/basalt_kopf.png"))
	m.set_shader_parameter("accent_pos", accent)
	m.set_shader_parameter("accent_col", col)
	m.set_shader_parameter("hole_r", hole)
	m.render_priority = Material.RENDER_PRIORITY_MIN + 2
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_moon_mats.append(m)
	add_child(mi)


## Holz, Knochen, Eisen über der Dunkelheit (Farbe aus den Eckpunkten mal base, Mondfarbe kommt in _process dazu).
func _moon_std(base: Color, vertex := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = vertex
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = Material.RENDER_PRIORITY_MIN + 2
	m.set_meta("base", base)
	m.albedo_color = base
	_std_mats.append(m)
	return m


func _add(mesh: Mesh, mat: Material, xf := Transform3D.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _glow(pos: Vector3, col: Color, size: float, strength: float) -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/glimmen.gdshader")
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("strength", strength)
	m.render_priority = Material.RENDER_PRIORITY_MIN + 3
	_add(q, m, Transform3D(Basis(), pos))


func _tree(pos: Vector3, seed_v: int, s: Vector3, base: Color) -> void:
	var tm := TreeMesh.build(seed_v)
	_add(tm, _moon_std(base), Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(s), pos))
	_solid(pos, 0.6 * s.x)


# --- Torschlucht ---------------------------------------------------------------------------------------------

func _ridge(st: SurfaceTool, pts: Array) -> void:
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := int(a.distance_to(b) / 0.8) + 1
		for j in n:
			var p := a.lerp(b, float(j) / n)
			var out := clampf(absf(p.y + 13.5) / 20.0, 0.0, 1.0)   # am Tor niedrig, draußen höher
			for k in 2:
				var c := p + Vector2(_rng.randf_range(-0.8, 0.8), _rng.randf_range(-0.8, 0.8))
				var r := _rng.randf_range(0.5, 0.85)
				_column(st, _rim(c, r), _rng.randf_range(0.9, 1.7) + out * _rng.randf_range(0.6, 1.6))
				_solid(Vector3(c.x, 0, c.y), r * 0.9)


# --- Die zehn Wegmarken ----------------------------------------------------------------------------------------

func _oak(c: Vector3, col: Color) -> void:
	_tree(c, 913, Vector3(2.6, 2.1, 2.6), Color(1, 1, 1))
	var iron := _moon_std(Color(0.16, 0.15, 0.15), false)
	for e in [[Vector3(-2.0, 0, 0.6), 3.6], [Vector3(1.7, 0, -0.9), 4.3], [Vector3(0.5, 0, 2.0), 3.0]]:
		var at: Vector3 = c + e[0]
		var y: float = e[1]
		var chain := BoxMesh.new()
		chain.size = Vector3(0.03, 1.4, 0.03)
		_add(chain, iron, Transform3D(Basis(), at + Vector3(0, y + 1.45, 0)))
		var cage := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).rotated(Vector3.FORWARD, _rng.randf_range(-0.12, 0.12)),
				at + Vector3(0, y, 0))
		var bar := BoxMesh.new()
		bar.size = Vector3(0.035, 1.5, 0.035)
		for k in 8:
			var a := TAU * k / 8.0
			_add(bar, iron, cage * Transform3D(Basis(), Vector3(cos(a) * 0.45, 0, sin(a) * 0.45)))
		var ring := TorusMesh.new()
		ring.inner_radius = 0.42
		ring.outer_radius = 0.48
		for yy in [-0.75, 0.75]:
			_add(ring, iron, cage * Transform3D(Basis(), Vector3(0, yy, 0)))
	_glow(c + Vector3(1.7, 4.0, -0.9), col, 1.3, 0.8)   # Kerzenstummel im Käfig


func _watch(c: Vector3, col: Color) -> void:
	var st := _st()
	for k in 12:   # Turmstumpf: geschlossener Ring aus Säulen, nach einer Seite abgebrochen
		var a := TAU * k / 12.0
		var p := Vector2(c.x, c.z) + Vector2(cos(a), sin(a)) * 2.2
		_column(st, _rim(p, 0.68), lerpf(4.5, 0.8, absf(sin(a * 0.5))) * _rng.randf_range(0.8, 1.1))
	_solid(c, 2.6)
	for k in 4:   # herausgefallene Steine liegen im Gras
		var a := -1.0 + k * 0.28   # nach Nordosten gekippt (weg von den Pilzstellen)
		var p := c + Vector3(cos(a), 0, sin(a)) * (3.6 + k * 1.1)
		var xf := Transform3D(Basis(Vector3.UP, a).rotated(Vector3(sin(a), 0, -cos(a)), PI * 0.5), p + Vector3(0, 0.4, 0))
		_column(st, _rim(Vector2.ZERO, 0.45, 4), _rng.randf_range(1.0, 1.8), xf)
	_moon_mesh(st, c + Vector3(0, 1.0, 0), col)


func _sisters(c: Vector3, col: Color) -> void:
	var st := _st()
	var q := Vector2(c.x, c.z)
	for e in [[Vector2(-1.6, 0.6), 1.3, 7.0], [Vector2(1.3, -1.0), 1.1, 5.2], [Vector2(1.2, 1.8), 0.9, 3.4]]:
		_column(st, _rim(q + e[0], e[1]), e[2])
		_solid(Vector3(q.x + e[0].x, 0, q.y + e[0].y), e[1])
	for k in 7:   # Trümmer am Fuß
		var a := _rng.randf() * TAU
		_column(st, _rim(q + Vector2(cos(a), sin(a)) * _rng.randf_range(2.6, 3.4), _rng.randf_range(0.35, 0.6)),
				_rng.randf_range(0.3, 1.0))
	_moon_mesh(st, c + Vector3(0, 0.4, 0.3), col)
	_glow(c + Vector3(0, 0.3, 0.3), col, 3.0, 0.9)


func _stones(c: Vector3, col: Color) -> void:
	var st := _st()
	for k in 7:
		if k == 3:
			continue   # einer fehlt
		var a := TAU * k / 7.0
		var p := Vector2(c.x, c.z) + Vector2(cos(a), sin(a)) * 4.0
		var r := _rng.randf_range(0.45, 0.6)
		_column(st, _rim(p, r), _rng.randf_range(1.4, 2.6))
		_solid(Vector3(p.x, 0, p.y), r)
	_moon_mesh(st, c + Vector3(0, 0.8, 0), col)
	for k in 4:   # Irrlichter
		var a := TAU * k / 4.0 + 0.4
		_glow(c + Vector3(cos(a) * 2.2, 0.5 + k * 0.15, sin(a) * 2.2), col, 1.6, 0.55)
	_glow(c + Vector3(0, 0.3, 0), col, 6.0, 0.3)


func _ribs(c: Vector3, _col: Color) -> void:
	var st := _st()
	var spine := []
	var rads := []
	for i in 9:   # Rückgrat, halb im Boden
		spine.append(c + Vector3(-4.0 + i, 0.3 + sin(i * 0.4) * 0.5, 0))
		rads.append(0.22)
	TreeMesh._tube(st, spine, rads, 5, _rng, 0.1)
	for i in 6:   # Rippenpaare: Bögen, die sich oben fast treffen
		var x := -2.6 + i * 0.95
		var h := 3.6 - absf(i - 2.5) * 0.45
		for s in [-1.0, 1.0]:
			var pts := []
			var rr := []
			for k in 7:
				var t := k / 6.0
				pts.append(c + Vector3(x + t * 0.3, 0.4 + sin(t * PI * 0.92) * h, s * (0.3 + sin(t * PI * 0.5) * 2.0 - t * t * 0.9)))
				rr.append(lerpf(0.16, 0.05, t))
			TreeMesh._tube(st, pts, rr, 4, _rng, 0.05)
	st.generate_normals()
	_add(st.commit(), _moon_std(Color(1.15, 1.05, 0.9)))
	_solid(c + Vector3(-2.5, 0, 0), 1.0)
	_solid(c + Vector3(2.5, 0, 0), 1.0)


func _chimneys(c: Vector3, col: Color) -> void:
	var st := _st()
	for e in [[Vector2(-1.8, 0.8), 4.6], [Vector2(1.2, -1.4), 3.4], [Vector2(2.0, 1.9), 2.2]]:
		var p: Vector2 = Vector2(c.x, c.z) + e[0]
		_column(st, _rim(p, 0.75, 4), e[1])
		_solid(Vector3(p.x, 0, p.y), 0.7)
	_moon_mesh(st, c + Vector3(-1.8, 4.6, 0.8), col)
	_glow(c + Vector3(-1.8, 4.7, 0.8), col, 1.4, 0.6)   # glimmt noch oben im Schlot


func _crowtree(c: Vector3, _col: Color) -> void:
	_tree(c, 457, Vector3(2.2, 2.0, 2.2), Color(0.45, 0.45, 0.5))
	var crow := PrismMesh.new()   # Platzhalter: hockende Krähen als dunkle Keile in der Krone
	crow.size = Vector3(0.22, 0.3, 0.4)
	var black := _moon_std(Color(0.05, 0.05, 0.06), false)
	for k in 14:
		var a := _rng.randf() * TAU
		var p := c + Vector3(cos(a) * _rng.randf_range(0.8, 3.2), _rng.randf_range(4.0, 7.5), sin(a) * _rng.randf_range(0.8, 3.2))
		_add(crow, black, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), p))


func _ore(c: Vector3, col: Color) -> void:
	var st := _st()
	var q := Vector2(c.x, c.z)
	for k in 11:
		var a := _rng.randf() * TAU
		var p := q + Vector2(cos(a), sin(a)) * _rng.randf_range(0.0, 2.6)
		_column(st, _rim(p, _rng.randf_range(0.6, 1.0)), _rng.randf_range(1.5, 4.2))
	_solid(c, 2.8)
	_moon_mesh(st, c + Vector3(0.3, 1.2, 1.0), col, 2.6)
	for k in 4:   # glühende Erzader im Spalt
		_glow(c + Vector3(-1.2 + k * 0.8, 0.6 + k * 0.4, 1.6 - k * 0.3), col, 1.4, 0.7)


func _stelae(c: Vector3, col: Color) -> void:
	var st := _st()
	for row in 3:
		for k in 4:
			var p := c + Vector3(-3.0 + k * 2.0 + _rng.randf_range(-0.3, 0.3), 0, -2.0 + row * 2.0)
			var tilt := Basis(Vector3.RIGHT, _rng.randf_range(-0.2, 0.2)).rotated(Vector3.FORWARD, _rng.randf_range(-0.15, 0.15))
			_column(st, _rim(Vector2.ZERO, 0.42, 4, 0.3), _rng.randf_range(1.0, 1.7), Transform3D(tilt, p))
			_solid(p, 0.35)
	_moon_mesh(st, c + Vector3(0, 0.6, 0), col, 1.6)
	_glow(c + Vector3(0, 0.6, 0), col, 5.0, 0.25)


func _pyre(c: Vector3, col: Color) -> void:
	var wood := _moon_std(Color(1.7, 1.35, 1.15))
	var st := _st()
	for k in 7:   # Scheiterhaufen: Scheite kreuz und quer (keine Kollision – hier kämpft der Hauptmann)
		var a := _rng.randf() * PI
		var d := Vector3(cos(a), 0, sin(a))
		TreeMesh._tube(st, [c - d * 1.3 + Vector3(0, 0.2 + k * 0.12, 0), c + d * 1.3 + Vector3(0, 0.2 + k * 0.12, 0)],
				[0.14, 0.12], 5, _rng, 0.1)
	var cloth := _moon_std(Color(0.55, 0.06, 0.04), false)
	var flag := QuadMesh.new()
	flag.size = Vector2(0.8, 1.6)
	for k in 10:   # Speere mit zerfetzten Bannern im Kreis um die Arena
		var a := TAU * k / 10.0 + 0.3
		var p := c + Vector3(cos(a), 0, sin(a)) * 9.5
		var tip := p + Vector3(cos(a) * 0.5, 4.2, sin(a) * 0.5)
		TreeMesh._tube(st, [p, tip], [0.09, 0.04], 5, _rng, 0.0)
		if k % 2 == 0:
			_add(flag, cloth, Transform3D(Basis(Vector3.UP, a + PI * 0.5).rotated(Vector3.UP, 0.2), tip - Vector3(0, 0.9, 0)))
	st.generate_normals()
	_add(st.commit(), wood)
	_glow(c + Vector3(0, 0.6, 0), col, 4.0, 0.7)
