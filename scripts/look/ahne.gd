## Aussehen des Ahnen-Geists (23.12., Max wählte „fahler Geist“): die Heldenfigur aus loser, kalter Asche mit seiner
## Maske im Gesicht (MaskArt). Verhalten: ancestor.gd.
class_name AncestorFigure
extends Node3D

const GLOW := Color(0.55, 0.7, 1.0)
const MASK_SIZE := 0.46           # m Höhe des Maskenbilds samt Rand

var fig: Figur
var mats: Array[ShaderMaterial] = []
var flakes: CPUParticles3D


static func make(parent: Node3D, m: Dictionary) -> AncestorFigure:
	var a := AncestorFigure.new()
	parent.add_child(a)
	a.fig = Figur.make(a)
	Lights.rims.erase(a.fig.body.material_override)
	for mi: MeshInstance3D in a.fig.root.find_children("*", "MeshInstance3D", true, false):
		if mi is Kampfkunst.StaffTrail:
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = a._ash(mi != a.fig.body)
	a.mats.append(wear(a.fig, m))
	a.fig.body.lod_bias = Config.eco(3.0, 1.0)
	a.fig.art.trail.material_override.set_shader_parameter("hot_color", GLOW)
	a._shed()
	return a


func _ash(plain: bool) -> ShaderMaterial:
	var pre := AshFx.material(preload("res://shaders/ahne.gdshader"), -1)
	var m := AshFx.material(preload("res://shaders/ahne.gdshader"))
	for s: ShaderMaterial in [pre, m]:
		s.set_shader_parameter("plain", plain)
		s.set_shader_parameter("farbe", preload("res://assets/look/figur/waechter_farbe.png"))
		s.set_shader_parameter("relief", preload("res://assets/look/figur/waechter_normal.png"))
		s.set_shader_parameter("orm", preload("res://assets/look/figur/waechter_orm.png"))
		mats.append(s)
	pre.set_shader_parameter("depth", true)
	pre.next_pass = m
	return pre


## Totenmaske m als gewölbte Schale vor dem Gesicht (auch enemies/keeper.gd)
static func wear(on: Figur, face: Dictionary) -> ShaderMaterial:
	var pic := MaskArt.texture(face).get_image()
	pic.generate_mipmaps()   # im Spiel nur wenige Pixel groß
	var tex := ImageTexture.create_from_image(pic)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := Vector2(MASK_SIZE * tex.get_width() / tex.get_height(), MASK_SIZE) * 0.5
	const N := 8
	for y in N + 1:
		for x in N + 1:
			var u := Vector2(x, y) / N * 2.0 - Vector2.ONE
			st.set_uv(Vector2(x, y) / N)
			st.add_vertex(Vector3(u.x * half.x * 0.92, -u.y * half.y, -0.075 * u.x * u.x - 0.04 * u.y * u.y))
	for y in N:
		for x in N:
			var i := y * (N + 1) + x
			for k in [i, i + 1, i + N + 1, i + 1, i + N + 2, i + N + 1]:
				st.add_index(k)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0.1, 0.18)
	mi.rotation.x = -0.4   # leicht nach oben: die Kamera schaut von oben, der Kopf ist gesenkt
	var m := AshFx.material(preload("res://shaders/ahne_maske.gdshader"), 1)
	m.set_shader_parameter("bild", tex)
	mi.material_override = m
	on.attach("Head", mi)
	return m


## Aschefetzen lösen sich vom Leib und steigen auf
func _shed() -> void:
	flakes = CPUParticles3D.new()
	flakes.emitting = false
	flakes.amount = Config.eco(46, 20)
	flakes.lifetime = 1.6
	flakes.local_coords = false
	flakes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flakes.emission_box_extents = Vector3(0.28, 0.45, 0.28)
	flakes.position.y = 0.55
	flakes.direction = Vector3.UP
	flakes.spread = 35.0
	flakes.gravity = Vector3(0.25, 0.35, 0)
	flakes.initial_velocity_min = 0.1
	flakes.initial_velocity_max = 0.45
	flakes.scale_amount_min = 0.35
	flakes.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.06
	q.material = ImpactFx.dot_material()
	flakes.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(GLOW, 0.75))
	g.add_point(0.25, Color(0.3, 0.29, 0.3, 0.6))
	g.set_color(g.get_point_count() - 1, Color(0.15, 0.15, 0.16, 0.0))
	flakes.color_ramp = g
	add_child(flakes)
	flakes.emitting = true


## 0 = verweht, 1 = da; ground = Bodenhöhe unter ihm (die Beine lösen sich darüber auf)
func set_form(k: float, ground: float) -> void:
	for m in mats:
		m.set_shader_parameter("form", k)
		m.set_shader_parameter("ground", ground)
	flakes.emitting = k > 0.3
