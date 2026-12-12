## Gemaltes Einzelstück (Look-Prototyp, 36./39. Chat): KI-Bild aus assets/look auf einer Kiste, "Project from View"
## in Echtzeit (shaders/look_prop.gdshader). Die Kiste deckt die Zeichnung aus Kamerasicht genau ab und liefert
## Verdeckung und Licht. Gibt einen Knoten am Fuß zurück; skaliert man ihn, schrumpft das Bild mit.
class_name LookProp

## Kamerawinkel wie camera_rig (PITCH_DEG, YAW_DEG) – die Bilder sind in genau diesem Winkel gemalt.
static var CAM := Basis.from_euler(Vector3(deg_to_rad(-35.264), deg_to_rad(45.0), 0.0))
static var _mats := {}


## w = Bildbreite in Metern. flip spiegelt das Bild, tint tönt es (Erzader, Fachwerk). shadow = Schatten am Boden.
static func make(file: String, w: float, flip := false, tint := Color(0.85, 0.85, 0.85), shadow := true) -> Node3D:
	var key := "%s|%s|%s|%s" % [file, w, flip, tint]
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
		m.shader = preload("res://shaders/look_prop.gdshader")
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
## darauf gelegt. Ein flaches Viereck darunter zeigt den gemalten Boden ums Modell, weich auslaufend, mit Kontaktschatten
## (43. Chat, Max: „noch nicht smooth genug auf dem Boden“, shaders/look_plate.gdshader).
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
	var pm: ShaderMaterial = _mats.get(key + "|p")
	if pm == null:   # Boden ums Modell: weich auslaufend + Kontaktschatten (look_plate)
		pm = ShaderMaterial.new()
		pm.shader = preload("res://shaders/look_plate.gdshader")
		for u in ["tex", "width_m", "anchor", "cam_right", "cam_up", "flip", "tint"]:
			pm.set_shader_parameter(u, m.get_shader_parameter(u))
		pm.set_shader_parameter("noise_tex", preload("res://shaders/smoke_noise.png"))
		var bb := mesh.get_aabb()
		pm.set_shader_parameter("foot_c", Vector2(bb.get_center().x, bb.get_center().z))
		pm.set_shader_parameter("foot_h", Vector2(bb.size.x, bb.size.z) * 0.5)
		_mats[key + "|p"] = pm
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * w * 1.1
	var g := MeshInstance3D.new()
	g.mesh = q
	g.material_override = pm
	g.position.y = 0.03
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(g)
	return root


## Felsbrocken (39. Chat): eins der 6 Bilder, an der Stelle fest ausgewürfelt (gleich nach Laden). r = Halbmesser.
static func rock(pos: Vector3, r: float, ore := false) -> Node3D:
	var n := posmod(int(floorf(pos.x * 7.0 + pos.z * 13.0)), 6) + 1
	return make("7_felsbrocken_%d" % n, r * 2.3, n % 2 == 0, Color(1.0, 0.66, 0.5) if ore else Color(0.85, 0.85, 0.85))
