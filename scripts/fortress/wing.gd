## Flügel eines großen Betriebs (1.1.2027, Max: „jedes Gebäude nur ein Mal, dafür richtig weit ausbaubar“): steht neben dem
## Haupthaus main und gehört ganz zu ihm. Arbeiter, Waren und Menü hat nur das Haupthaus; hier sind Lage, Modell und Mauern.
class_name Wing
extends Node3D

var main: Building
var kind: String:
	get: return main.kind
var built: bool:
	get: return main.built
var faces := false                 # wie Building: Tür nach +x
var floors := 0                    # aufgestockte Geschosse
var door := Vector3.ZERO           # quarter.gd
var tower := Vector2.INF
var look: Node3D
var _house: Node3D
var herd: Node3D                   # Stall: die Tiere, die hier wohnen


func _init(b: Building, pos: Vector3, fx: bool, n: int) -> void:
	main = b
	position = pos
	faces = fx
	floors = n


func _ready() -> void:
	add_to_group("wings")
	main.tree_exiting.connect(queue_free)
	Lights.register_occluder.call_deferred(self)


func _exit_tree() -> void:
	Lights.unregister_occluder(self)
	if is_instance_valid(look):
		LookProp.set_lit(look, false)


func look_file() -> String:
	return BuildingData.wing_file(kind, floors, position)


## Modell und Mauern (neu) aufstellen.
func build() -> void:
	clear()
	_house = Node3D.new()
	add_child(_house)
	look = LookProp.building(look_file(), faces)
	_house.add_child(look)
	BuildingModel.bodies(self, _house, false)
	MeshMerge.merge(_house)


## Das Haupthaus wird versetzt: abbauen, build() stellt ihn wieder auf.
func clear() -> void:
	if is_instance_valid(look):
		LookProp.set_lit(look, false)
	if _house:
		_house.queue_free()
	_house = null
	look = null


func footprint() -> Vector2:
	return BuildingData.footprint(kind, faces)


func rect() -> Array:
	return BuildingData.rect(position, footprint())


func display_name() -> String:
	return main.display_name()


func shadow_radius() -> float:
	return main.shadow_radius() if is_instance_valid(look) else 0.0
