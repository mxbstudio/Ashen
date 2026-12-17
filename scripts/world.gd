## Die Spielwelt: Boden, die riesige Mauer mit dem großen Tor, das Lager dahinter, das dunkle Gebiet davor,
## Felsen und tote Bäume. Alles aus einfachen Formen, im Code erzeugt.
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
const CAMP_MAX_Z := 76.0           # Südrand des Lagers (49. Chat, Max: mehr Bauplätze – 30 m tiefer, vorher 46)
const CAMP_HALF_X := 66.0          # Lager reicht seitlich bis x = ±66 (49. Chat, Max: mehr Bauplätze; vorher ±48)
const OUT_MIN := Vector2(-48, -116) # Außengebiet (x, z) – 21. Chat (Wunsch Max: Karte größer), vorher (-30, -92)
const OUT_MAX := Vector2(48, -12)
const OLD_OUT := Vector2(29.5, -91.5)  # bis hierher reichte das alte Gebiet (|x|, z) – dort bleibt der Wald, wie er war
const MID_POS := Vector3(0, 0, -50)   # Fackelplatz Mittelfeld (früher Leuchtfeuer)
const BOSS_POS := Vector3(0, 0, -80)

const ResourceScript := preload("res://scripts/resource_node.gd")
const TorchScript := preload("res://scripts/zones/torch_post.gd")
const ForestScript := preload("res://scripts/forest.gd")
const RockScript := preload("res://scripts/rock_node.gd")

var _rock_mat := StandardMaterial3D.new()
var _wall_mat: ShaderMaterial
var _ground_mat: ShaderMaterial
var _wall_cut := WALL_HEIGHT       # gerade sichtbare Höhe der Klippe
var _player: Node3D


func _ready() -> void:
	add_to_group("world")
	_rock_mat.albedo_color = Color(0.32, 0.3, 0.3)
	_make_ground()
	_make_bounds()
	_make_great_wall()
	_make_water()
	_make_resources()
	_make_torches()
	_make_obstacles()
	# 31. Chat (FPS): Mauerstücke und Tortürme bestehen aus vielen Kästen – je Stück zu einem Mesh zusammenfassen
	for c in get_children():
		if c is Node3D and not c is VisualInstance3D and c.get_script() == null:
			MeshMerge.merge(c)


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


## 38. Chat: Boden im neuen Look – eine Fläche über Außengebiet und Lager (gleich breit), ein Shader
## (shaders/look_ground.gdshader): Foto-Erde (40. Chat), abgetretene Erde ums Feuer, Schotter am Klippenfuß, draußen dunkler.
func _make_ground() -> void:
	var m := ShaderMaterial.new()
	_ground_mat = m
	m.shader = preload("res://shaders/look_ground.gdshader")
	# 40. Chat (Max: Diablo-Look, „Erde + Steine“): Foto-Texturen von Poly Haven (CC0) mit Relief statt gemaltem Gras
	m.set_shader_parameter("grass_tex", preload("res://assets/look/boden_erde.jpg"))
	m.set_shader_parameter("grass_nrm", preload("res://assets/look/boden_erde_nrm.jpg"))
	m.set_shader_parameter("dirt_tex", preload("res://assets/look/boden_steine.jpg"))
	m.set_shader_parameter("dirt_nrm", preload("res://assets/look/boden_steine_nrm.jpg"))
	m.set_shader_parameter("tile_m", 6.0)
	m.set_shader_parameter("nrm_depth", 2.0)
	m.set_shader_parameter("grass_sat", 0.8)
	m.set_shader_parameter("grass_tint", Color(0.85, 0.85, 0.85))
	m.set_shader_parameter("dirt_sat", 0.8)
	m.set_shader_parameter("dirt_dim", 0.8)
	m.set_shader_parameter("noise_tex", preload("res://shaders/smoke_noise.png"))
	m.set_shader_parameter("wall_z", WALL_Z)
	m.set_shader_parameter("wall_half", WALL_THICK / 2.0)
	m.set_shader_parameter("worn_pos", Vector2(FIRE_POS.x, FIRE_POS.z))
	m.set_shader_parameter("worn_r", 13.0)
	m.set_shader_parameter("out_dim", 0.75)
	m.set_shader_parameter("height_tex", _make_height())
	m.set_shader_parameter("height_rect", Vector4(H_MIN.x, H_MIN.y, H_SIZE.x, H_SIZE.y))
	m.set_shader_parameter("bed_depth", BED_DEPTH)
	# 49. Chat: so breit wie das Lager (breiter als draußen); 15.12.: in Kacheln (FPS, siehe MeshMerge.tiled_plane)
	MeshMerge.tiled_plane(self, Vector2(CAMP_HALF_X * 2.0, CAMP_MAX_Z - OUT_MIN.y),
			Vector3(0, 0, (OUT_MIN.y + CAMP_MAX_Z) / 2.0), m, 16.0, 0.5)


