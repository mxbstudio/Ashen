## Wegmarken und Torschlucht (21.12., Max: „Karte lesbar, einzigartig, düster“). Entwurf:
## https://claude.ai/artifact/VFiA5jmqpW3nB8JJRwTFGG
## - Torschlucht: zwei Basaltgrate vor dem Tor mit je einem Schleichpfad (Kollision, unter der Dunkelheit).
## - Zehn Wegmarken, mit eigener Silhouette und einer Akzentfarbe. Sie stehen über der Dunkelheits-Maske
##   (nachts als Silhouette im Mondlicht) und haben einen eigenen Schein (darkness._update_cold, nur Bild – Kriecher
##   ignorieren ihn).
## - Betritt der Held eine Zone, steht ihr Name kurz im Bild (hud.found); liegt eine Wegmarke außerhalb des Bildes,
##   schimmert ihre Farbe am Bildrand (shaders/randschein.gdshader).
## 22.12. (Max: Karte viel größer): zwei Ringe um das Tor, 195 m und 382 m – zwischen zwei Marken liegt mindestens eine
## halbe Minute Weg (6 m/s). An jeder steht ein Heimweg-Schrein (zones/home_shrine.gd).
## 22.12.: Bilder von Max (Midjourney Retexture, Vorlagen + Prompts im Projektordner look/karte/vorlagen/), freigestellt in
## assets/look/wegmarken/, als gemaltes Einzelstück (LookProp.make, over = über der Dunkelheit).
class_name Wegmarken
extends Node3D

const EMBER := Color(1.0, 0.45, 0.15)
const MOON := Color(0.6, 0.72, 1.0)
const BOG := Color(0.35, 1.0, 0.6)
const BLOOD := Color(0.9, 0.12, 0.08)

## Name, Gebiet, Mitte, Bild (assets/look/wegmarken/), Akzentfarbe, Bildbreite (m),
## Kollision [Versatz (x, z), Halbmesser]
const MARKS := [
	["The Gallows Oak", "West Hollow", Vector3(-194, 0, -29), "oak", EMBER, 9.85, [[Vector2.ZERO, 0.9]]],
	["The Fallen Watch", "East Grove", Vector3(194, 0, -29), "watch", MOON, 8.5, [[Vector2(-0.8, -0.8), 2.4]]],
	["The Three Sisters", "Middle Field", Vector3(92, 0, -184), "sisters", EMBER, 8.83, [[Vector2(-0.5, -0.5), 2.0]]],
	["The Drowned Stones", "Mushroom Bog", Vector3(-92, 0, -184), "stones", BOG, 10.61, []],
	["The Ribcage", "North Wood", Vector3(-284, 0, -268), "ribs", MOON, 10.11, [[Vector2(-1.5, 1.5), 1.2], [Vector2(1.5, -1.5), 1.2]]],
	["The Chimneys", "Ash Field", Vector3(-377, 0, -72), "chimneys", EMBER, 5.93, [[Vector2(-1.0, 0.2), 0.6], [Vector2(0.8, -0.9), 0.6], [Vector2(0.3, 1.2), 0.6]]],
	["The Crow Tree", "Crow Slope", Vector3(377, 0, -72), "crowtree", MOON, 9.65, [[Vector2.ZERO, 0.8]]],
	["The Ore Scar", "Grey Cliffs", Vector3(288, 0, -263), "ore", EMBER, 9.5, [[Vector2.ZERO, 2.8]]],
	["The Weeping Stelae", "Grove of the Dead", Vector3(112, 0, -377), "stelae", BOG, 9.95, []],
	["The Captain's Pyre", "The Captain's Arena", Vector3(-99, 0, -381), "pyre", BLOOD, 4.93, []],
]
const SPEARS := 10                 # Speere mit Bannern im Kreis um die Arena …
const SPEAR_R := 9.5               # … so weit von der Mitte
const SPEAR_W := 3.24              # Bildbreite eines Speers (m)
const STONES_R := 3.8              # Ertrunkene Steine: Kollision im Kreis
const TITLE_R := 11.0              # so nah: Name erscheint (einmal je Besuch) …
const TITLE_RESET := 20.0          # … wieder, wenn er sich so weit entfernt hatte
const EDGE_RANGE := 215.0          # Randschein bis so weit: am Tor und an jeder Marke sieht man die Richtung der nächsten
const DAY_TINT := 0.75              # Bildhelligkeit tags (die Welt liegt tags unter halber Dunkelheit) …
const NIGHT_TINT := 0.6             # … und nachts (nur Mond und Laterne)
const MOON_LIFT := 0.7              # nachts schwach selbst hell, damit die Silhouette lesbar bleibt

