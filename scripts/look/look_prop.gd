## Gemaltes Einzelstück (Look-Prototyp, 36./39. Chat): KI-Bild aus assets/look auf einer Kiste, "Project from View"
## in Echtzeit (shaders/look_prop.gdshader). Die Kiste deckt die Zeichnung aus Kamerasicht genau ab und liefert
## Verdeckung und Licht. Gibt einen Knoten am Fuß zurück; skaliert man ihn, schrumpft das Bild mit.
class_name LookProp

## Kamerawinkel wie camera_rig (PITCH_DEG, YAW_DEG) – die Bilder sind in genau diesem Winkel gemalt.
static var CAM := Basis.from_euler(Vector3(deg_to_rad(-35.264), deg_to_rad(45.0), 0.0))
static var _mats := {}
static var _tri := {}                 # Mesh -> TriangleMesh (Leuchtstellen aufs Modell legen)
const SPOTS := preload("res://scripts/look/leuchtstellen.gd").SPOTS
const SEATS := preload("res://scripts/look/leuchtstellen.gd").SEATS
const WORK := preload("res://scripts/look/leuchtstellen.gd").WORK
const MARKS := preload("res://scripts/look/leuchtstellen.gd").MARKS


## w = Bildbreite in Metern. flip spiegelt das Bild, tint tönt es (Erzader, Fachwerk). shadow = Schatten am Boden.
## over: über der Dunkelheit zeichnen (Wegmarken, look_prop_mond.gdshader).
static func make(file: String, w: float, flip := false, tint := Color(0.85, 0.85, 0.85), shadow := true, over := false) -> Node3D:
	var key := "%s|%s|%s|%s|%s" % [file, w, flip, tint, over]
	var m: ShaderMaterial = _mats.get(key)
	var sm: ShaderMaterial = _mats.get(key + "|s")
	var tex: Texture2D = load("res://assets/look/%s.png" % file)
	var aspect := float(tex.get_height()) / tex.get_width()
	var up := CAM.y
	var s := w * 0.72                                 # Grundfläche: Breite im Bild = s · √2
	var below := -up.dot(Vector3(s, 0, s) * 0.5)      # so weit reicht die vordere Ecke im Bild nach unten
	var anchor := Vector2(0.5, 1.0 - below / (w * aspect))
	var h := maxf(0.2, (anchor.y * w * aspect - up.dot(Vector3(-s, 0, -s) * 0.5)) / up.y)
	if m == null:
		m = ShaderMaterial.new()
		m.shader = preload("res://shaders/look_prop_mond.gdshader") if over else preload("res://shaders/look_prop.gdshader")
		if over:
			m.render_priority = Material.RENDER_PRIORITY_MIN + 2
		m.set_shader_parameter("tex", tex)
		m.set_shader_parameter("width_m", w)
		m.set_shader_parameter("aspect", aspect)
		m.set_shader_parameter("anchor", anchor)
		m.set_shader_parameter("cam_right", CAM.x)
		m.set_shader_parameter("cam_up", up)
		m.set_shader_parameter("lift", h * 0.5)
		m.set_shader_parameter("flip", -1.0 if flip else 1.0)
		m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
		_mats[key] = m
		sm = ShaderMaterial.new()
		sm.shader = preload("res://shaders/look_shadow.gdshader")
		for u in ["tex", "width_m", "aspect", "anchor", "cam_right", "cam_up", "flip"]:
			sm.set_shader_parameter(u, m.get_shader_parameter(u))
		sm.set_shader_parameter("plane_n", Vector3(CAM.z.x, 0, CAM.z.z).normalized())
		sm.set_shader_parameter("foot_r", s * 0.75)
		_mats[key + "|s"] = sm
	var box := BoxMesh.new()
	box.size = Vector3(s, h, s)
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = m
	mi.position.y = h * 0.5
	# Die Zeichnung hat ihre Schatten schon; Kisten-Schatten sähen zufällig aus.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var root := Node3D.new()
	root.add_child(mi)
	if not shadow:
		return root
	# Schatten in Form der Zeichnung + dunkler Fleck am Fuß (look_shadow), damit das Stück auf dem Boden steht
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * (s + w * aspect * 2.4)
	var sh := MeshInstance3D.new()
	sh.mesh = q
	sh.material_override = sm
	sh.position.y = 0.04
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sh)
	return root