## 16.12. (Max: Spielfeld/Fluss zu flach): Höhenkarte des Bodens (0,5 m je Bildpunkt). Bisher nur das Bachbett:
## 0 = ebener Boden, 1 = Sohle (BED_DEPTH tief). Der Boden-Shader senkt seine Punkte danach ab und rechnet daraus das
## Licht der Böschung; Figuren im Bach sinken mit (height_at, Figur).
const H_MIN := Vector2(-CAMP_HALF_X, OUT_MIN.y)
const H_SIZE := Vector2(CAMP_HALF_X * 2.0, CAMP_MAX_Z - OUT_MIN.y)
const H_PX := 0.5
const BED_DEPTH := 0.8
static var _height: Image


func _make_height() -> ImageTexture:
	var w := int(H_SIZE.x / H_PX)
	var h := int(H_SIZE.y / H_PX)
	var dist := PackedFloat32Array()
	dist.resize(w * h)
	dist.fill(99.0)
	var lines := [[_smooth(_stream_out(), 4), ZoneDefs.STREAM_OUT_HALF + 0.2], [_stream_in(), STREAM_HALF + 0.2]]
	for l in lines:
		var pts: Array = l[0]
		var r: float = l[1] + 1.6   # Böschung reicht so weit über das Wasser hinaus
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var lo := (Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(r, r) - H_MIN) / H_PX
			var hi := (Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(r, r) - H_MIN) / H_PX
			for y in range(maxi(int(lo.y), 0), mini(int(hi.y) + 1, h)):
				for x in range(maxi(int(lo.x), 0), mini(int(hi.x) + 1, w)):
					var q := H_MIN + Vector2(x + 0.5, y + 0.5) * H_PX
					var d: float = Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) / l[1]   # 1 = Wasserkante
					dist[y * w + x] = minf(dist[y * w + x], d)
	var data := PackedByteArray()
	data.resize(w * h)
	for i in w * h:
		# Sohle flach, Böschung steil oben und flacher zum Wasser hin (Wasserkante bei 1, oben bei ~2,5)
		var k := 1.0 - smoothstep(0.55, 2.4, dist[i])
		data[i] = int(sqrt(k) * 255.0) if k > 0.0 else 0
	_height = Image.create_from_data(w, h, false, Image.FORMAT_R8, data)
	return ImageTexture.create_from_image(_height)


## Bodenhöhe an dieser Stelle (0 = eben, negativ im Bachbett).
static func height_at(p: Vector3) -> float:
	if _height == null:
		return 0.0
	var q := (Vector2(p.x, p.z) - H_MIN) / H_PX - Vector2(0.5, 0.5)
	var x := clampi(int(q.x), 0, _height.get_width() - 2)
	var y := clampi(int(q.y), 0, _height.get_height() - 2)
	var f := q - Vector2(x, y)
	var a := lerpf(_height.get_pixel(x, y).r, _height.get_pixel(x + 1, y).r, f.x)
	var b := lerpf(_height.get_pixel(x, y + 1).r, _height.get_pixel(x + 1, y + 1).r, f.x)
	return -lerpf(a, b, clampf(f.y, 0.0, 1.0)) * BED_DEPTH


func _stream_in() -> Array:
	var pts := []   # drinnen gerade (Spielregeln), im Bild leicht geschlängelt
	var z := WALL_Z + WALL_THICK / 2.0
	while z <= CAMP_MAX_Z + 0.5:
		pts.append(Vector2(STREAM_X + sin(z * 0.11) * 0.35 + sin(z * 0.31) * 0.12, z))
		z += 1.0
	return pts


func _stream_out() -> Array:
	var pts: Array = ZoneDefs.STREAM_OUT.duplicate()
	pts.reverse()   # in Fließrichtung: von Norden zur Mauer
	return pts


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
	mi.name = "Basalt Wall"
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
	_ground_mat.set_shader_parameter("wetness", Config.look_wet)   # 17.12. Regler „Wet ground“ wirkt sofort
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


