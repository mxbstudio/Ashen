## Geist einer Wache des alten Hüters (keeper.gd, ab Nacht 15): steigt aus der Asche, kämpft wie ein Verlorener, vergeht mit seinem Herrn.
extends "res://scripts/enemies/lost.gd"


func _build() -> void:
	super._build()
	is_lost = false
	max_hp = Config.hp_shade
	hit_radius = 0.5
	xp = 2
	siege_marked = true


func _body() -> void:
	use_figure("wiedergaenger", 0.0, 1.05)
	_fig.mat.albedo_color = Color(0.55, 0.72, 1.15)
	_base_colors[0] = _fig.mat.albedo_color


func _bar_height() -> float:
	return 2.0


func fade() -> void:
	_convert_t = 0.001   # vergeht wie ein Bekehrter: ohne Beute und ohne Glut
	_die()
