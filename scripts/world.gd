## Die Spielwelt: Boden, die riesige Mauer mit dem großen Tor, das Lager dahinter, das dunkle Gebiet davor,
## Ruinen, Felsen und tote Bäume. Alles aus einfachen Formen, im Code erzeugt.
##
## Karte (von oben, x nach rechts, z nach unten):
##   z = +26 … -10,5 : das Lager am Fuß der Mauer (60 m breit) mit dem Feuer bei (0, 0)
##   z = -10,5 … -13,5: die Mauer (Basalt-Klippe, 3 m dick, 100 m hoch, läuft über die ganze Breite), Tor bei x = 0
##   z = -13,5 … -116 : das Gebiet draußen (96 m breit; 21. Chat: vorher 60 m breit und bis -92)
extends Node3D

const FIRE_POS := Vector3(0, 0, 5.088)   # 34. Chat (Max): Lagerfeuer in einer Wabe mit vollem Ring leerer Waben (Festring) – auch in main.tscn (Fire, Held)
const FORT_HALF := 12.0            # alter Festungskern (Gebäude, Häuser) – x und z von -12 bis +12
const GATE_WIDTH := 6.0            # großer Durchgang
const WALL_Z := -12.0              # Mitte der Mauer
const WALL_THICK := 3.0
const WALL_HEIGHT := 100.0         # 37. Chat (Max): Basalt-Klippe, ihr oberes Ende sieht man nie …
const WALL_BLOCK_HEIGHT := 3.0     # … Kollision und Sichtlinien nur so hoch
const WALL_CUT := 7.5              # so hoch bleibt die Klippe stehen, solange der Held draußen ist (sonst verdeckt sie alles)
const WALL_REACH := 84.0           # so weit läuft die Mauer sichtbar nach links und rechts
const WALL_COL_MIN := 0.6          # Säulen so breit (m) …
const WALL_COL_MAX := 2.0          # … bis so breit
const CAMP_MAX_Z := 46.0           # Südrand des Lagers (16. Chat, Wunsch Max: 20 m tiefer, vorher 26)
const CAMP_HALF_X := 48.0          # Lager reicht seitlich bis x = ±48 (Wunsch Max 30.11.: mehr Platz zum Bauen; vorher ±30)
const OUT_MIN := Vector2(-48, -116) # Außengebiet (x, z) – 21. Chat (Wunsch Max: Karte größer), vorher (-30, -92)
const OUT_MAX := Vector2(48, -12)
const OLD_OUT := Vector2(29.5, -91.5)  # bis hierher reichte das alte Gebiet (|x|, z) – dort bleibt der Wald, wie er war
const MID_POS := Vector3(0, 0, -50)   # Fackelplatz Mittelfeld (früher Leuchtfeuer)
const BOSS_POS := Vector3(0, 0, -80)

const ResourceScript := preload("res://scripts/resource_node.gd")
const TorchScript := preload("res://scripts/zones/torch_post.gd")
const ForestScript := preload("res://scripts/forest.gd")
const RockScript := preload("res://scripts/rock_node.gd")
const DepotScript := preload("res://scripts/zones/depot.gd")

var _rock_mat := StandardMaterial3D.new()
var _wall_mat: ShaderMaterial
var _wall_cut := WALL_HEIGHT       # gerade sichtbare Höhe der Klippe
var _player: Node3D


func _ready() -> void:
	add_to_group("world")
	_rock_mat.albedo_color = Color(0.32, 0.3, 0.3)
	_make_ground()
	_make_bounds()
	_make_great_wall()
	_make_ruins()
	_make_water()
	_make_resources()
	_make_torches()
	_make_depots()
	_make_obstacles()
	# 31. Chat (FPS): Mauerstücke, Tortürme und Ruinen bestehen aus vielen Kästen – je Stück zu einem Mesh zusammenfassen
	for c in get_children():
		if c is Node3D and not c is VisualInstance3D and c.get_script() == null:
			MeshMerge.merge(c)


