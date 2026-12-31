## Menü am Dorffeuer (31.12.): Glutrunen im Feuer (rune_panel.gd), darunter der Ausbau zum Festplatz. Geöffnet vom Knopf
## am Feuer (build_button.gd).
extends "res://scripts/ui/talent_panel.gd"


func _sockets() -> RuneSockets:
	return fortress.hearth


func _make_button() -> void:
	set_process(false)


func _rows() -> void:
	if fortress._has_built("festground") or not fortress.growth.kind_unlocked("festground"):
		return
	var why: String = fortress.construction.convert_blocker("festground")
	_box.add_child(_left("Feast Ground", 30, Color(1, 0.75, 0.4)))
	var b := UiStyle.button("Upgrade the campfire\n%s" % (why if why != "" else BuildingData.cost_text(fortress.construction.convert_cost("festground"))),
			Color(0.7, 0.75, 0.85), 21, Vector2(0, 84))
	b.disabled = why != ""
	b.pressed.connect(func() -> void:
		fortress.construction.fire_to_fest()
		_rebuild())
	_box.add_child(b)