## 40. Chat (Max' Idee): echtes 3D-Modell, das Bild (übermalte Ton-Vorlage, tools/look/haus_3d.gd) wird von vorn
## darauf gelegt. Den Übergang zum Boden (Ascheverwehung, Schatten) macht die Aschekarte (ash_map.gd).
## w/anchor wie beim Rendern der Vorlage. flip spiegelt Modell und Bild (x ↔ z: Tür nach +x statt +z).
static func model(file: String, mesh: Mesh, w: float, anchor: Vector2, flip := false, tint := Color(0.85, 0.85, 0.85)) -> Node3D:
	var key := "m|%s|%s|%s" % [file, flip, tint]
	var m: ShaderMaterial = _mats.get(key)
	if m == null:
		m = ShaderMaterial.new()
		m.shader = preload("res://shaders/look_prop.gdshader")
		m.set_shader_parameter("tex", load("res://assets/look/%s.png" % file))
		m.set_shader_parameter("width_m", w)
		m.set_shader_parameter("anchor", anchor)
		m.set_shader_parameter("cam_right", CAM.x)
		m.set_shader_parameter("cam_up", CAM.y)
		m.set_shader_parameter("flip", -1.0 if flip else 1.0)
		m.set_shader_parameter("mirrored", flip)
		m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
		m.set_shader_parameter("flatten", 0.0)   # Licht folgt den echten Flächen (sonst leuchtet das Haus von hinten mit)
		m.set_shader_parameter("tufts", 0.0)
		m.set_shader_parameter("foot_dark", 0.2)
		_mats[key] = m
	var root := Node3D.new()
	if flip:
		root.basis = Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	root.add_child(mi)
	_add_spots(root, m, key, mesh, w, anchor, SPOTS.get(file.get_file(), []))
	_add_marks(root, mesh, w, anchor, MARKS.get(file.get_file(), []))
	# 52. Chat: Sitzplätze [Punkt am Sitz, Punkt am Tisch] und Arbeitsplatz [Stelle, Blickziel] (gedreht mit root)
	root.set_meta("seats", SEATS.get(file.get_file(), []).map(func(st): return _pair(root, st, w, anchor)))
	if WORK.has(file.get_file()):
		root.set_meta("work", _pair(root, WORK[file.get_file()], w, anchor))
	return root


## Wohnhaus der Aschewelt n = 1 … 8 (tools/look/aschenhaus.gd), Tür nach +z oder gespiegelt nach +x. Meta wie bei model():
## Glut in Fugen und Fenstern (set_lit) und der Lichtschein vor der Tür.
static func ash_house(n: int, flip: bool, smoke: bool) -> Node3D:
	if not _mats.has("asche|lit"):
		for k in [["asche", 0.25], ["asche|lit", 1.0]]:
			var m := ShaderMaterial.new()
			m.shader = preload("res://shaders/aschenhaus.gdshader")
			m.set_shader_parameter("ash_tex", preload("res://assets/look/asche.png"))
			m.set_shader_parameter("glow", k[1])
			_mats[k[0]] = m
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = load("res://assets/look/3d/aschenhaus_%d.res" % n)
	mi.material_override = _mats["asche"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # Schatten liegt in der Aschekarte
	if flip:
		mi.basis = Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0))
	root.add_child(mi)
	var door := Node3D.new()
	door.position = mi.basis * Vector3(0, 0, 2.1)
	door.set_meta("glow_r", 2.6)
	door.visible = false
	root.add_child(door)
	if smoke:
		var s := _mark("rauch", 0.7)
		s.position = mi.basis * Vector3(0.52, mi.mesh.get_aabb().end.y + 0.1, -0.58)
		root.add_child(s)
	root.set_meta("lit_mats", [_mats["asche"], _mats["asche|lit"]])
	var glows: Array[Node3D] = [door]
	root.set_meta("glows", glows)
	root.set_meta("lit_r", 3.0)
	return root