## Lagerplatz neben der Fackel jeder Zone – für Sammler und Karren.
func _make_depots() -> void:
	for z in ZoneDefs.ZONES:
		var d := Node3D.new()
		d.set_script(DepotScript)
		d.zone_id = z["id"]
		d.position = depot_pos(z)
		add_child(d)


static func depot_pos(z: Dictionary) -> Vector3:
	return z["torch"] + Vector3(1.4, 0, 1.6)


## Pilzstellen: die meisten gehören zu einer Zone (siehe zones/zone_defs.gd).
## Holz kommt von den Bäumen des Waldes (forest.gd), nicht von einzelnen Fundstellen.
func _make_resources() -> void:
	for zi in ZoneDefs.OLD_COUNT:
		var z: Dictionary = ZoneDefs.ZONES[zi]
		for p in z["food"]:
			_resource(p, "food", z["id"])
	for p in ZoneDefs.LOOSE_FOOD:
		_resource(p, "food", "")
	for p in BACK_FOOD:
		_resource(p, "food", "hain")   # Sammler können in den Hain hinter dem Lager geschickt werden
	# 21. Chat: neue Zonen und Pilzstellen der größeren Karte hinten anhängen (Reihenfolge im Spielstand)
	for zi in range(ZoneDefs.OLD_COUNT, ZoneDefs.ZONES.size()):
		var z2: Dictionary = ZoneDefs.ZONES[zi]
		for p in z2["food"]:
			_resource(p, "food", z2["id"])
	for p in NEW_LOOSE_FOOD:
		_resource(p, "food", "")


func _resource(p: Vector3, kind: String, zone_id: String) -> void:
	var n := Node3D.new()
	n.set_script(ResourceScript)
	n.kind = kind
	n.zone_id = zone_id
	n.position = p
	add_child(n)


## Ein Fackelpfahl-Platz pro Zone .
func _make_torches() -> void:
	for z in ZoneDefs.ZONES:
		if z["torch"] == null:
			continue
		var t := Node3D.new()
		t.set_script(TorchScript)
		t.zone_id = z["id"]
		t.zone_name = z["name"]
		t.position = z["torch"]
		add_child(t)


## Hier soll kein zufälliger Waldbaum stehen: Pilzstellen, Fackelplätze und die
## extra gepflanzten Bäume rund um die Zonen brauchen etwas Platz.
func _near_resource(p: Vector3) -> bool:
	for s in ZoneDefs.LOOSE_FOOD:
		if p.distance_to(s) < 2.5:
			return true
	for z in ZoneDefs.ZONES:
		for s in z["food"]:
			if p.distance_to(s) < 2.5:
				return true
		for s in ZoneDefs.tree_spots(z):
			if p.distance_to(s) < 2.0:
				return true
		for s in ZoneDefs.rock_spots(z):
			if p.distance_to(s) < 2.5:
				return true
	for s in ZoneDefs.torch_spots():
		if p.distance_to(s) < 3.0:
			return true
	return false


## Liegt der Punkt im Außengebiet? (für Gegner, Fundstellen)
## 37. Chat: diesseits der Klippe (Lager und Tordurchgang) – nur dorthin schießt der Wachturm.
static func is_inside(p: Vector3) -> bool:
	return p.z > WALL_Z - WALL_THICK / 2.0


static func is_outside(p: Vector3, margin := 0.0) -> bool:
	return p.x > OUT_MIN.x + margin and p.x < OUT_MAX.x - margin \
			and p.z > OUT_MIN.y + margin and p.z < OUT_MAX.y - margin


