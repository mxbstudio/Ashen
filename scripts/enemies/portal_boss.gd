## Gemeinsames der Endbosse in der Monsterwelt (zones/monsterwelt.gd): Name und Balken, kein Licht schreckt sie, immer wach.
extends EnemyBase

var boss_name := ""
var tier := 0                      # wie boss.gd: für Balken und Beute
var mini := 1
var again := false                 # nur The Grave Warden steht ein zweites Mal auf
var world: Monsterwelt
var _t := 0.0


func _build() -> void:
	bleeds = 0.0
	xp = Config.xp_portal_boss
	light_shy = false
	shake = 0.6


func is_engaged() -> bool:
	return is_alive()