## Felsbrocken (39. Chat): eins der 6 Bilder, an der Stelle fest ausgewürfelt (gleich nach Laden). r = Halbmesser.
static func rock(pos: Vector3, r: float, ore := false) -> Node3D:
	var n := posmod(int(floorf(pos.x * 7.0 + pos.z * 13.0)), 6) + 1
	return make("7_felsbrocken_%d" % n, r * 2.3, n % 2 == 0, Color(1.0, 0.66, 0.5) if ore else Color(0.85, 0.85, 0.85), false)   # Schatten liegt in der Aschekarte


## 45. Chat (Max: Laternen und Fenster nachts an, wenn jemand drin ist): zweites Material mit leuchtenden Stellen
## (shaders/look_prop.gdshader, glow) und je Stelle ein Lichtkreis für die Dunkelheit (Lights.glows, nur Bild).
## Gerechnet ohne Spiegelung (das erledigt die Drehung von root): Bildpunkt → Strahl entlang der Kamera.
static func _add_spots(root: Node3D, m: ShaderMaterial, key: String, mesh: Mesh, w: float, anchor: Vector2, spots: Array) -> void:
	if spots.is_empty():
		return
	var lit: ShaderMaterial = _mats.get(key + "|lit")
	if lit == null:
		lit = m.duplicate()
		var mids: Array[Vector2] = []
		var inv: Array[Vector4] = []
		var lamps: Array[float] = []
		for sp in spots.slice(0, 8):
			var e := _edges(sp)
			mids.append(e[0] / 1024.0)
			var t := Transform2D(e[1] / 2048.0, e[2] / 2048.0, Vector2.ZERO).affine_inverse()   # Kanten → -1…1
			inv.append(Vector4(t.x.x, t.y.x, t.x.y, t.y.y))
			lamps.append({"f": 0.0, "r": 2.0}.get(sp[0], 1.0))
		lit.set_shader_parameter("spot_c", mids)
		lit.set_shader_parameter("spots", inv)
		lit.set_shader_parameter("spot_lamp", lamps)
		lit.set_shader_parameter("spot_count", mids.size())
		lit.set_shader_parameter("glow", 1.6)
		_mats[key + "|lit"] = lit
	var tri := _tri_of(mesh)
	var glows: Array[Node3D] = []
	for sp in spots:
		var px := Vector2(sp[5], sp[6]) if sp[0] == "l" else _edges(sp)[0]
		var on_plane := CAM.x * (px.x / 1024.0 - anchor.x) * w - CAM.y * (px.y / 1024.0 - anchor.y) * w
		var p: Vector3
		if sp[0] == "l":   # Laterne: Fußpunkt auf dem Boden
			p = _ground(px, w, anchor)
		else:              # Fenster/Feuer: wo der Blick das Modell trifft, etwas davor
			var hit := tri.intersect_ray(on_plane + CAM.z * 50.0, -CAM.z)
			if hit.is_empty():
				continue
			p = hit["position"] + hit["normal"] * 0.6
		var g := Node3D.new()
		g.position = Vector3(p.x, 0.0, p.z)
		g.set_meta("glow_r", 3.2 if sp[0] == "l" else 1.8)
		g.visible = false
		root.add_child(g)
		if sp[0] == "l":   # das Glas leuchtet (die gemalte Laterne steht meist neben dem Modell auf dem Boden-Viereck)
			var glass := lantern(0.8)
			var d := Vector2(sp[1] + sp[3], sp[2] + sp[4]) * 0.5 - px
			glass.position = CAM.x * d.x / 1024.0 * w + Vector3.UP * (-d.y / 1024.0 * w / CAM.y.y)
			g.add_child(glass)
		glows.append(g)
	var bb := mesh.get_aabb()
	root.set_meta("lit_mats", [m, lit])
	root.set_meta("glows", glows)
	root.set_meta("lit_r", maxf(bb.size.x, bb.size.z) * 0.5 + 1.5)