func _make_ground() -> void:
	# Außen: dunkler, kalter Boden
	_ground(Vector3(0, 0, (OUT_MIN.y + OUT_MAX.y) / 2.0), Vector2(OUT_MAX.x - OUT_MIN.x, OUT_MAX.y - OUT_MIN.y),
			Color(0.17, 0.17, 0.18))
	# Lager: gestampfte Erde, etwas wärmer (die ganze Breite hinter der Mauer)
	var camp_min := WALL_Z   # bis zur Mauermitte, damit der Tordurchgang Boden hat
	_ground(Vector3(0, 0, (camp_min + CAMP_MAX_Z) / 2.0), Vector2(CAMP_HALF_X * 2.0, CAMP_MAX_Z - camp_min),
			Color(0.21, 0.19, 0.16))
	# der alte Festungskern rund ums Feuer: etwas heller – 20. Chat: mit weichem Rand statt harter Kanten (Max: „Vierecke“)
	_spot(FIRE_POS + Vector3(0, 0.005, 1), Vector2(FORT_HALF * 2 + 8, FORT_HALF * 2 + 4), Color(0.25, 0.22, 0.18), 0.4, 0.3, 7.0)
	# Flecken, damit man Bewegung sieht – 20. Chat: weiche, ausfransende Flecken statt dunkler Rechtecke
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 40:
		var p := Vector3(rng.randf_range(-28, 28), 0.01, rng.randf_range(-90, -14))
		var m := _spot(p, Vector2(rng.randf_range(3, 7), rng.randf_range(3, 7)), Color(0.14, 0.14, 0.15, 0.85), 1.0, 0.5, float(i) * 3.7)
		m.rotation.y = rng.randf() * PI
	# 21. Chat: Flecken auch in den neuen Teilen der Karte
	var placed := 0
	while placed < 44:
		var q := Vector3(rng.randf_range(OUT_MIN.x + 2, OUT_MAX.x - 2), 0.01, rng.randf_range(OUT_MIN.y + 2, -14))
		if absf(q.x) < OLD_OUT.x and q.z > OLD_OUT.y:
			continue
		var m2 := _spot(q, Vector2(rng.randf_range(3, 7), rng.randf_range(3, 7)), Color(0.14, 0.14, 0.15, 0.85), 1.0, 0.5, float(placed) * 5.3 + 200.0)
		m2.rotation.y = rng.randf() * PI
		placed += 1


