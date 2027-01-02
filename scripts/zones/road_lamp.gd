## Laterne an der Straße (2.1.): eiserner Haken, daran eine Flamme, die vom Talg lebt. Je weniger darin ist (fat), desto kleiner und
## unruhiger brennt sie. Ein echtes Licht: Kriecher meiden es, die Laterne des Helden füllt sich hier auf. Steht an der Straße
## (lantern_road.gd, first_road.gd) und an den Orten, die der Held hält (hold_lantern.gd).
class_name RoadLamp
extends Node3D

const LIGHT := 3.4                 # Art der Lichtquelle (aschewelt.gdshader): wie eine Laterne, aber kräftiger
const PALE := Color(1.0, 0.86, 0.64)

var fat := 1.0                     # 0 … 1
var lit := false
var reach := 7.5                   # m Lichtkreis
var _lamp: Node3D
var _glows := []                   # [Knoten, volle Stärke]
var _shine: OmniLight3D
var _t := randf() * 9.0
var _shown := 0.0                  # so weit brennt sie schon
var _fall := 0.0                   # s, seit der Boden unter ihr fort ist


func _ready() -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Holzbau.IRON
	iron.roughness = 0.7
	var bend := [Vector3(0, 0, 0), Vector3(0.03, 1.3, 0), Vector3(0, 2.5, 0), Vector3(0.12, 2.95, 0), Vector3(0.42, 3.12, 0), Vector3(0.7, 2.98, 0), Vector3(0.76, 2.72, 0)]
	for i in bend.size() - 1:
		Holzbau.pole(self, bend[i], bend[i + 1], 0.06)
	Holzbau.pole(self, Vector3(0, 2.1, 0), Vector3(0.36, 3.05, 0), 0.035)
	for mi in get_children():
		mi.material_override = iron
		mi.layers = 2              # ihr eigenes Licht trifft den Haken nicht, sonst leuchtet das Eisen
	_lamp = LookProp.lantern(1.5)
	_lamp.position = Vector3(0.76, 2.2, 0)
	add_child(_lamp)
	for g in _lamp.get_children():
		if g.get("material_override") is ShaderMaterial:
			_glows.append([g, g.material_override.get_shader_parameter("strength")])
	for z in [[4.6, 0.6, PALE], [0.62, 1.5, PALE.lightened(0.2)]]:   # weiter Schein, heller Kern
		var g := Wegmarken.glow(Vector3.ZERO, z[2], z[0], z[1])
		_lamp.add_child(g)
		_glows.append([g, z[1]])
	_shine = OmniLight3D.new()
	_shine.light_color = PALE
	_shine.omni_range = 6.0
	_shine.light_cull_mask = 1
	_shine.position = Vector3(0.2, -0.3, 0.2)
	_lamp.add_child(_shine)
	set_meta("light_kind", LIGHT)
	_burn(0.0)
	Lights.register(self)


func _exit_tree() -> void:
	Lights.unregister(self)


func _process(delta: float) -> void:
	_t += delta
	_shown = move_toward(_shown, 1.0 if lit else 0.0, delta * (1.6 if lit else 4.0))
	_burn(_flame())
	if _fall > 0.0:
		_fall += delta
		rotation.z += delta * 0.35 * _fall
		rotation.x -= delta * 0.2 * _fall
		position.y -= delta * 2.2 * _fall
		visible = _fall < 2.2


## So stark brennt sie gerade (0 … 1): voll ruhig, fast leer zuckt sie.
func _flame() -> float:
	var z := sin(_t * 23.0) * 0.5 + sin(_t * 37.0 + 1.0) * 0.5
	return clampf(fat * (1.0 - 0.05 * absf(z)) - (1.0 - fat) * fat * 1.3 * maxf(z, 0.0), 0.0, 1.0) * _shown


func _burn(k: float) -> void:
	_shine.light_energy = 2.5 * k
	for g in _glows:
		g[0].visible = k > 0.01
		g[0].material_override.set_shader_parameter("strength", g[1] * k)
	_glows[-1][0].global_position = _lamp.global_position + Vector3(0.4, 0.38, 0.4)   # vor dem Gitter


## Mitte der Flamme.
func flame_pos() -> Vector3:
	return _lamp.global_position


func drop() -> void:
	lit = false
	_fall = maxf(_fall, 0.01)


func get_light_radius() -> float:
	return reach * (0.35 + 0.65 * fat) * smoothstep(0.0, 0.6, _shown)


func can_refill_at(_pos: Vector3) -> bool:
	return false


func refills_lantern_at(pos: Vector3) -> bool:
	return lit and global_position.distance_to(pos) < 3.0


## Kessel mit Talg, den die Leute tragen.
static func kettle() -> Node3D:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.07, 0.065, 0.06)
	iron.roughness = 0.5
	iron.metallic = 0.5
	var fat_mat := StandardMaterial3D.new()
	fat_mat.albedo_color = Color(0.8, 0.72, 0.56)
	fat_mat.roughness = 0.35
	var pot := CylinderMesh.new()
	pot.top_radius = 0.17
	pot.bottom_radius = 0.12
	pot.height = 0.26
	var top := CylinderMesh.new()
	top.top_radius = 0.145
	top.bottom_radius = 0.145
	top.height = 0.02
	var bail := TorusMesh.new()
	bail.inner_radius = 0.15
	bail.outer_radius = 0.165
	var n := Node3D.new()
	for p in [[pot, iron, Vector3.ZERO, 0.0], [top, fat_mat, Vector3(0, 0.128, 0), 0.0], [bail, iron, Vector3(0, 0.13, 0), PI / 2.0]]:
		var mi := MeshInstance3D.new()
		mi.mesh = p[0]
		mi.material_override = p[1]
		mi.position = p[2]
		mi.rotation.x = p[3]
		n.add_child(mi)
	return n