## Stelle im Bild → [Mitte, Kante quer, Kante hoch] in Bildpunkten. Fenster "f"/"r": Parallelogramm aus den Ecken
## oben links, oben rechts, unten links; Laterne/Feuer: Rechteck x0, y0, x1, y1.
static func _edges(sp: Array) -> Array[Vector2]:
	if sp[0] in ["f", "r"]:
		var a := Vector2(sp[1], sp[2])
		var e1 := Vector2(sp[3], sp[4]) - a
		var e2 := Vector2(sp[5], sp[6]) - a
		return [a + (e1 + e2) * 0.5, e1, e2]
	return [Vector2(sp[1] + sp[3], sp[2] + sp[4]) * 0.5, Vector2(sp[3] - sp[1], 0), Vector2(0, sp[4] - sp[2])]


## Zwei Bodenpunkte [x0, y0, x1, y1] im Bild als Knoten unter root (folgen der Spiegelung).
static func _pair(root: Node3D, st: Array, w: float, anchor: Vector2) -> Array:
	var out := []
	for k in [0, 2]:
		var n := Node3D.new()
		n.position = _ground(Vector2(st[k], st[k + 1]), w, anchor)
		root.add_child(n)
		out.append(n)
	return out


## Bildpunkt (1024 px) → Punkt auf dem Boden (ungespiegelt).
static func _ground(px: Vector2, w: float, anchor: Vector2) -> Vector3:
	var on_plane := CAM.x * (px.x / 1024.0 - anchor.x) * w - CAM.y * (px.y / 1024.0 - anchor.y) * w
	return on_plane - CAM.z * (on_plane.y / CAM.z.y)


## Leuchtstellen an/aus (day_night.gd: dunkel und jemand drin).
static func set_lit(root: Node3D, on: bool) -> void:
	if not root.has_meta("lit_mats") or root.get_meta("lit", false) == on:
		return
	root.set_meta("lit", on)
	(root.get_child(0) as MeshInstance3D).material_override = root.get_meta("lit_mats")[1 if on else 0]
	for g in root.get_meta("glows"):
		g.visible = on
		if on:
			Lights.glows.append(g)
		else:
			Lights.glows.erase(g)


## Flamme (look_flame.gdshader), Fuß im Ursprung; über scale lodert sie.
static func flame(size: Vector2, at: Vector3, seed := 0.0) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	q.center_offset.y = size.y * 0.5          # Fuß unten, damit die Flamme nach oben wächst
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/look_flame.gdshader")
	m.set_shader_parameter("noise_tex", preload("res://shaders/smoke_noise.png"))
	m.set_shader_parameter("seed", seed)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	return mi


## Brennende Laterne: Eisenkäfig mit Dach und Ring, dahinter Glas, das um die Flamme hell ist, dazu ein weicher Schein.
## k = Größe (1 = 0,5 m hoch). Der Ursprung liegt in der Mitte des Glases.
static var _lantern: ArrayMesh
static func lantern(k := 1.0) -> Node3D:
	if _lantern == null:
		var iron := StandardMaterial3D.new()
		iron.vertex_color_use_as_albedo = true
		iron.roughness = 0.6
		iron.cull_mode = BaseMaterial3D.CULL_DISABLED
		var glass := StandardMaterial3D.new()
		glass.vertex_color_use_as_albedo = true
		glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		const C := Holzbau.IRON
		var turn := func(prof: Array, sides: int) -> ArrayMesh:
			return Holzbau._surface(func(u: float, v: float) -> Array:
				var p: Array = prof[roundi(v * (prof.size() - 1))]
				return [Vector3(cos(u * TAU) * p[0], p[1], sin(u * TAU) * p[0]), p[2]], Vector2i(sides, prof.size() - 1))
		var cage := SurfaceTool.new()
		cage.begin(Mesh.PRIMITIVE_TRIANGLES)
		cage.append_from(turn.call([[0.0, -0.17, C], [0.13, -0.17, C], [0.13, -0.13, C * 1.5], [0.1, -0.125, C]], 6), 0, Transform3D.IDENTITY)
		cage.append_from(turn.call([[0.1, 0.13, C], [0.155, 0.12, C * 1.5], [0.06, 0.22, C], [0.05, 0.27, C], [0.02, 0.28, C], [0.02, 0.36, C]], 6), 0, Transform3D.IDENTITY)
		for i in 6:
			var a := TAU * i / 6.0
			cage.append_from(turn.call([[0.011, -0.14, C], [0.011, 0.14, C]], 4), 0, Transform3D(Basis.IDENTITY, Vector3(cos(a), 0, sin(a)) * 0.108))
		cage.set_material(iron)
		_lantern = cage.commit()
		var core := SurfaceTool.new()
		core.append_from(turn.call([[0.09, -0.13, Color(0.75, 0.2, 0.03)], [0.095, -0.05, Color(1.0, 0.62, 0.22)], [0.095, 0.0, Color(1.0, 0.8, 0.45)],
				[0.095, 0.06, Color(0.95, 0.42, 0.1)], [0.09, 0.13, Color(0.3, 0.06, 0.01)]], 6), 0, Transform3D.IDENTITY)
		core.set_material(glass)
		core.commit(_lantern)
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _lantern
	mi.scale = Vector3.ONE * k
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	root.add_child(Wegmarken.glow(Vector3.ZERO, Color(1.0, 0.45, 0.14), 1.6 * k, 0.55))
	return root


