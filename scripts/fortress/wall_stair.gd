## Eine Treppe hinauf auf den Wehrgang (22. Chat, Wunsch Max: „ganze Mauer auf einmal“).
## Benimmt sich für Bewohner und Hüter wie ein Wachturm: unten work_spot(), oben top_position().
extends Node3D

const WALL_TOP := 12.0             # world.WALL_HEIGHT – oben auf der Mauer
const WALK_Z := -11.2              # Wehrgang: auf der Mauerkrone, etwas zur Lagerseite hin

const RUN := 12.5                  # so lang ist die Treppe (steigt 12 m)

var kind := "wallstair"
var built := true
var level := 1
var side := 1.0                    # Treppe steigt in diese x-Richtung an


func _ready() -> void:
	add_to_group("climbables")


## Fuß der Treppe (im Lager).
func work_spot() -> Vector3:
	return Vector3(global_position.x, 0, -8.8)


## Oben am Ende der Treppe.
func top_position() -> Vector3:
	return Vector3(global_position.x + side * RUN, WALL_TOP, WALK_Z)


func climbable() -> bool:
	return true


func climb_range_bonus() -> float:
	return Config.wallwalk_climb_range


func display_name() -> String:
	return "Wehrgang"
