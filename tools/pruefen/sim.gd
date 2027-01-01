extends Node
# Headless-Simulation (19.12. ins Repo): Dorf ohne Belagerungen, Held tut nichts. SCEN=A–D, DAYS, TS (Zeitraffer), SEED (gleicher Wald).
# Aufruf: SCEN=D DAYS=3 TS=8 ~/gd/godot --headless res://tools/pruefen/sim.tscn
# SIEGE=1: mit Belagerungen (ab der üblichen ersten Nacht) – prüft Steg, Wachen, Schützen, Hilfe.
var scen := "A"
var t := 0.0
var next_log := 0.0
var f: Node
var started := false
var deaths := 0
var left := 0
var placed := {}
var days_max := 20

func _ready() -> void:
	scen = OS.get_environment("SCEN") if OS.get_environment("SCEN") != "" else "A"
	days_max = int(OS.get_environment("DAYS")) if OS.get_environment("DAYS") != "" else 20
	await get_tree().process_frame
	var C = Config
	var sieges := OS.get_environment("SIEGE") != ""
	if not sieges:
		C.siege_first_night = 9999
	C.render_auto = false
	if OS.get_environment("SEED") != "":
		seed(int(OS.get_environment("SEED")))
	Run.begin("", "bach", 0, [])
	Run.pending = "start"
	var m = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(m)
	get_tree().current_scene = m
	for i in 30:
		await get_tree().process_frame
	var C2 = Config
	if not sieges:
		C2.siege_first_night = 9999
	f = get_tree().current_scene.get_node("Fortress")
	var pl = get_tree().current_scene.get_node("Player")
	pl.process_mode = Node.PROCESS_MODE_DISABLED
	pl.global_position = Vector3(30, 0, -40)   # draußen vor der Mauer (kein Ansporn, keine Bitten)
	f.message.connect(func(m):
		var s := str(m)
		if "starved" in s or "died" in s or "killed" in s: deaths += 1
		if "left the fortress" in s: left += 1
		print("  [D%d %s] %s" % [f.day, f.phase(), s]))
	for s in get_tree().current_scene.get_node("Siege").get_signal_list():
		pass
	if scen == "D":
		f.council.mode = 2   # Dorfrat baut selbst, niemand sonst
	Engine.time_scale = float(OS.get_environment("TS")) if OS.get_environment("TS") != "" else 4.0
	started = true
	print("START scen=%s residents=%d wood=%.0f food=%.1f" % [scen, f.residents.size(), f.wood, f.food_total()])

func _place(kind: String, near: Vector3) -> bool:
	var list: Array = Hex.centers_in(near.x - 30, maxf(near.z - 30, Hex.WALL_IN), near.x + 30, near.z + 30)
	list.sort_custom(func(a, b): return a.distance_to(near) < b.distance_to(near))
	var why := ""
	for c in list:
		var at: Array = f.construction.place(kind, c)
		why = f.construction.place_blocker(at[0], kind, at[1])
		if why == "":
			f.construction.add_site(kind, at[0], at[1])
			print("  PLACE %s at %s (t=%.0f, D%d)" % [kind, c, t, f.day])
			return true
		if "wood" in why or "stone" in why or "needs" in why or "level" in why:
			break
	if not placed.has("why" + kind + why):
		placed["why" + kind + why] = true
		print("  WAIT %s: %s (t=%.0f)" % [kind, why, t])
	return false

func _plan() -> void:
	# Szenario B: ein vernünftiger Spieler legt am Anfang die Grundwirtschaft an und dann nie wieder etwas
	if scen == "A" or scen == "D": return
	if scen == "C" and t > 1500 and fmod(t, 10.0) < 0.2:
		var want := {"kitchen": 3, "gatherer": 2, "farm": 2, "woodcutter": 2}
		for b in f.buildings:
			if want.has(b.kind) and b.built and b.level < want[b.kind] and f.construction.can_build(b):
				f.construction.build(b)
				print("  UPGRADE %s -> %d (t=%.0f D%d)" % [b.kind, b.level, t, f.day])
				break
	var steps := [[5, "kitchen", Vector3(4, 0, 6)], [10, "woodcutter", Vector3(-12, 0, 0)], [15, "gatherer", Vector3(12, 0, 0)],
		[400, "house", Vector3(0, 0, 14)], [1000, "farm", Vector3(14, 0, 12)],
		[1300, "house", Vector3(-6, 0, 18)]]
	for s in steps:
		if t >= s[0] and not placed.has(str(s[0])) and fmod(t, 5.0) < 0.2:
			if _place(s[1], s[2]):
				placed[str(s[0])] = true
			break

func _process(delta: float) -> void:
	if not started or f == null or not is_instance_valid(f):
		return
	t += delta
	_plan()
	if t >= next_log:
		next_log += 75.0
		var moods := 0.0
		var sat := 0.0
		var hungry := 0
		var free := 0
		for r in f.residents:
			moods += r.mood; sat += r.satiety
			if r.satiety < 25: hungry += 1
			if r.is_free(): free += 1
		var n: int = max(f.residents.size(), 1)
		var bl := []
		for b in f.buildings:
			bl.append("%s%d%s" % [b.kind, b.level, "" if b.built else "*"])
		var nodes := 0
		var avail := 0
		var gh: Node3D = null
		for b in f.buildings:
			if b.kind == "gatherer": gh = b
		var inside := 0
		var in_amt := 0
		var near := 0
		var near_amt := 0
		for rn in get_tree().get_nodes_in_group("resources"):
			nodes += 1
			avail += rn.amount
			if rn.global_position.z > Hex.WALL_IN:
				inside += 1; in_amt += rn.amount
			if gh and rn.global_position.distance_to(gh.global_position) <= Config.hut_radius:
				near += 1; near_amt += rn.amount
		var gw := 0
		var gatherers_state := []
		if gh:
			for w in gh.workers: gatherers_state.append(str(w.state))
		print("   Pilzstellen=%d (Vorrat %d) innen=%d (%d) am Sammler=%d (%d) Sammler-Zustand=%s" % [nodes, avail, inside, in_amt, near, near_amt, gatherers_state])
		var duty := {}
		for r in f.residents:
			if str(r._act).begins_with("duty"): duty[r._act] = duty.get(r._act, 0) + 1
		print("   Bilanz Essen +%.0f/-%.0f Holz +%.0f/-%.0f Pflicht=%s" % [f.ledger.per_day_in("food"), f.ledger.per_day_out("food"),
			f.ledger.per_day_in("holz"), f.ledger.per_day_out("holz"), duty])
		print("D%d %-5s t=%5.0f  Bw=%2d frei=%d  Holz=%5.1f (Feuer %4.0fs)  Nahrung=%5.1f Getreide=%4.0f Brei=%4.0f Pilze=%4.0f  Stimmung=%4.1f Satt=%4.1f hungrig=%d  Tote=%d weg=%d  %s" % [
			f.day, f.phase(), t, f.residents.size(), free, f.wood, f.wood_seconds_left(), f.food_total(), f.amount("getreide"),
			f.amount("brei"), f.amount("pilze"), moods / n, sat / n, hungry, deaths, left, " ".join(bl)])
	if not f.is_fire_burning():
		print("ENDE: Feuer aus nach t=%.0f (Tag %d)" % [t, f.day]); get_tree().quit(); return
	if f.residents.is_empty():
		print("ENDE: niemand mehr da (Tag %d)" % f.day); get_tree().quit(); return
	if f.day > days_max:
		print("ENDE: Tag %d erreicht" % f.day); get_tree().quit(); return
	return