## Laternenpfahl aus krummem Holz: Pfosten mit Arm, daran hängt die Laterne. at = Fuß.
static func lamp_post(root: Node3D, at: Vector3) -> void:
	var p := Node3D.new()
	p.position = at
	root.add_child(p)
	Holzbau.pole(p, Vector3.ZERO, Vector3(0.05, 2.25, 0.0), 0.06)
	Holzbau.pole(p, Vector3(-0.1, 2.02, 0.0), Vector3(0.48, 2.14, 0.0), 0.035)
	MeshMerge.merge(p)
	var l := lantern()
	l.position = Vector3(0.42, 1.75, 0.0)
	p.add_child(l)


static func _tri_of(mesh: Mesh) -> TriangleMesh:
	var tri: TriangleMesh = _tri.get(mesh)
	if tri == null:
		tri = mesh.generate_triangle_mesh()
		_tri[mesh] = tri
	return tri


## 16.12. (Max: Gebäude sofort erkennen): Erkennungszeichen, laufen immer (leuchtstellen.gd MARKS). Jedes sitzt auf
## dem Strahl durch seinen Bildpunkt – dort, wo er das Modell trifft (etwas davor), sonst am Boden.
## [Teilchen: Farbe, Größe, Lebenszeit, Steigen, Menge, leuchtet?]
const SMOKE := {"rauch": [Color(0.62, 0.6, 0.56, 0.5), 1.0, 4.0, 0.7, 8, false],
		"qualm": [Color(0.4, 0.38, 0.36, 0.85), 1.6, 5.0, 0.8, 12, false],
		"dampf": [Color(0.85, 0.85, 0.85, 0.5), 0.8, 2.5, 0.9, 8, false],
		"dunst": [Color(0.55, 0.6, 0.18, 0.4), 1.8, 5.0, 0.12, 8, false],
		"funken": [Color(1.0, 0.62, 0.22, 1.0), 0.1, 1.3, 2.2, 14, true],
		"pollen": [Color(0.5, 1.0, 0.55, 1.0), 0.2, 4.0, 0.25, 20, true]}
## Alles liegt über der Dunkelheit (aschewelt.gdshader kennt nur Undurchsichtiges); der Rauch wird nachts mit dunkler (dim_smoke)
const OVER_DARK := Material.RENDER_PRIORITY_MIN + 3
## Leuchten: [Farbe, Größe] (Glut, Kräuterschein); Pilze wie die Nahrungsstellen draußen (resource_node.gd)
const GLOWS := {"glut": [Color(1.0, 0.45, 0.12), 1.3], "kraut": [Color(0.3, 1.0, 0.45), 1.1]}
const MUSHROOM := Color(0.45, 0.85, 0.75)
static var _soft: GradientTexture2D
static var _smoke: Array[WeakRef] = []


