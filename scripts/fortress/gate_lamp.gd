## Torfeuer: zwei Feuerschalen draußen vor dem Tor, dazu (30. Chat, Max: „es soll hell sein“) Wandfackeln an beiden
## Tortürmen – außen und innen – und eine Laterne im Torbogen. Ein Lichtkreis mitten im Tor erhellt beide Seiten,
## damit man Angreifer am Tor sieht und Bewohner beim Hinausgehen nicht direkt in ein Kriecher-Rudel laufen.
## Brennt, solange das Hauptfeuer der Festung brennt. Füllt die Laterne nicht auf.
extends Node3D

var _lights: Array[OmniLight3D] = []
var _flames: Array[MeshInstance3D] = []
var _lamp: Node3D
var _soot := StandardMaterial3D.new()
var _fort: Node
var _t := 0.0


func _ready() -> void:
	for side in [-1, 1]:   # Körbe und Halter gehören zum Tor-Modell
		_flame(Vector2(0.9, 1.5), Vector3(side * 3.6, 0.8, -3.6))
		for z in [-2.9, 2.9]:
			_flame(Vector2(0.5, 0.95), Vector3(side * 4.0, 3.55, z))
	_soot.albedo_color = Color(0.05, 0.045, 0.04)
	_lamp = LookProp.lantern(1.9)
	_lamp.position = Vector3(0, 4.75, 0.35)
	add_child(_lamp)
	# echtes Licht auf beiden Seiten des Tors (die Mauer selbst wirft kein Licht hindurch)
	for z in [-3.6, 2.2]:
		var l := OmniLight3D.new()
		l.light_color = Color(1, 0.62, 0.32)
		l.omni_attenuation = 0.7
		l.shadow_enabled = false
		l.position = Vector3(0, 3.5, z)
		add_child(l)
		_lights.append(l)
	Lights.register(self)


func _flame(size: Vector2, at: Vector3) -> void:
	_flames.append(LookProp.flame(size, at, _flames.size() * 0.37))
	add_child(_flames[-1])


func _exit_tree() -> void:
	Lights.unregister(self)


func get_light_radius() -> float:
	if _fort and not _fort.is_fire_burning() or not FirstNight.lit_at(global_position):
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
	_lamp.visible = r > 0.0
	var dark := Lights.night < 0.35   # am Tag aus: rußiges Glas, kein Schein
	_lamp.get_child(1).visible = not dark
	(_lamp.get_child(0) as MeshInstance3D).set_surface_override_material(1, _soot if dark else null)
	for f in _flames:
		f.visible = r > 0.0
	if r > 0.0:
		var flick := sin(_t * 9.0) * 0.08 + sin(_t * 17.0) * 0.05
		for l in _lights:
			l.omni_range = r * 1.1
			l.light_energy = lerpf(0.7, 2.0, Lights.night) * (1.0 + flick)
		for f in _flames:
			f.scale.y = 1.0 + flick * 2.0
