## Sichtbares Getreide der Farm (23.12., Max: „Man sieht nicht, wie das Getreide wächst“): Ackerfurchen und Halme je
## Beet, die mit der echten Reife (BuildingFarming.cell_state/cell_t) wachsen. Ein MultiMesh und ein Boden-Netz je
## Farm; beim Wachsen ändert sich nur ein Shader-Wert je Beet (shaders/getreide.gdshader).
class_name FieldCrops
extends Node3D

const ROW := 0.25                  # m zwischen den Reihen (= Furchen)
const STEP := 0.17                 # m zwischen den Büscheln
const STALKS := 4                  # Halme je Büschel
const HEIGHTS := [0.0, 0.35, 0.62, 0.8, 1.0]
const MAX_CELLS := 24              # wie cells[] im Shader

static var _clump: ArrayMesh

var _mat := ShaderMaterial.new()
var _cut := {}                     # Beet -> true: abgeerntet, noch nicht neu gesät (Stoppeln)
var _last: Array = []


func _init(plots: Array) -> void:
	_mat.shader = preload("res://shaders/getreide.gdshader")
	_mat.set_shader_parameter("cam_right", LookProp.CAM.x)
	add_child(_soil(plots))
	add_child(_stalks(plots))


## reap = Beet -> Anteil, der schon gemäht ist (im Shader 1 + Anteil).
func update(state: Array, time: Array, reap := {}) -> void:
	var v := PackedFloat32Array()
	v.resize(MAX_CELLS)
	v.fill(-1.0)
	for i in mini(state.size(), MAX_CELLS):
		if state[i] == 0:
			if i < _last.size() and _last[i] == 2:
				_cut[i] = true
			v[i] = -2.0 if _cut.has(i) else -1.0
		else:
			_cut.erase(i)
			v[i] = 1.0 + reap.get(i, 0.0) if state[i] == 2 else clampf(time[i] / maxf(Config.field_grow_seconds, 1.0), 0.0, 1.0)
	_last = state.duplicate()
	_mat.set_shader_parameter("cells", v)


func _stalks(plots: Array) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var step: float = Config.eco(STEP, STEP * 1.8)
	var at: Array = []             # [Ort, Beet, wie weit außen im Beet (0…1)]
	var mid: float = (Config.farm_yard + Config.yard_reach) * 0.5
	for k in plots.size():
		var a := deg_to_rad(30.0 + 60.0 * plots[k])
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x)
		var t := ceilf((Config.farm_yard + 0.15) / ROW) * ROW
		while t < Config.yard_reach - 0.1:
			var row := 0 if t < mid else 1
			var l := 0.06
			while l < t * tan(PI / 6.0) - 0.05:
				for sg in 2:
					var rim := minf(t - Config.farm_yard, minf(Config.yard_reach - t, t * tan(PI / 6.0) - l))
					if rng.randf() > 0.55 + rim * 1.4:   # zum Rand hin lückig
						continue
					at.append([d * (t + rng.randf_range(-0.06, 0.06)) + side * (l + rng.randf_range(-0.05, 0.05)) * (sg * 2 - 1),
							k * Building.PLOT_CELLS + row * 2 + sg,
							(t - (mid if row == 1 else Config.farm_yard)) / (mid - Config.farm_yard)])
				l += step
			t += ROW
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _clump_mesh()
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, Transform3D(Basis(), at[i][0]))
		mm.set_instance_custom_data(i, Color(at[i][1], rng.randf(), at[i][2], 0))
	mm.custom_aabb = AABB(Vector3(-5, 0, -5), Vector3(10, 1.5, 10))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Ein Büschel: STALKS flache Bänder; Breite, Höhe und Biegung macht der Shader.
static func _clump_mesh() -> ArrayMesh:
	if _clump:
		return _clump
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in STALKS:
		var foot := Vector3(0.06 * cos(s * 2.4), 0, 0.06 * sin(s * 2.4)) * (0.5 + 0.3 * s)
		for i in HEIGHTS.size() - 1:
			for c in [[-1, i], [1, i], [1, i + 1], [-1, i], [1, i + 1], [-1, i + 1]]:
				st.set_uv(Vector2(c[0], HEIGHTS[c[1]]))
				st.set_uv2(Vector2(fposmod(s * 0.618, 1.0), 0))
				st.set_normal(Vector3.UP)
				st.add_vertex(foot)
	_clump = st.commit()
	return _clump


func _soil(plots: Array) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in plots:
		var a := deg_to_rad(30.0 + 60.0 * s)
		for v in BuildingModel.wedge_mesh(s).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			st.set_uv2(Vector2(cos(a), sin(a)))
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/acker.gdshader")
	m.render_priority = Material.RENDER_PRIORITY_MIN
	m.set_shader_parameter("noise_tex", preload("res://shaders/smoke_noise.png"))
	m.set_shader_parameter("t0", Config.farm_yard)
	m.set_shader_parameter("t1", Config.yard_reach)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.position.y = 0.05
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