## Rauch nach der Tageszeit (day_night.gd): nachts fast so dunkel wie die Luft.
static func dim_smoke(night: float) -> void:
	_smoke = _smoke.filter(func(r): return r.get_ref() != null)
	for r in _smoke:
		r.get_ref().albedo_color = Color.WHITE.lerp(Color(0.13, 0.15, 0.2), night)


static func _add_marks(root: Node3D, mesh: Mesh, w: float, anchor: Vector2, marks: Array) -> void:
	if marks.is_empty():
		return
	var tri := _tri_of(mesh)
	for mk in marks:
		var px := Vector2(mk[1], mk[2])
		var on_plane := CAM.x * (px.x / 1024.0 - anchor.x) * w - CAM.y * (px.y / 1024.0 - anchor.y) * w
		var hit := tri.intersect_ray(on_plane + CAM.z * 50.0, -CAM.z)
		var n := _mark(mk[0], mk[3] if mk.size() > 3 else 1.0)
		n.position = hit["position"] + CAM.z * 0.25 if not hit.is_empty() else _ground(px, w, anchor)
		root.add_child(n)


static func _mark(k: String, s: float) -> Node3D:
	if _soft == null:
		_soft = GradientTexture2D.new()
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
		_soft.gradient = Gradient.new()
		_soft.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	if SMOKE.has(k):
		var d: Array = SMOKE[k]
		var p := CPUParticles3D.new()
		var q := QuadMesh.new()
		q.size = Vector2.ONE * d[1] * s
		var mat := StandardMaterial3D.new()
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.vertex_color_use_as_albedo = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED   # unter gespiegelten Gebäuden zeigt die Rückseite zur Kamera
		mat.albedo_texture = _soft
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.render_priority = OVER_DARK
		if d[5]:
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		else:
			_smoke.append(weakref(mat))
		q.material = mat
		p.mesh = q
		p.amount = maxi(d[4] / Config.eco(1, 2), 1)
		p.lifetime = d[2]
		p.preprocess = d[2]
		p.direction = Vector3.UP
		p.spread = 15.0 if k != "dunst" else 80.0
		p.initial_velocity_min = d[3] * 0.7
		p.initial_velocity_max = d[3] * 1.3
		p.gravity = Vector3(0.12, 0.0, 0.08)   # leichter Wind
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.15 * s if k != "dunst" else 0.6 * s
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.0
		var grow := Curve.new()   # Rauch wird größer, Funken kleiner
		grow.add_point(Vector2(0, 0.5 if not d[5] else 1.0))
		grow.add_point(Vector2(1, 1.8 if not d[5] else 0.2))
		p.scale_amount_curve = grow
		var fade := Gradient.new()
		fade.colors = PackedColorArray([Color(d[0], 0.0), d[0], Color(d[0], 0.0)])
		fade.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
		p.color_ramp = fade
		return p
	var root := Node3D.new()
	if k == "pilze":   # ein Büschel leuchtender Pilze
		var tuft := Mushrooms.tuft()
		tuft.scale = Vector3.ONE * 0.36 * s
		root.add_child(tuft)
	var c: Color = MUSHROOM if k == "pilze" else GLOWS[k][0]
	var halo := MeshInstance3D.new()   # weicher Schein (auch am Tag)
	var hq := QuadMesh.new()
	hq.size = Vector2.ONE * (0.9 if k == "pilze" else GLOWS[k][1]) * s
	var hm := StandardMaterial3D.new()
	hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hm.albedo_texture = _soft
	hm.cull_mode = BaseMaterial3D.CULL_DISABLED
	hm.render_priority = OVER_DARK
	hm.no_depth_test = true   # das gemalte Bild weicht vom Modell ab (z. B. Ofen ohne eigene Form), sonst verdeckt
	hm.albedo_color = Color(c, 0.2 if k == "pilze" else 0.6)
	hq.material = hm
	halo.mesh = hq
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo)
	if k == "glut":   # Lichtkreis in der Dunkelheit (darkness.gd, warm)
		root.set_meta("glow_r", 1.4 * s)
		root.tree_entered.connect(func(): Lights.glows.append(root))
		root.tree_exiting.connect(func(): Lights.glows.erase(root))
	return root
