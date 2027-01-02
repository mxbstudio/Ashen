## Eiserner Haken neben jeder Wegmarke (31.12.): Der Held hängt eine Laterne vom Dorffeuer daran. Solange sie brennt, kann der
## Ort nicht verschwinden (unmaking.gd). Abends bringt ihr jemand Talg; reicht er nicht, brennt sie klein (lantern_road.gd).
class_name HoldLantern
extends Ort

var key := ""
var _lamp := RoadLamp.new()


func _ready() -> void:
	super._ready()
	label = "Kneel – hang a lantern to hold this place"
	usable = func() -> bool: return Unmaking.it.known() and Unmaking.it.can_hold(key)
	done = func(_hero: Node3D) -> void: Unmaking.it.hold(key)
	rotation.y = PI / 4.0          # Haken quer zum Bild
	_lamp.reach = Config.unmake_lantern
	add_child(_lamp)


func _process(_delta: float) -> void:
	_lamp.lit = Unmaking.holds(key)
	_lamp.fat = 0.25 if key in LanternRoad.it.dry else 1.0
