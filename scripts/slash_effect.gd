## Kurz sichtbarer Bogen für Hiebe (Sichel, Sense, Fächer-Formen). 16.12. (Max: „der Schlag deckt die Waben auf“):
## der Bogen fährt in cast_indicator.SWEEP von einer Seite zur anderen – im selben Takt glühen die Waben darunter auf –
## und zieht eine verblassende Spur hinter sich her. Leuchtet additiv wie die Waben.
extends MeshInstance3D

const SWEEP := 0.16
const LIFETIME := 0.32
const STEPS := 14
var _t := 0.0
var _radius := 1.0
var _half := 1.0
var _col := Color.WHITE
var _imesh := ImmediateMesh.new()


func setup(radius: float, angle_deg: float, strong: bool) -> void:
	_radius = radius
	_half = deg_to_rad(angle_deg) / 2.0
	_col = Color(1, 0.45, 0.2) if strong else Color(0.95, 0.88, 0.75)
	mesh = _imesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	material_override = mat


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFETIME:
		queue_free()
		return
	var head := minf(_t / SWEEP, 1.0)              # wie weit der Bogen schon gefahren ist (0 … 1)
	var fade := clampf(1.0 - (_t - SWEEP) / (LIFETIME - SWEEP), 0.0, 1.0)
	_imesh.clear_surfaces()
	_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := maxi(1, int(STEPS * head))
	for i in n + 1:
		var k := float(i) / STEPS
		var a := -_half + 2.0 * _half * k
		var trail := clampf(1.0 - (head - k) * 2.5, 0.15, 1.0) * fade   # vorn hell, hinten verblasst
		for r in [_radius * 0.35, _radius]:
			_imesh.surface_set_color(Color(_col, 0.75 * trail))
			_imesh.surface_add_vertex(Vector3(sin(a) * r, 0, cos(a) * r))
	_imesh.surface_end()