## Im Lager (Süden): ein kleiner Hain mit Pilzstellen – sicher hinter der Mauer.
## 55. Chat (Max: fängt viel zu weit weg an): 35 m näher ans Feuer (vorher 67; gleich viele Bäume, gleiche Nummern).
const BACK_GROVE_MIN_Z := 32.0
const BACK_FOOD := [Vector3(-21, 0, 36), Vector3(-9, 0, 38.5), Vector3(12, 0, 37), Vector3(23, 0, 34.5)]


func _back_grove(rng: RandomNumberGenerator) -> Array:
	var out := []
	var x := -28.0
	while x <= 28.0:
		var z := BACK_GROVE_MIN_Z
		while z <= BACK_GROVE_MIN_Z + 8.0:   # 3 Reihen (die Nummern der Bäume im Spielstand bleiben gleich)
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


## Etappe 9: Ein Bach kommt unter der Mauer hervor und fließt an der Ostseite durchs Lager (für die Wassermühle),
## an der Westseite sprudelt eine Solequelle (für die Salzsiederei). Beide sind fester Kern (nicht bebaubar).
const STREAM_X := 41.0
const STREAM_HALF := 1.1
const SOLE_POS := Vector3(-41.0, 0, 4.0)
const SOLE_RADIUS := 1.4


func _make_water() -> void:
	var z0 := WALL_Z + WALL_THICK / 2.0
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/water.gdshader")
	mat.set_shader_parameter("noise_tex", preload("res://shaders/smoke_noise.png"))
	mat.render_priority = Material.RENDER_PRIORITY_MIN   # vor der Dunkelheits-Maske zeichnen (wie die Wege)
	_stream_band(_smooth(_stream_out(), 4), ZoneDefs.STREAM_OUT_HALF * 2.0 + 0.4, mat)
	_stream_band(_stream_in(), STREAM_HALF * 2.0 + 0.4, mat)
	_bank_stones(_smooth(_stream_out(), 4), ZoneDefs.STREAM_OUT_HALF + 0.2)
	_bank_stones(_stream_in(), STREAM_HALF + 0.2)
	_mesh_box(self, Vector3(STREAM_HALF * 2.0 + 0.4, 1.0 + BED_DEPTH, 0.3), Vector3(STREAM_X, 0.5 - BED_DEPTH / 2.0, z0 + 0.1), _rock_mat)   # Gitter in der Mauer
	# 22. Chat: draußen kommt der Bach vom Ostrand herunter (ZoneDefs.STREAM_OUT), Gitter auch auf der Außenseite
	_mesh_box(self, Vector3(STREAM_HALF * 2.0 + 0.4, 1.0 + BED_DEPTH, 0.3), Vector3(STREAM_X, 0.5 - BED_DEPTH / 2.0, WALL_Z - WALL_THICK / 2.0 - 0.1), _rock_mat)
	var lbl2 := Label3D.new()
	lbl2.text = "Brook"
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
	lbl.text = "Brine Spring"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.fixed_size = true
	lbl.pixel_size = 0.0007
	lbl.font_size = 24
	lbl.outline_size = 6
	lbl.modulate = Color(0.85, 0.9, 0.95, 0.8)
	lbl.position = SOLE_POS + Vector3(0, 1.4, 0)
	add_child(lbl)


## 16.12.: Steine auf der Böschung und im Wasser (ein MultiMesh je ~16 m, wie die Bodenkacheln: Lichter zählen je Stück).
func _bank_stones(pts: Array, half: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(half * 1000.0) + pts.size()
	var sm := SphereMesh.new()
	sm.radial_segments = 7
	sm.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.48, 0.46)
	mat.albedo_texture = preload("res://assets/look/boden_steine.jpg")
	mat.normal_enabled = true
	mat.normal_texture = preload("res://assets/look/boden_steine_nrm.jpg")
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
	mat.roughness = 0.6
	sm.material = mat
	var xs: Array[Transform3D] = []
	var along := 0.0
	for i in pts.size():
		var p: Vector2 = pts[i]
		if i > 0:
			along += p.distance_to(pts[i - 1])
		var d: Vector2 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := Vector2(-d.y, d.x)
		for k in rng.randi_range(0, 2):
			var off := rng.randf_range(-1.0, 1.0) * (half + 1.3)
			var q := p + side * off + d * rng.randf_range(-0.5, 0.5)
			var r := rng.randf_range(0.25, 0.6) * (1.0 if absf(off) > half * 0.6 else 0.7)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(r * 1.3, r * rng.randf_range(0.45, 0.8), r))
			xs.append(Transform3D(b, Vector3(q.x, height_at(Vector3(q.x, 0, q.y)) + r * 0.1, q.y)))
		if along >= 16.0 or i == pts.size() - 1:
			along = 0.0
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = sm
			mm.instance_count = xs.size()
			for j in xs.size():
				mm.set_instance_transform(j, xs[j])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			xs.clear()