## Weicher Bodenfleck (shaders/ground_spot.gdshader), unter der Dunkelheit gezeichnet.
func _spot(pos: Vector3, size: Vector2, col: Color, roundness: float, edge: float, seed: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	m.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/ground_spot.gdshader")
	sm.set_shader_parameter("color", col)
	sm.set_shader_parameter("roundness", roundness)
	sm.set_shader_parameter("edge", edge)
	sm.set_shader_parameter("seed", seed)
	sm.render_priority = Material.RENDER_PRIORITY_MIN   # vor der Dunkelheit: wird von ihr abgedunkelt
	m.material_override = sm
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = pos
	add_child(m)
	return m


func _ground(center: Vector3, size: Vector2, col: Color) -> void:
	var g := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	plane.subdivide_width = int(size.x / 5.0)
	plane.subdivide_depth = int(size.y / 5.0)
	g.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	g.material_override = mat
	g.position = center
	add_child(g)


## Unsichtbare Grenzen um die ganze Karte (Außengebiet + Lager).
func _make_bounds() -> void:
	var zmin := OUT_MIN.y
	var zmax := CAMP_MAX_Z
	# draußen vor der Mauer: x = ±48 (21. Chat, vorher ±30)
	_box_body(Vector3(OUT_MIN.x - 0.5, 2, (zmin + WALL_Z) / 2), Vector3(1, 4, WALL_Z - zmin), null)
	_box_body(Vector3(OUT_MAX.x + 0.5, 2, (zmin + WALL_Z) / 2), Vector3(1, 4, WALL_Z - zmin), null)
	_box_body(Vector3(0, 2, zmin - 0.5), Vector3(OUT_MAX.x - OUT_MIN.x + 2, 4, 1), null)
	# das Lager hinter der Mauer ist breiter: x = ±CAMP_HALF_X
	_box_body(Vector3(-CAMP_HALF_X - 0.5, 2, (WALL_Z + zmax) / 2), Vector3(1, 4, zmax - WALL_Z), null)
	_box_body(Vector3(CAMP_HALF_X + 0.5, 2, (WALL_Z + zmax) / 2), Vector3(1, 4, zmax - WALL_Z), null)
	_box_body(Vector3(0, 2, zmax + 0.5), Vector3(CAMP_HALF_X * 2 + 2, 4, 1), null)


## Die Mauer: läuft über die ganze Karte (und sichtbar noch weit darüber hinaus), mit dem großen Tor in der Mitte.
## 37. Chat: Basalt-Klippe aus einem Mesh (scripts/look/basalt.gd); Kollision nur 3 m hoch, reicht zum Aufhalten.
func _make_great_wall() -> void:
	var half_gate := GATE_WIDTH / 2.0
	# Kollision: links und rechts vom Tor je ein Block bis zum Kartenrand
	var inner := CAMP_HALF_X + 1.0
	for side in [-1, 1]:
		var body := StaticBody3D.new()
		var len := inner - half_gate
		body.position = Vector3(side * (half_gate + len / 2.0), WALL_BLOCK_HEIGHT / 2.0, WALL_Z)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(len, WALL_BLOCK_HEIGHT, WALL_THICK)
		shape.shape = box
		body.add_child(shape)
		body.add_to_group("no_detour")   # 28. Chat: an der Mauer nicht „ausweichen“ (siehe enemy_base._detour)
		add_child(body)
	# 37. Chat (Max): Basalt-Klippe, 100 m hoch, Säulen unregelmäßig (5- bis 7-Ecke, 0,6–2 m), Schlucht am Tor
	var rng := RandomNumberGenerator.new()
	rng.seed = 37
	var ph := Vector2(rng.randf() * TAU, rng.randf() * TAU)
	var spacing := func(p: Vector2) -> float:   # breite und schmale Säulen wechseln sich in Gruppen ab
		var k := 0.5 + 0.35 * sin(p.x * 0.11 + ph.x) + 0.25 * sin(p.x * 0.37 + p.y * 0.5 + ph.y)
		return lerpf(WALL_COL_MIN, WALL_COL_MAX, clampf(k, 0.0, 1.0))
	var inside := WALL_Z + WALL_THICK / 2.0
	var outside := WALL_Z - WALL_THICK / 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		var x0 := half_gate if side > 0 else -WALL_REACH
		var rect := Rect2(x0, outside - 1.5, WALL_REACH - half_gate, WALL_THICK + 2.5)
		var pts := Basalt.scatter(rect, spacing, rng)
		var hs := PackedFloat32Array()
		for p in pts:
			var h := -1.0
			if p.y < outside:
				h = rng.randf_range(0.4, 2.5) if rng.randf() < 0.6 else -1.0         # Stümpfe draußen
			elif p.y > inside:
				h = rng.randf_range(0.3, 1.8) if rng.randf() < 0.45 else -1.0        # Stümpfe im Lager
			elif p.y > inside - 1.0:
				var r := rng.randf()
				h = rng.randf_range(1.5, 8.0) if r < 0.35 else (rng.randf_range(12.0, 40.0) if r < 0.55 \
						else rng.randf_range(70.0, WALL_HEIGHT))                       # vorn: abgebrochen, Absätze
			else:
				h = rng.randf_range(80.0, WALL_HEIGHT)
			hs.append(h)
		var all := Basalt.cells(pts, rect)
		for i in pts.size():
			if hs[i] < 0.0:
				continue
			var rim: PackedVector2Array = all[i][0]
			var covered := []
			for j in all[i][1]:
				covered.append(j >= 0 and hs[j] >= hs[i] + 1.5)
			Basalt.column(st, rim, hs[i], rng, covered)
	_wall_mat = Basalt.material()
	_wall_mat.set_shader_parameter("dark_from", 25.0)   # nach oben verschwindet die Klippe im Dunkel
	_wall_mat.set_shader_parameter("dark_to", 90.0)
	var mi := MeshInstance3D.new()
	mi.name = "Basaltmauer"
	mi.mesh = st.commit()
	mi.material_override = _wall_mat
	add_child(mi)


func _mesh_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


## 37. Chat: Ist der Held draußen, verdeckte die 100-m-Klippe fast das ganze Bild (die Kamera schaut von Süden) –
## dann wird sie auf WALL_CUT abgeschnitten. Wo sie ihn noch verdeckt, bekommt sie ein Loch (Config.wall_fade_*).
func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	var p := _player.global_position
	var out := p.z < WALL_Z
	_wall_cut = move_toward(_wall_cut, WALL_CUT if out else WALL_HEIGHT + 1.0, delta * 150.0)
	_wall_mat.set_shader_parameter("cut_y", _wall_cut)
	_wall_mat.set_shader_parameter("hero_pos", p)
	_wall_mat.set_shader_parameter("hole_r", Config.wall_fade_width if out else 0.0)
	_wall_mat.set_shader_parameter("hole_alpha", Config.wall_fade_alpha)


## Hinter dem Lager (Süden): ein kleiner Hain mit Pilzstellen – sicher, aber weit vom Feuer.
const BACK_GROVE_MIN_Z := 37.0     # 16. Chat: Hain mit dem Lager 20 m nach hinten gerückt (vorher 17)
const BACK_FOOD := [Vector3(-21, 0, 41), Vector3(-9, 0, 43.5), Vector3(12, 0, 42), Vector3(23, 0, 39.5)]


func _back_grove(rng: RandomNumberGenerator) -> Array:
	var out := []
	var x := -28.0
	while x <= 28.0:
		var z := BACK_GROVE_MIN_Z
		while z <= CAMP_MAX_Z - 1.0:
			var p := Vector3(x + rng.randf_range(-1.0, 1.0), 0, z + rng.randf_range(-1.0, 1.0))
			z += 3.0
			if absf(p.x) < 4.0 or rng.randf() < 0.35:     # Gasse in der Mitte, Lücken
				continue
			var near_food := false
			for f in BACK_FOOD:
				if p.distance_to(f) < 2.5:
					near_food = true
			if not near_food:
				out.append([p, rng.randf_range(2.5, 4.5), rng.randf() * TAU])
		x += 3.0
	return out


## Ruinen am Fuß der Mauer (innen): Hier stand früher eine Wache. Im Baumenü lassen sie sich reparieren
## (günstiger als neu bauen, siehe fortress.RUIN_REPAIR und building.RUIN_COST).
## Etappe 9: Ein Bach kommt unter der Mauer hervor und fließt an der Ostseite durchs Lager (für die Wassermühle),
## an der Westseite sprudelt eine Solequelle (für die Salzsiederei). Beide sind fester Kern (nicht bebaubar).
const STREAM_X := 41.0
const STREAM_HALF := 1.1
const SOLE_POS := Vector3(-41.0, 0, 4.0)
const SOLE_RADIUS := 1.4


func _make_water() -> void:
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.2, 0.38, 0.5)
	water.metallic = 0.3
	water.roughness = 0.15
	var bank := StandardMaterial3D.new()
	bank.albedo_color = Color(0.3, 0.27, 0.22)
	var z0 := WALL_Z + WALL_THICK / 2.0
	var length := CAMP_MAX_Z - z0
	_mesh_box(self, Vector3(STREAM_HALF * 2.0 + 0.6, 0.04, length), Vector3(STREAM_X, 0.02, z0 + length / 2.0), bank)
	_mesh_box(self, Vector3(STREAM_HALF * 2.0, 0.06, length), Vector3(STREAM_X, 0.04, z0 + length / 2.0), water)
	_mesh_box(self, Vector3(STREAM_HALF * 2.0 + 0.4, 1.0, 0.3), Vector3(STREAM_X, 0.5, z0 + 0.1), _rock_mat)   # Gitter in der Mauer
	# 22. Chat: draußen kommt der Bach vom Ostrand herunter (ZoneDefs.STREAM_OUT), Gitter auch auf der Außenseite
	_mesh_box(self, Vector3(STREAM_HALF * 2.0 + 0.4, 1.0, 0.3), Vector3(STREAM_X, 0.5, WALL_Z - WALL_THICK / 2.0 - 0.1), _rock_mat)
	var pts: Array = ZoneDefs.STREAM_OUT
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var mid := (a + b) / 2.0
		var seg_len := a.distance_to(b) + 0.6
		var yaw := atan2(b.x - a.x, b.y - a.y)
		var w := ZoneDefs.STREAM_OUT_HALF * 2.0
		var m1 := _mesh_box(self, Vector3(w + 0.6, 0.04, seg_len), Vector3(mid.x, 0.02, mid.y), bank)
		m1.rotation.y = yaw
		var m2 := _mesh_box(self, Vector3(w, 0.06, seg_len), Vector3(mid.x, 0.04, mid.y), water)
		m2.rotation.y = yaw
	var lbl2 := Label3D.new()
	lbl2.text = "Bach"
	lbl2.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl2.fixed_size = true
	lbl2.pixel_size = 0.0007
	lbl2.font_size = 24
	lbl2.outline_size = 6
	lbl2.modulate = Color(0.75, 0.85, 0.95, 0.7)
	lbl2.position = Vector3(45.0, 1.2, -26.0)
	add_child(lbl2)
	# Solequelle: ein runder Tümpel mit Steinen und einem weißen Salzrand
	var pool := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = SOLE_RADIUS
	cm.bottom_radius = SOLE_RADIUS
	cm.height = 0.06
	pool.mesh = cm
	var brine := StandardMaterial3D.new()
	brine.albedo_color = Color(0.45, 0.6, 0.62)
	brine.roughness = 0.1
	pool.material_override = brine
	pool.position = SOLE_POS + Vector3(0, 0.04, 0)
	add_child(pool)
	var salt := StandardMaterial3D.new()
	salt.albedo_color = Color(0.92, 0.92, 0.9)
	for i in 8:
		var a := TAU * i / 8.0
		_mesh_box(self, Vector3(0.45, 0.18 + 0.1 * (i % 2), 0.45), SOLE_POS + Vector3(cos(a), 0, sin(a)) * (SOLE_RADIUS + 0.2) + Vector3(0, 0.1, 0),
				salt if i % 3 == 0 else _rock_mat)
	var lbl := Label3D.new()
	lbl.text = "Solequelle"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.fixed_size = true
	lbl.pixel_size = 0.0007
	lbl.font_size = 24
	lbl.outline_size = 6
	lbl.modulate = Color(0.85, 0.9, 0.95, 0.8)
	lbl.position = SOLE_POS + Vector3(0, 1.4, 0)
	add_child(lbl)


