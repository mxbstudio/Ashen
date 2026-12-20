extends Node
## Bautest (19.12.): setzt jede Gebäudeart über das Baumenü, baut sie bis Stufe 3 und meldet SCRIPT ERRORs.
## KINDS="herbgarden farm" (leer = alle). Aufruf: ~/gd/godot --headless res://tools/pruefen/bauen.tscn
func _ready() -> void:
	await get_tree().process_frame
	Config.render_auto = false
	Run.begin("", "bach", 0, [])
	Run.pending = "start"
	var m = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(m)
	get_tree().current_scene = m
	for i in 30:
		await get_tree().process_frame
	var f = m.get_node("Fortress")
	var bp = null
	for n in m.find_children("*", "", true, false):
		if n.get_script() and str(n.get_script().resource_path).ends_with("build_panel.gd"):
			bp = n
	print("bp=", bp)
	var kinds = OS.get_environment("KINDS").split(" ", false)
	if kinds.is_empty():
		kinds = load("res://scripts/fortress/building.gd").NAMES.keys()
	for k in kinds:
		for g in ["holz","stein","bretter","stoff","eisen","werkzeug","holzkohle"]:
			f.add_good(g, 500)
		print("== ", k)
		bp.open()
		await get_tree().process_frame
		bp._start_placing(k)
		for i in 5: await get_tree().process_frame
		print("   pos ", bp._pos, " why=", f.construction.place_blocker(bp._pos, k))
		var pos = bp._pos
		bp._end_placing(); bp.close()
		var b = f.construction.add_site(k, pos)
		for i in 5: await get_tree().process_frame
		for l in 3:
			b.improve()
			print("   level ", b.level)
			for i in 20: await get_tree().process_frame
	print("BAUTEST fertig")
	get_tree().quit()
