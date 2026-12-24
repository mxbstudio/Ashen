## Glutrunen im Bild (24.12.): Runenstein aus Basalt und das Siegel, das sich in den Boden brennt.
## Bilder: tools/runen/runen_backen.py.
class_name RuneFx

const CARVE := preload("res://assets/look/runen/kerbe.png")
static var _slab: ArrayMesh


## Runenstein, h m hoch, Vorderseite +z. Shader-Werte: fill (0…1 gefüllt), heat (0,6 ruhig … 2 weißglühend), light.
static func stone(id: String, h: float) -> MeshInstance3D:
	if _slab == null:   # fünf Lagen des Umrisses hintereinander: von vorn ein Stein mit dicker Bruchkante
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 5:
			for v: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				st.set_color(Color(i / 4.0, 0, 0))
				st.set_uv(v)
				st.add_vertex(Vector3(v.x - 0.5, 0.5 - v.y, (i - 2) * 0.034) * (1.0 if i in [1, 2, 3] else 0.985))
		_slab = st.commit()
	var m := _material(preload("res://shaders/rune_stein.gdshader"), id, 2)
	m.set_shader_parameter("stein", preload("res://assets/look/runen/stein.webp"))
	var mi := MeshInstance3D.new()
	mi.mesh = _slab
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * h
	return mi


## Siegel der Rune id brennt sich bei `at` in den Boden (Halbmesser r) und verlischt nach `life` s.
static func seal(parent: Node, at: Vector3, id: String, r: float, life := 1.6, power := 1.0) -> ShaderMaterial:
	var m := _material(preload("res://shaders/rune_siegel.gdshader"), id, 0)
	m.set_shader_parameter("siegel", preload("res://assets/look/runen/siegel.png"))
	m.set_shader_parameter("life", life)
	m.set_shader_parameter("power", power)
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * r * 3.0   # der Ring liegt bei zwei Dritteln, Risse reichen weiter
	var mi := AshFx.node(parent, q, m)
	mi.global_position = HexField.ground(Vector2(at.x, at.z)) + Vector3(0, 0.05, 0)
	mi.rotation.y = PI / 4.0   # aufrecht für die Spielkamera
	AshFx._run(mi, m, "age", life, life)
	return m


static func _material(shader: Shader, id: String, over: int) -> ShaderMaterial:
	var m := AshFx.material(shader, over)
	m.set_shader_parameter("kerbe", CARVE)
	m.set_shader_parameter("cell", float(RuneData.ORDER.find(id)))
	return m