const RUINS := [
	# 34. Chat: in den Randwaben an der Mauer (Schwerpunkt der halben Wabe), das Wachhaus auf einer Wabenecke
	{"id": "lager", "name": "Ruine: altes Lager", "pos": Vector3(-27, 0, -8.2), "size": Vector3(6, 2.2, 3.5)},
	{"id": "schmiede", "name": "Ruine: Schmiede", "pos": Vector3(27, 0, -8.2), "size": Vector3(4.5, 1.8, 3.5)},
	{"id": "wachhaus", "name": "Ruine: Wachhaus", "pos": Vector3(12, 0, -5.3), "size": Vector3(3.0, 2.6, 3.0)},
]


func _make_ruins() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.28, 0.26)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.2, 0.15, 0.1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for r in RUINS:
		var root := Node3D.new()
		root.position = r["pos"]
		root.add_to_group("ruins")
		root.set_meta("ruin_id", r["id"])
		add_child(root)
		var sz: Vector3 = r["size"]
		# Mauerreste: Rückwand fast ganz, Seiten halb, Vorderseite nur Stümpfe
		_mesh_box(root, Vector3(sz.x, sz.y, 0.4), Vector3(0, sz.y / 2.0, -sz.z / 2.0), mat)
		for side in [-1, 1]:
			var h := sz.y * rng.randf_range(0.4, 0.8)
			_mesh_box(root, Vector3(0.4, h, sz.z), Vector3(side * sz.x / 2.0, h / 2.0, 0), mat)
			var h2 := sz.y * rng.randf_range(0.15, 0.35)
			_mesh_box(root, Vector3(sz.x * 0.3, h2, 0.4), Vector3(side * sz.x * 0.35, h2 / 2.0, sz.z / 2.0), mat)
		# eingestürzte Dachbalken und Steine
		for k in 3:
			var b := _mesh_box(root, Vector3(sz.x * 0.8, 0.15, 0.2),
					Vector3(rng.randf_range(-0.5, 0.5), 0.2 + k * 0.1, rng.randf_range(-1.0, 1.0)), wood)
			b.rotation = Vector3(0, rng.randf_range(-0.6, 0.6), rng.randf_range(-0.25, 0.25))
		for k in 5:
			var st := _mesh_box(root, Vector3.ONE * rng.randf_range(0.3, 0.6),
					Vector3(rng.randf_range(-sz.x / 2, sz.x / 2), 0.15, rng.randf_range(0.3, sz.z / 2 + 1.0)), mat)
			st.rotation.y = rng.randf() * TAU
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var gap := wall_gap(r["pos"].z - sz.z / 2.0)   # 32. Chat: kein Spalt zur Mauer, in dem der Held festhängt
		box.size = Vector3(sz.x, 2.0, sz.z + gap)
		shape.shape = box
		shape.position = Vector3(0, 1.0, -gap / 2.0)
		body.add_child(shape)
		root.add_child(body)
		var label := Label3D.new()
		label.text = r["name"] + "\n(im Baumenü reparieren)"
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.fixed_size = true
		label.pixel_size = 0.0008
		label.font_size = 24
		label.outline_size = 8
		label.modulate = Color(0.8, 0.75, 0.65, 0.8)
		label.position.y = sz.y + 0.6
		root.add_child(label)


