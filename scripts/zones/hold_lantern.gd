## Eiserner Haken neben jeder Wegmarke (31.12.): Der Held hängt eine Laterne vom Dorffeuer daran. Solange sie brennt, kann der
## Ort nicht verschwinden (unmaking.gd). Sie ist ein echtes Licht: Kriecher meiden sie, die Laterne des Helden füllt sich hier auf.
class_name HoldLantern
extends Ort

var key := ""
var _lamp: Node3D


func _ready() -> void:
	super._ready()
	label = "Kneel – hang a lantern to hold this place"
	usable = func() -> bool: return Unmaking.it.known() and Unmaking.it.can_hold(key)
	done = func(_hero: Node3D) -> void: Unmaking.it.hold(key)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Holzbau.IRON
	iron.roughness = 0.7
	var bend := [Vector3(0, 0, 0), Vector3(0.03, 1.3, 0), Vector3(0, 2.5, 0), Vector3(0.12, 2.95, 0), Vector3(0.42, 3.12, 0), Vector3(0.7, 2.98, 0), Vector3(0.76, 2.72, 0)]
	for i in bend.size() - 1:
		Holzbau.pole(self, bend[i], bend[i + 1], 0.06)
	Holzbau.pole(self, Vector3(0, 2.1, 0), Vector3(0.36, 3.05, 0), 0.035)
	for mi in get_children():
		mi.material_override = iron
	rotation.y = PI / 4.0          # Haken quer zum Bild
	_lamp = LookProp.lantern(1.5)
	_lamp.position = Vector3(0.76, 2.2, 0)
	_lamp.visible = false
	add_child(_lamp)
	set_meta("light_kind", 3.0)
	Lights.register(self)


func _exit_tree() -> void:
	Lights.unregister(self)


func _process(_delta: float) -> void:
	_lamp.visible = Unmaking.holds(key)


func get_light_radius() -> float:
	return Config.unmake_lantern if Unmaking.holds(key) else 0.0


func can_refill_at(_pos: Vector3) -> bool:
	return false


func refills_lantern_at(pos: Vector3) -> bool:
	return Unmaking.holds(key) and global_position.distance_to(pos) < 3.0
