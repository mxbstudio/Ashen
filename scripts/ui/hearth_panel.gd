## Menü am Dorffeuer (31.12.): oben die Portale (portal_map.gd), die Aschekarte (unmaking_map.gd), die Endgame-Builds (builds_page.gd) und der Ausbau zum Festplatz, darunter die Glutrunen im Feuer (rune_panel.gd). Geöffnet vom Knopf
## am Feuer (build_button.gd).
extends "res://scripts/ui/talent_panel.gd"


func _sockets() -> RuneSockets:
	return fortress.hearth


func _make_button() -> void:
	set_process(false)


func _rows() -> void:
	_box.get_parent().move_child(_box, 0)
	if not FirstNight.on():
		var portals := PortalMap.new()
		portals.close = close
		_box.add_child(portals)
	if Unmaking.it.known():
		_box.add_child(UnmakingMap.new())
		var page := BuildsPage.new()
		page.player = player
		page.close = close
		_box.add_child(page)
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
