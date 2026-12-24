## Gemaltes Einzelstück (Look-Prototyp, 36./39. Chat): KI-Bild aus assets/look auf einer Kiste, "Project from View"
## in Echtzeit (shaders/look_prop.gdshader). Die Kiste deckt die Zeichnung aus Kamerasicht genau ab und liefert
## Verdeckung und Licht. Gibt einen Knoten am Fuß zurück; skaliert man ihn, schrumpft das Bild mit.
class_name LookProp

## Kamerawinkel wie camera_rig (PITCH_DEG, YAW_DEG) – die Bilder sind in genau diesem Winkel gemalt.
static var CAM := Basis.from_euler(Vector3(deg_to_rad(-35.264), deg_to_rad(45.0), 0.0))
static var _mats := {}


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


## Tor und Feuerstelle: echtes 3D-Modell, das Bild (übermalte Ton-Vorlage, tools/look/modelle_3d.gd) wird von vorn
## darauf gelegt. Den Übergang zum Boden (Ascheverwehung, Schatten) macht die Aschekarte (ash_map.gd).
## w/anchor wie beim Rendern der Vorlage.
static func model(file: String, mesh: Mesh, w: float, anchor: Vector2) -> Node3D:
	var m: ShaderMaterial = _mats.get("m|" + file)
	if m == null:
		m = ShaderMaterial.new()
		m.shader = preload("res://shaders/look_prop.gdshader")
		m.set_shader_parameter("tex", load("res://assets/look/%s.png" % file))
		m.set_shader_parameter("width_m", w)
		m.set_shader_parameter("anchor", anchor)
		m.set_shader_parameter("cam_right", CAM.x)
		m.set_shader_parameter("cam_up", CAM.y)
		m.set_shader_parameter("tint", Vector3(0.85, 0.85, 0.85))
		m.set_shader_parameter("flatten", 0.0)   # Licht folgt den echten Flächen (sonst leuchtet das Haus von hinten mit)
		m.set_shader_parameter("tufts", 0.0)
		m.set_shader_parameter("foot_dark", 0.2)
		_mats["m|" + file] = m
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	root.add_child(mi)
	return root


## Gebäude der Aschewelt (tools/look/aschenhaus.gd, aschenbau.gd), Tür nach +z oder gespiegelt nach +x (flip). Was dazugehört,
## steht als Meta am Mesh: Lichter (nur wenn jemand da ist, set_lit), Erkennungszeichen (laufen immer), Arbeitsplatz und
## Sitzplätze als Punkte unter root.
static func building(file: String, flip := false) -> Node3D:
	if not _mats.has("asche|lit"):
		for k in [["asche", 0.25], ["asche|lit", 1.0]]:
			var m := ShaderMaterial.new()
			m.shader = preload("res://shaders/aschenhaus.gdshader")
			m.set_shader_parameter("ash_tex", preload("res://assets/look/asche.png"))
			m.set_shader_parameter("glow", k[1])
			_mats[k[0]] = m
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = load("res://assets/look/3d/%s.res" % file)
	mi.material_override = _mats["asche"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # Schatten liegt in der Aschekarte
	if flip:
		mi.basis = Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0))
	root.add_child(mi)
	root.set_meta("flip", flip)
	var spot := func(p: Vector3, n := Node3D.new()) -> Node3D:
		n.position = mi.basis * p
		root.add_child(n)
		return n
	var glows: Array[Node3D] = []
	for l in mi.mesh.get_meta("lichter", []):
		var g: Node3D = spot.call(l[0])
		g.set_meta("glow_r", l[1])
		g.visible = false
		glows.append(g)
	for mk in mi.mesh.get_meta("zeichen", []):
		spot.call(mk[1], _mark(mk[0], mk[2]))
	root.set_meta("seats", mi.mesh.get_meta("sitze", []).map(func(st): return st.map(spot)))
	if mi.mesh.has_meta("arbeit"):
		root.set_meta("work", mi.mesh.get_meta("arbeit").map(spot))
	root.set_meta("lit_mats", [_mats["asche"], _mats["asche|lit"]])
	root.set_meta("glows", glows)
	var bb := mi.mesh.get_aabb()
	root.set_meta("lit_r", maxf(bb.size.x, bb.size.z) * 0.5 + 1.0)
	return root


## Felsbrocken (39. Chat): eins der 6 Bilder, an der Stelle fest ausgewürfelt (gleich nach Laden). r = Halbmesser.
static func rock(pos: Vector3, r: float, ore := false) -> Node3D:
	var n := posmod(int(floorf(pos.x * 7.0 + pos.z * 13.0)), 6) + 1
	return make("7_felsbrocken_%d" % n, r * 2.3, n % 2 == 0, Color(1.0, 0.66, 0.5) if ore else Color(0.85, 0.85, 0.85), false)   # Schatten liegt in der Aschekarte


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


## 16.12. (Max: Gebäude sofort erkennen): Erkennungszeichen, laufen immer (Meta „zeichen“ am Mesh).
## [Teilchen: Farbe, Größe, Lebenszeit, Steigen, Menge, leuchtet?]
const SMOKE := {"rauch": [Color(0.62, 0.6, 0.56, 0.5), 1.0, 4.0, 0.7, 8, false],
		"qualm": [Color(0.4, 0.38, 0.36, 0.85), 1.6, 5.0, 0.8, 12, false],
		"dampf": [Color(0.85, 0.85, 0.85, 0.5), 0.8, 2.5, 0.9, 8, false],
		"dunst": [Color(0.42, 0.42, 0.26, 0.35), 1.8, 5.0, 0.12, 8, false],
		"funken": [Color(1.0, 0.62, 0.22, 1.0), 0.1, 1.3, 2.2, 14, true],
		"pollen": [Color(0.5, 1.0, 0.55, 1.0), 0.2, 4.0, 0.25, 20, true],
		"sporen": [Color(0.35, 1.0, 0.85, 1.0), 0.12, 5.0, 0.15, 14, true],
		"spaene": [Color(0.75, 0.55, 0.32, 1.0), 0.12, 0.9, 1.4, 8, false]}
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


static func _mark(k: String, s: float) -> Node3D:
	if k == "flamme":
		return flame(Vector2(1.0, 1.5) * s, Vector3.ZERO, s)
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
