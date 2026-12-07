## Torfeuer: zwei Feuerschalen draußen vor dem Tor, dazu (30. Chat, Max: „es soll hell sein“) Wandfackeln an beiden
## Tortürmen – außen und innen – und eine Laterne im Torbogen. Ein Lichtkreis mitten im Tor erhellt beide Seiten,
## damit man Angreifer am Tor sieht und Bewohner beim Hinausgehen nicht direkt in ein Kriecher-Rudel laufen.
## Brennt, solange das Hauptfeuer der Festung brennt. Füllt die Laterne nicht auf.
extends Node3D

var _lights: Array[OmniLight3D] = []
var _flames: Array[MeshInstance3D] = []
var _fort: Node
var _t := 0.0


const FRONT := 3.6      # m – so weit vor der Mauermitte stehen die Feuerschalen (draußen)
const TOWER_X := 4.6    # m – Mitte der Tortürme (world.gd: halbes Tor + 1,6)
const TOWER_Z := 2.5    # m – Vorder-/Rückseite der Tortürme (halbe Mauerdicke + 1)


func _ready() -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.33, 0.31, 0.29)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.16, 0.15, 0.15)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1, 0.6, 0.2)
	for side in [-1, 1]:
		# Feuerschale draußen vor dem Tor
		_part(_cyl(0.4, 0.2, 0.9), stone, Vector3(side * 3.6, 0.45, -FRONT))
		_flames.append(_part(_cyl(0.0, 0.3, 0.7), fm, Vector3(side * 3.6, 1.25, -FRONT)))
		# Wandfackeln an den Tortürmen, außen und innen: Halter + Flamme in 3,6 m Höhe
		for face in [-1, 1]:
			var z: float = face * (TOWER_Z + 0.25)
			_part(_box(Vector3(0.12, 0.7, 0.35)), iron, Vector3(side * (TOWER_X - 0.6), 3.3, z))
			_part(_cyl(0.16, 0.08, 0.3), iron, Vector3(side * (TOWER_X - 0.6), 3.7, z + face * 0.15))
			_flames.append(_part(_cyl(0.0, 0.17, 0.5), fm, Vector3(side * (TOWER_X - 0.6), 4.1, z + face * 0.15)))
	# Laterne im Torbogen (hängt an einer Kette unter dem Bogen in 6,5 m Höhe)
	_part(_box(Vector3(0.05, 1.2, 0.05)), iron, Vector3(0, 5.9, 0))
	_part(_box(Vector3(0.5, 0.08, 0.5)), iron, Vector3(0, 5.3, 0))
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_color = Color(1, 0.78, 0.42)
	_flames.append(_part(_box(Vector3(0.36, 0.5, 0.36)), glass, Vector3(0, 4.98, 0)))
	_part(_box(Vector3(0.5, 0.08, 0.5)), iron, Vector3(0, 4.69, 0))
	# echtes Licht auf beiden Seiten des Tors (die Mauer selbst wirft kein Licht hindurch)
	for z in [-FRONT, FRONT * 0.6]:
		var l := OmniLight3D.new()
		l.light_color = Color(1, 0.62, 0.32)
		l.omni_attenuation = 0.7
		l.shadow_enabled = false
		l.position = Vector3(0, 3.5, z)
		add_child(l)
		_lights.append(l)
	MeshMerge.merge(self, _flames)   # 31. Chat (FPS): Schalen und Halter zu einem Mesh
	Lights.register(self)


func _part(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var cm := CylinderMesh.new()
	cm.top_radius = top
	cm.bottom_radius = bottom
	cm.height = h
	cm.radial_segments = 6
	return cm


func _box(size: Vector3) -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = size
	return bm


func _exit_tree() -> void:
	Lights.unregister(self)


func get_light_radius() -> float:
	if _fort and not _fort.is_fire_burning():
		return 0.0
	return Config.gate_light_radius


## Feste Lichtquelle (Kriecher meiden sie), füllt aber die Laterne nicht auf.
func can_refill_at(_pos: Vector3) -> bool:
	return false


func _process(delta: float) -> void:
	if _fort == null:
		_fort = get_tree().get_first_node_in_group("fortress")
	_t += delta
	var r := get_light_radius()
	for l in _lights:
		l.visible = r > 0.0
	for f in _flames:
		f.visible = r > 0.0
	if r > 0.0:
		var flick := sin(_t * 9.0) * 0.08 + sin(_t * 17.0) * 0.05
		for l in _lights:
			l.omni_range = r * 1.1
			l.light_energy = 2.0 * (1.0 + flick)
		for f in _flames:
			f.scale.y = 1.0 + flick * 2.0