## Torschlucht: Grate als Linien (x, z), erst dort, wo die Mauer sie nicht mehr verdeckt (26.12., Max: direkt am Tor
## sah man sie nicht und lief nur dagegen).
const RIDGES := [
	[Vector2(-7.2, -24.6), Vector2(-9.5, -27.5), Vector2(-12.5, -31.0), Vector2(-16, -33.5)],
	[Vector2(8.8, -26.8), Vector2(10.6, -29), Vector2(13.0, -31.5), Vector2(16.5, -33.8)],
]
const RIDGE_CLEAR := 2.2           # so nah an einem Grat wächst nichts

var _rng := RandomNumberGenerator.new()
var _body := StaticBody3D.new()
var shrines: Array[HomeShrine] = []
var _mats: Array[ShaderMaterial] = []
var _places: Array[Node3D] = []     # alles, was zu einer Marke gehört; verschwindet mit ihr (unmaking.gd)
var _own := {}                     # Material -> Nummer der Marke
var _titled := {}                  # Index -> true, solange der Held in der Nähe war
var _edge_layer := CanvasLayer.new()
var _edge: ShaderMaterial
var _player: Node3D
var _fort: Node


func _ready() -> void:
	_rng.seed = 2112
	add_child(_body)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in RIDGES:
		_ridge(st, r)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Basalt.material()
	add_child(mi)
	for m in MARKS:
		var place := Node3D.new()
		add_child(place)
		_places.append(place)
		_own[prop(place, m[3], m[5], m[2])] = _places.size() - 1
		var hook := HoldLantern.new()
		hook.key = m[3]
		hook.position = m[2] + (Vector3(4.0, 0, 12.5) if m[3] == "pyre" else Vector3(-3.0, 0, 5.2))
		place.add_child(hook)
		var sh := HomeShrine.new()
		sh.position = m[2] + (Vector3(10.5, 0, 10.5) if m[3] == "pyre" else Vector3(5.2, 0, 2.2))
		place.add_child(sh)
		shrines.append(sh)
		for sd in m[6]:
			_solid(m[2] + Vector3(sd[0].x, 0, sd[0].y), sd[1])
		var n := Node3D.new()   # Schein in der Dunkelheit (darkness._update_cold)
		n.position = m[2] + Vector3(0, 0.5, 0)
		n.set_meta("r", 9.0 if m[3] == "pyre" else 7.0)
		n.set_meta("col", m[4])
		n.set_meta("k", 0.7)
		n.add_to_group("wegmarke")
		place.add_child(n)
	var stones: Vector3 = MARKS[3][2]
	for k in 6:
		var a := TAU * k / 6.0
		_solid(stones + Vector3(cos(a), 0, sin(a)) * STONES_R, 0.45)
		_places[3].add_child(glow(stones + Vector3(cos(a + 0.5), 0, sin(a + 0.5)) * 2.0 + Vector3(0, 0.5 + k * 0.12, 0), BOG, 1.5, 0.45))   # Irrlichter
	var arena: Vector3 = MARKS[9][2]
	_places[9].add_child(glow(arena + Vector3(0, 0.5, 0), BLOOD.lightened(0.3), 3.5, 0.6))   # Glut im Scheiterhaufen
	for k in SPEARS:
		var a := TAU * k / SPEARS + 0.3
		_own[prop(_places[9], "spear", SPEAR_W, arena + Vector3(cos(a), 0, sin(a)) * SPEAR_R, k % 2 == 1)] = 9
	_edge_layer.layer = 0
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge = ShaderMaterial.new()
	_edge.shader = preload("res://shaders/randschein.gdshader")
	rect.material = _edge
	_edge_layer.add_child(rect)
	add_child(_edge_layer)


