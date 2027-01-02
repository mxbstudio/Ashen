## Ertrunkener (1.1.): liegt in The Drowned Nave unter dem schwarzen Wasser und steht auf, wenn ihn die Ringe des Helden erreichen
## (zones/flut.gd). Kämpft wie ein Verlorener, aber schneller und mit weniger Leben.
extends "res://scripts/enemies/lost.gd"


func _build() -> void:
	super._build()
	is_lost = false
	bleeds = 0.4
	max_hp = Config.hp_drowned
	speed *= 1.35
	hit_radius = 0.5
	xp = Config.xp_drowned


func _body() -> void:
	use_figure("wiedergaenger", 1.2)


func _bar_height() -> float:
	return 2.0
