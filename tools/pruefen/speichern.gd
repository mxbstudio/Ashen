extends Node
## Speichertest (20.12.): baut ein kleines Dorf, lässt einen Tag laufen, speichert, lädt den Stand in ein frisches Spiel
## und vergleicht die gespeicherten Daten danach. Meldet SCRIPT ERRORs und Unterschiede.
## Aufruf: ~/gd/godot --headless res://tools/pruefen/speichern.tscn
const KINDS := ["kitchen", "woodcutter", "farm", "house", "stall", "workshop", "cemetery", "storehouse"]


func _ready() -> void:
	await get_tree().process_frame
	Config.render_auto = false
	Config.siege_first_night = 9999
	var m := await _new_game()
	var f: Fortress = m.get_node("Fortress")
	for g in ["holz", "stein", "bretter", "stoff", "eisen", "werkzeug", "holzkohle"]:
		f.add_good(g, 300)
	var x := -20.0
	for k in KINDS:
		var at := f.construction.place(k, Vector3(x, 0, 40.0))
		x += 9.0
		var b: Building = f.construction.add_site(k, at[0], at[1])
		b.improve()
		b.improve()
		if k == "stall":
			f.construction.choose_stall(b, "cattle")
		if k in ["kitchen", "farm", "stall"]:   # 1.1.: große Betriebe
			var w := f.construction.wing_spot(b)
			b.add_wing(Wing.new(b, w[0], w[1], 0), true)
			if k == "kitchen":
				f.construction.add_floor(b)   # noch im Bau
			if k == "farm":
				f.construction.add_wing(b, f.construction.wing_spot(b)[0], false)
	f.livestock.herd["kuh"] = 3
	f.livestock.house_animals()
	f.crafting.order_gear("waffe")
	f.add_good("leder", 20)
	f.crafting.make_armor({"zone": "chest", "lin": "stoff", "sh": "mail"}, 2)
	f.crafting.set_wish({"zone": "boots", "lin": "haeute", "sh": "leather"})
	f.crafting.techs["pack_frame"] = true
	f.add_mule(Vector3(2, 0, 4))
	f.mule.cargo["wood"] = 5
	for i in 400:   # gut ein Tag (Zeitraffer über advance)
		f.advance(1.0)
		if i % 20 == 0:
			await get_tree().process_frame
	var mv: Building = f.buildings.filter(f.construction.can_move)[0]   # 30.12.: mitten im Versetzen gespeichert
	f.construction.move(mv, mv.position, not mv.faces)
	var save: Node = get_tree().get_first_node_in_group("save")
	var d1: Dictionary = JSON.parse_string(JSON.stringify(save._collect()))
	m.queue_free()
	await get_tree().process_frame
	m = await _new_game()
	save = get_tree().get_first_node_in_group("save")
	save.apply(d1)
	for i in 10:
		await get_tree().process_frame
	var d2: Dictionary = JSON.parse_string(JSON.stringify(save._collect()))
	var bad := 0
	for k in d1["fort"]:
		if k in ["residents", "day_time", "paths", "buildings"]:   # Wege nutzen sich in den Bildern danach weiter ab
			continue
		if JSON.stringify(_no_zero(d1["fort"][k])) != JSON.stringify(_no_zero(d2["fort"].get(k))):
			print("UNTERSCHIED fort.%s: %s -> %s" % [k, str(d1["fort"][k]).left(160), str(d2["fort"].get(k)).left(160)])
			bad += 1
	var names := func(d): return d["fort"]["residents"].map(func(r): return r.get("name", ""))
	if names.call(d1) != names.call(d2):
		print("UNTERSCHIED Bewohner")
		bad += 1
	var blds := func(d): return d["fort"]["buildings"].map(func(b): return "%s/%d%s%s" % [b["kind"], b["level"], "/moved" if b["moved"] else "", "/%s/%s" % [b["floors"], b["wings"]] if b.get("wings") else ""])
	if blds.call(d1) != blds.call(d2):
		print("UNTERSCHIED Gebäude: ", blds.call(d1), " -> ", blds.call(d2))
		bad += 1
	print("Gebäude: ", blds.call(d2))
	print("SPEICHERTEST fertig: %d Unterschiede" % bad)
	get_tree().quit()


## Leere Lagerplätze (0) zählen nicht als Unterschied.
func _no_zero(v: Variant) -> Variant:
	if v is Dictionary:
		var o := {}
		for k in v:
			if not (v[k] is float and v[k] == 0.0):
				o[k] = v[k]
		return o
	return v


func _new_game() -> Node:
	Run.begin("", "bach", 0, [])
	Run.pending = "start"
	var m = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(m)
	get_tree().current_scene = m
	for i in 30:
		await get_tree().process_frame
	return m
