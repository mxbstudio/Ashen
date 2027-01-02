## Sichtbares Getreide der Farm (23.12., Max: „Man sieht nicht, wie das Getreide wächst“): Halme, die
## frei um den Hof stehen (30.12.) und mit der echten Reife (BuildingFarming.cell_state/cell_t) wachsen. Ein MultiMesh je
## Farm; beim Wachsen ändert sich nur ein Shader-Wert je Beet (shaders/getreide.gdshader).
class_name FieldCrops
extends Node3D

const STEP := 0.2                  # m zwischen den Büscheln
const STALKS := 4                  # Halme je Büschel
const HEIGHTS := [0.0, 0.35, 0.62, 0.8, 1.0]
const MAX_CELLS := 24              # wie cells[] im Shader

static var _clump: ArrayMesh

var _mat := ShaderMaterial.new()
var _cut := {}                     # Beet -> true: abgeerntet, noch nicht neu gesät (Stoppeln)
var _last: Array = []
var _first := 0                    # dieses und die nächsten _count Beete der Farm stehen hier
var _count := 0



## q = das Haupthaus oder ein Flügel der Farm, um den das Getreide steht.
func _init(farm: Building, q: Node3D) -> void:
	position = q.position - farm.position
	var n := Building.BEDS * farm.level
	_first = 0 if q == farm else n + Building.WING_BEDS * farm.wings.find(q)
	_count = n if q == farm else Building.WING_BEDS
	_mat.shader = preload("res://shaders/getreide.gdshader")
	_mat.set_shader_parameter("cam_right", LookProp.CAM.x)
	add_child(_stalks(farm, q))


## reap = Beet -> Anteil, der schon gemäht ist (im Shader 1 + Anteil).
func update(all: Array, times: Array, reap := {}) -> void:
	var state := all.slice(_first, _first + _count)
	var time := times.slice(_first, _first + _count)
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
			v[i] = 1.0 + reap.get(_first + i, 0.0) if state[i] == 2 else clampf(time[i] / maxf(Config.field_grow_seconds, 1.0), 0.0, 1.0)
	_last = state.duplicate()
	_mat.set_shader_parameter("cells", v)


## Büschel ohne Reihen und ohne gerade Kanten: Rauschen macht Rand und Dichte ungleichmäßig, jedes gehört zum nächsten Beet.
func _stalks(farm: Building, q: Node3D) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(q.position)
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi() % 1000
	noise.frequency = 0.45
	var beds := range(_first, _first + _count).map(func(i): return farm.farming._cell_local(i) - position)
	var step: float = Config.eco(STEP, STEP * 1.35)
	var at: Array = []             # [Ort, Beet, wie weit außen im Beet (0…1)]
	var n := ceili(Config.yard_reach / step)
	for ix in range(-n, n + 1):
		for iz in range(-n, n + 1):
			var p := Vector3(ix + rng.randf_range(-0.5, 0.5), 0, iz + rng.randf_range(-0.5, 0.5)) * step
			var r := p.length()
			var near := 0
			for i in beds.size():
				if p.distance_squared_to(beds[i]) < p.distance_squared_to(beds[near]):
					near = i
			var rim := minf(minf(r - Config.farm_yard, Config.yard_reach - 0.25 + noise.get_noise_2d(p.z, p.x) * 1.4 - r), 1.0 - p.distance_to(beds[near]))
			if rng.randf() < 0.45 + rim * 1.3 + noise.get_noise_2d(p.x, p.z) * 1.6 and rim > -0.25:
				at.append([p, near, clampf((r - beds[near].length()) / 1.1 + 0.5, 0.0, 1.0)])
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