## Abstand von der Rückseite eines Hauses (z) zur Innenseite der Mauer, wenn er so schmal ist, dass man darin
## festhängt (unter 1,5 m) – sonst 0. Häuser an der Mauer reichen um so viel bis an sie heran.
static func wall_gap(back_z: float) -> float:
	var gap := back_z - (WALL_Z + WALL_THICK / 2.0)
	return gap if gap > 0.0 and gap < 1.5 else 0.0


## Polylinie mit n Zwischenpunkten je Strecke weich gerundet (Catmull-Rom).
static func _smooth(pts: Array, n: int) -> Array:
	var out := []
	for i in pts.size() - 1:
		var p0: Vector2 = pts[maxi(i - 1, 0)]
		var p3: Vector2 = pts[mini(i + 2, pts.size() - 1)]
		for k in n:
			out.append((pts[i] as Vector2).cubic_interpolate(pts[i + 1], p0, p3, float(k) / n))
	out.append(pts[-1])
	return out


## Band entlang pts: Wasser in der Mitte, Ufer zu beiden Seiten (water.gdshader). water_w = Wasserbreite.
## In Stücken von ~16 m (FPS und Licht wie MeshMerge.tiled_plane: im Browser-Renderer zählen nur die Lichter am Stück).
func _stream_band(pts: Array, water_w: float, mat: Material) -> void:
	var along := 0.0
	var st: SurfaceTool = null
	var start := 0.0
	for i in pts.size():
		var p: Vector2 = pts[i]
		var d: Vector2 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if i > 0:
			along += p.distance_to(pts[i - 1])
		var side := Vector2(-d.y, d.x) * water_w   # Wasser = halbe Bandbreite (water_k 0,5)
		for k in 2:   # am Stückwechsel die Kante doppelt (Ende des alten, Anfang des neuen Stücks)
			if st == null:
				st = SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
				start = along
			for s in [1.0, -1.0]:   # Reihenfolge: Vorderseite nach oben
				st.set_uv(Vector2(0.5 + s * 0.5, along))
				st.set_normal(Vector3.UP)
				st.set_tangent(Plane(Vector3(side.x, 0, side.y).normalized(), 1.0))   # für die Wellen (NORMAL_MAP)
				st.add_vertex(Vector3(p.x + side.x * s, 0.05 - BED_DEPTH * 0.75, p.y + side.y * s))
			if k == 1 or along - start < 16.0 and i < pts.size() - 1:
				break
			var mi := MeshInstance3D.new()
			mi.mesh = st.commit()
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			st = null
			if i == pts.size() - 1:
				break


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
	rng.seed = 11 if Run.world_seed == 0 else Run.world_seed   # 16.12.: jeder Lauf ein anderer Wald (alte Stände: 11)
	var lg: Dictionary = Run.LAGEN.get(Run.lage, Run.LAGEN["bach"])
	var trees := []   # [Position, Höhe, Drehung]
	var x := -28.0
	while x <= 28.0:
		var z := -14.0
		while z >= -90.0:
			var p := Vector3(x + rng.randf_range(-1.2, 1.2), 0, z + rng.randf_range(-1.2, 1.2))
			z -= 3.3
			if _is_clearing(p) or rng.randf() < lg["skip"]:
				continue
			if rng.randf() < lg["rock"]:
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
	rng.seed = 2101 + Run.world_seed
	var lg: Dictionary = Run.LAGEN.get(Run.lage, Run.LAGEN["bach"])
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
			if _is_clearing(p) or _near_new_spot(p) or rng.randf() < lg["skip"] + 0.07:
				continue
			if rng.randf() < lg["rock"]:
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
	body.add_child(LookProp.rock(pos, r))
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = r * 0.9
	cyl.height = 2.0
	shape.shape = cyl
	shape.position.y = 1.0
	body.add_child(shape)
	add_child(body)