func _process(_delta: float) -> void:
	_edge_layer.visible = not Lights.below
	if Lights.below:
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		_fort = get_tree().get_first_node_in_group("fortress")
		if _player == null:
			return
	var p := _player.global_position
	# Über der Maske gezeichnet: selbst so dunkel wie die Welt ringsum (tags halb, nachts Mondsilhouette)
	var night: float = _fort.night() if _fort else 1.0
	for i in _places.size():
		_places[i].visible = _gone(i) < 1.0
	for m in _mats:
		m.set_shader_parameter("tint", Vector3.ONE * lerpf(DAY_TINT, NIGHT_TINT, night))
		m.set_shader_parameter("moon_lift", MOON_LIFT * night)
		m.set_shader_parameter("gone", _gone(_own[m]) if _own.has(m) else 0.0)
	_titles(p)
	_edges(p)


## 0 … 1: Der Rand der Welt hat die Marke verschluckt.
func _gone(i: int) -> float:
	return smoothstep(-9.0, 3.0, Unmaking.lost_at(MARKS[i][2]))


## Gebietstitel: einmal je Besuch, groß der Name der Wegmarke, klein die Zone.
func _titles(p: Vector3) -> void:
	for i in MARKS.size():
		var d := Vector2(p.x - MARKS[i][2].x, p.z - MARKS[i][2].z).length()
		if d < TITLE_R and not _titled.has(i) and _places[i].visible:
			_titled[i] = true
			get_tree().call_group("hud", "found", MARKS[i][1], MARKS[i][0], MARKS[i][4])
		elif d > TITLE_RESET:
			_titled.erase(i)


## Randschein: die drei nächsten Wegmarken außerhalb des Bildes leuchten schwach am Rand in ihrer Richtung.
func _edges(p: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	var size := get_viewport().get_visible_rect().size
	var list := []
	if cam and Config.look_cold:
		for m in MARKS + Ruin.mark():
			var d: float = Vector2(p.x - m[2].x, p.z - m[2].z).length()
			if d > EDGE_RANGE or cam.is_position_behind(m[2]) or Unmaking.lost_at(m[2]) > 0.0:
				continue
			var sp := cam.unproject_position(m[2] + Vector3(0, 1.5, 0)) / size
			if sp.x > 0.0 and sp.x < 1.0 and sp.y > 0.0 and sp.y < 1.0:
				continue   # im Bild: dort zeigt sie sich selbst
			var k := 0.26 * (1.0 - smoothstep(EDGE_RANGE * 0.3, EDGE_RANGE, d) * 0.4)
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

## Gemaltes Bild über der Dunkelheit (auch für die kleinen Funde, outland.gd).
func prop(parent: Node3D, file: String, w: float, pos: Vector3, flip := false) -> ShaderMaterial:
	var n := LookProp.make("wegmarken/" + file, w, flip, Color(0.85, 0.85, 0.85), true, true)
	n.position = pos
	parent.add_child(n)
	var m: ShaderMaterial = (n.get_child(0) as MeshInstance3D).material_override
	if not m in _mats:
		_mats.append(m)
	return m


func _solid(pos: Vector3, r: float) -> void:
	var s := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = 3.0
	s.shape = c
	s.position = pos + Vector3(0, 1.5, 0)
	_body.add_child(s)


static func glow(pos: Vector3, col: Color, size: float, strength: float) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/glimmen.gdshader")
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("strength", strength)
	m.render_priority = Material.RENDER_PRIORITY_MIN + 3
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	return mi


## Grat der Torschlucht aus Basaltsäulen (am Tor niedrig, draußen höher).
func _ridge(st: SurfaceTool, pts: Array) -> void:
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := int(a.distance_to(b) / 0.8) + 1
		for j in n:
			var p := a.lerp(b, float(j) / n)
			var out := clampf(absf(p.y + 13.5) / 20.0, 0.0, 1.0)
			for k in 2:
				var c := p + Vector2(_rng.randf_range(-0.8, 0.8), _rng.randf_range(-0.8, 0.8))
				var r := _rng.randf_range(0.5, 0.85)
				var rim := PackedVector2Array()
				var off := _rng.randf() * TAU
				for e in 6:
					var ang := off + TAU * e / 6.0
					rim.append(c + Vector2(cos(ang), sin(ang)) * r * _rng.randf_range(0.85, 1.1))
				Basalt.column(st, rim, _rng.randf_range(0.9, 1.7) + out * _rng.randf_range(0.6, 1.6), _rng)
				_solid(Vector3(c.x, 0, c.y), r * 0.9)
