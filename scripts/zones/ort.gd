## Eine Stelle, an der der Held niederkniet, bis etwas geschieht (Knopf in ui/gather_button.gd, player.pray): Heimweg-Schrein,
## Treppen, Schwarzglas und Glutportal der Gruft, Feuer und Tor der ersten Nacht. Weggehen oder ein Treffer bricht ab. seconds = 0: sofort.
class_name Ort
extends Node3D

var label := "Kneel"
var reach := 2.6                   # m; liegen zwei Stellen nah, zählt die mit der kleineren Reichweite
var seconds := 3.0
var move := "Fixing_Kneeling"       # Bewegung des Helden (Figur.WORK)
var usable := func() -> bool: return true
var begun := func() -> void: pass
var stopped := func() -> void: pass
var done := func(_hero: Node3D) -> void: pass


func _ready() -> void:
	add_to_group("shrines")


func ready_now() -> bool:
	return usable.call()