## Abstand von der Rückseite eines Hauses (z) zur Innenseite der Mauer, wenn er so schmal ist, dass man darin
## festhängt (unter 1,5 m) – sonst 0. Ruinen und reparierte Gebäude reichen um so viel bis an die Mauer.
static func wall_gap(back_z: float) -> float:
	var gap := back_z - (WALL_Z + WALL_THICK / 2.0)
	return gap if gap > 0.0 and gap < 1.5 else 0.0


func _box_body(pos: Vector3, size: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	if mat:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = mat
		body.add_child(mi)
	body.add_to_group("no_detour")   # Kartenrand: nicht ausweichen
	add_child(body)


## Freie Flächen im Wald: Weg vom Tor nach Norden, Platz vor dem Tor (Belagerung),
## Leuchtfeuer, Boss-Arena, Fundstellen.
func _is_clearing(p: Vector3) -> bool:
	if absf(p.x - _path_x(p.z)) < 3.5:
		return true
	if absf(p.x) < 11.0 and p.z > -37.0:
		return true
	if p.distance_to(MID_POS) < 7.0 or p.distance_to(BOSS_POS) < 13.0:
		return true
	return _near_resource(p)


## Der Weg schlängelt sich leicht.
func _path_x(z: float) -> float:
	return ZoneDefs.path_x(z)


func _make_obstacles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var trees := []   # [Position, Höhe, Drehung]
	var x := -28.0
	while x <= 28.0:
		var z := -14.0
		while z >= -90.0:
			var p := Vector3(x + rng.randf_range(-1.2, 1.2), 0, z + rng.randf_range(-1.2, 1.2))
			z -= 3.3
			if _is_clearing(p) or rng.randf() < 0.25:
				continue
			if rng.randf() < 0.12:
				_mineable_rock(p, rng.randf_range(0.6, 1.4), "")
				continue
			trees.append([p, rng.randf_range(2.5, 5.0), rng.randf() * TAU])
		x += 3.3
	# zusätzlich gepflanzte Bäume rund um jede Zone (im Fackellicht)
	for zi in ZoneDefs.OLD_COUNT:
		for p in ZoneDefs.tree_spots(ZoneDefs.ZONES[zi]):
			trees.append([p, rng.randf_range(3.0, 4.5), rng.randf() * TAU])
	# extra Felsen rund um jede Zone (Stein für Steinbrecher)
	for zi in ZoneDefs.OLD_COUNT:
		var zd: Dictionary = ZoneDefs.ZONES[zi]
		for p in ZoneDefs.rock_spots(zd):
			_mineable_rock(p, 0.9, zd["id"])
	# kleiner Hain hinter dem Lager (am Ende, damit die Nummern der übrigen Bäume gleich bleiben)
	trees.append_array(_back_grove(rng))
	# 21. Chat (Karte größer): der neue Wald in den Flanken und hinter der Boss-Arena – HINTER allen alten Bäumen
	# und Felsen, damit ältere Spielstände ihre Bäume/Felsen behalten.
	_new_forest(trees)
	for t in trees:
		t[0] = _off_stream(t[0])   # 22. Chat: Bach draußen – Bäume rücken zur Seite (Nummern bleiben gleich)
	var forest := Node3D.new()
	forest.set_script(ForestScript)
	add_child(forest)
	forest.setup(trees)
	# Steinkreis um die Boss-Arena
	for i in 14:
		var a := TAU * i / 14.0
		_make_rock(BOSS_POS + Vector3(cos(a), 0, sin(a)) * 12.0, rng.randf_range(0.7, 1.1))


## Pilzstellen im Dunkeln der neuen Kartenteile (für den Hüter selbst).
const NEW_LOOSE_FOOD := [Vector3(-40, 0, -60), Vector3(40, 0, -58), Vector3(10, 0, -110)]


## Wald der neuen Kartenteile (21. Chat): eigenes Zufallsraster, etwas lichter als der alte Wald
## (Leistung am Handy), dazu die Bäume und Felsen der neuen Zonen.
func _new_forest(trees: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2101
	var x := OUT_MIN.x + 2.0
	while x <= OUT_MAX.x - 2.0:
		var z := -14.0
		while z >= OUT_MIN.y + 2.0:
			var p := Vector3(x + rng.randf_range(-1.2, 1.2), 0, z + rng.randf_range(-1.2, 1.2))
			z -= 3.5
			if absf(p.x) < OLD_OUT.x + 1.0 and p.z > OLD_OUT.y - 1.0:
				continue   # alter Wald – bleibt, wie er war
			if absf(p.x) < 4.0 and p.z > -26.0:
				continue
			if _is_clearing(p) or _near_new_spot(p) or rng.randf() < 0.32:
				continue
			if rng.randf() < 0.12:
				_mineable_rock(p, rng.randf_range(0.6, 1.4), "")
				continue
			trees.append([p, rng.randf_range(2.5, 5.0), rng.randf() * TAU])
		x += 3.5
	for zi in range(ZoneDefs.OLD_COUNT, ZoneDefs.ZONES.size()):
		var zd: Dictionary = ZoneDefs.ZONES[zi]
		for p in ZoneDefs.tree_spots(zd):
			trees.append([p, rng.randf_range(3.0, 4.5), rng.randf() * TAU])
		for p in ZoneDefs.rock_spots(zd):
			_mineable_rock(p, 0.9, zd["id"])


## Freihalten in den neuen Kartenteilen: Pilzstellen, Schreine, Runensteine, Friedhofs-Platz.
func _near_new_spot(p: Vector3) -> bool:
	for s in NEW_LOOSE_FOOD:
		if p.distance_to(s) < 3.0:
			return true
	return false


## Abbaubarer Felsen (Stein), siehe rock_node.gd.
func _mineable_rock(pos: Vector3, r: float, zone_id: String) -> void:
	var rock := Node3D.new()
	rock.set_script(RockScript)
	rock.radius = r
	rock.zone_id = zone_id
	rock.ore = zone_id == "klippen"   # 22. Chat: Erzader in den Grauen Klippen
	rock.position = _off_stream(pos)
	add_child(rock)


## 22. Chat: Liegt p im Bach draußen (oder am Ufer), rückt es nach Westen ans Ufer.
func _off_stream(p: Vector3) -> Vector3:
	var d := ZoneDefs.stream_out_dist(p)
	if d >= 2.2 or p.z > WALL_Z - 1.0:
		return p
	var c := ZoneDefs.stream_nearest(p)
	return Vector3(c.x - 2.4, p.y, p.z)


## Fester Felsen (nur Deko, z. B. der Steinkreis der Boss-Arena).
func _make_rock(pos: Vector3, r: float) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = r
	sphere.height = r * 1.4
	sphere.radial_segments = 8
	sphere.rings = 4
	mesh.mesh = sphere
	mesh.material_override = _rock_mat
	mesh.position.y = r * 0.3
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = r * 0.9
	cyl.height = 2.0
	shape.shape = cyl
	shape.position.y = 1.0
	body.add_child(shape)
	add_child(body)
