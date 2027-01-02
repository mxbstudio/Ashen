## Chronik eines Laufs: schreibt mit, was der Rückblick am Laufende erzählt (ui/chronicle_page.gd), und fotografiert den
## besten Augenblick. Gespeichert mit dem Lauf (Run.save_data), danach je Totenmaske in der Ahnengruft (keep/read).
class_name Chronicle
extends RefCounted

const DIR := "user://chronik/"
const TIERS := [0.8, 1.7, 2.5]     # so gut muss ein Augenblick für das erste, zweite und dritte Foto sein (nie mehr als drei)
const PHOTO := Vector2i(900, 800)  # Seitenverhältnis wie ChroniclePage.PIC

static var book := fresh()      # die Mitschrift
static var _burst: Array = []      # Zeiten der letzten Kills des Hüters
static var _next := {}             # Augenblick, der gleich fotografiert wird


## best = bester Augenblick {kind, v, n, …}, photo = sein Bild (JPG, base64), shots = Fotos bisher, last = Art des
## Augenblicks im vorigen Lauf (zählt weniger, damit nicht jede Chronik dasselbe erzählt)
static func fresh(last := "") -> Dictionary:
	_burst = []
	_next = {}
	return {"nights": [], "dead": [], "hold": {}, "best": {}, "photo": "", "shots": 0, "last": last}


## Belagerung vorbei: Art, gehalten?, Angreifer, tiefster Stand des Tors (0–1), Boss
static func night(day: int, art: String, held: bool, foes: int, low: float, boss := "", big := false) -> void:
	book["nights"].append({"n": day, "art": art, "held": held, "foes": foes, "low": snappedf(low, 0.01), "boss": boss})
	if held and low < 0.35:
		moment("gate", 1.0 + (0.35 - low) * 6.0, {"n": day, "low": low})
	if held and boss != "":
		moment("boss", 2.2 if big else 1.2, {"n": day, "boss": boss})


static func fell(r: Resident, day: int, place: String, cause: String) -> void:
	book["dead"].append({"name": r.res_name, "n": day, "place": place, "cause": cause, "kin": r.bond_name, "child": r.is_child(),
			"forged": r.forged})


## Ein Bewohner hat einen Angreifer getötet.
static func slew(who: String, day: int) -> void:
	var h: Array = book["hold"].get(who, [0, day])   # Tote Feinde, erste Nacht
	book["hold"][who] = [h[0] + 1, h[1]]


## Der Hüter hat getötet: Wie viele in 4 s?
static func keeper_slew(day: int) -> void:
	var now := Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
	_burst.append(now)
	while now - _burst[0] > 4.0:
		_burst.pop_front()
	if _burst.size() >= 12:
		moment("storm", 0.8 + 0.5 * log(_burst.size() / 12.0) / log(2.0), {"n": day, "kills": _burst.size()})


## Ein Augenblick, der erzählenswert ist (v = wie sehr; späte Nächte zählen mehr). Ist er besser als alles bisher, folgt ein Foto.
static func moment(kind: String, v: float, d: Dictionary) -> void:
	v *= (1.0 + 0.03 * d["n"]) * (0.7 if kind == book["last"] else 1.0)
	if book["shots"] >= TIERS.size() or v < TIERS[book["shots"]] or v <= maxf(book["best"].get("v", 0.0), _next.get("v", 0.0)):
		return
	var waiting := not _next.is_empty()
	_next = d.merged({"kind": kind, "v": snappedf(v, 0.01)})
	if not waiting:
		_wait()


## Eine Serie erst auslaufen lassen: ein Foto je Serie, nicht eins je Treffer.
static func _wait() -> void:
	var l := book
	var seen := {}
	while seen != _next:
		seen = _next
		await Engine.get_main_loop().create_timer(0.25).timeout
	if is_same(l, book) and not _next.is_empty():
		_shoot()


static func _shoot() -> void:
	var l := book
	l["best"] = _next
	l["shots"] += 1
	_next = {}
	l["photo"] = await _photo()


## Lauf zu Ende: ausstehendes Foto jetzt, notfalls das letzte Bild des Lagers.
static func finish() -> void:
	if not _next.is_empty():
		await _shoot()
	elif book["photo"] == "":
		book["photo"] = await _photo()


## Ausschnitt um den Hüter. Die Bedienung rückt dafür ein Bild lang aus dem Bild (nicht unsichtbar: das bräche Berührungen ab).
static func _photo() -> String:
	var tree: SceneTree = Engine.get_main_loop()
	var main := tree.current_scene
	if DisplayServer.get_name() == "headless" or main == null or not main.has_node("UI"):
		return ""
	var ui: CanvasLayer = main.get_node("UI")
	var hide := tree.get_nodes_in_group("no_photo").filter(func(n): return n.visible)
	ui.offset.y = 99999.0
	tree.call_group("grade", "calm")
	for n in hide:
		n.visible = false
	var vp := tree.root
	var cam := vp.get_camera_3d()
	var hero: Node3D = main.get_node("Player")
	var at := cam.unproject_position(hero.global_position + Vector3(0, 1, 0)) / vp.get_visible_rect().size
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	ui.offset.y = 0.0
	for n in hide:
		if is_instance_valid(n):
			n.visible = true
	var s := Vector2(img.get_size())
	var w := minf(s.x, s.y * 0.85 * PHOTO.x / PHOTO.y)
	var cut := Vector2(w, w * PHOTO.y / PHOTO.x)
	var from := (at * s - cut * Vector2(0.5, 0.52)).clamp(Vector2.ZERO, s - cut)
	img = img.get_region(Rect2i(from, cut))
	img.resize(PHOTO.x, PHOTO.y, Image.INTERPOLATE_BILINEAR)
	return Marshalls.raw_to_base64(img.save_jpg_to_buffer(0.82))


# --- Archiv: je Maske in der Ahnengruft eine Datei -------------------------------------------------------------------

static func path(mask: Dictionary) -> String:
	return DIR + "%d.json" % int(mask.get("id", 0))


## Aufheben; Chroniken, deren Maske nicht mehr in der Gruft liegt, gehen mit ihr.
static func keep(run: Dictionary, crypt: Array) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(path(run["mask"]), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(run))
		f.close()
	var stay := crypt.map(func(m): return path(m).get_file())
	for n in DirAccess.get_files_at(DIR):
		if not n in stay:
			DirAccess.remove_absolute(DIR + n)


static func read(mask: Dictionary) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(path(mask)))
	return d if d is Dictionary else {}


# --- Seite am Laufende (ui/chronicle_page.gd) -----------------------------------------------------------------------

## Wessen Erinnerung das letzte Wort bekommt (die erste, die noch jemand hat)
const VOICES := ["saved", "blame", "forged", "dead", "broken", "kept", "spoke", "sat", "breach", "child", "love", "comforted", "wound", "rest", "home", "feast"]


## Alles für die Seite, fertig in Worten. handed = das Feuer übergeben, sonst ging es aus; folk = Überlebende: {name, traits, mind: Erinnerungen}.
static func page(handed: bool, held: int, folk: Array, mask: Dictionary) -> Dictionary:
	var dead: Array = book["dead"]
	var nights: Array = book["nights"].map(func(n): return n.merged({"dead": dead.filter(func(x): return int(x["n"]) == int(n["n"])).size()}))
	var out := {"won": handed, "goal": Config.avatar_every, "first": Config.siege_first_night, "nights": nights, "mask": mask,
		"photo": book["photo"], "title": "%s night%s" % [Run.number(held, true) if held > 0 else "No", "" if held == 1 else "s"],
		"sub": "%s, %s. %s" % [Run.ORIGINS.get(Run.origin, {"name": "Strangers"})["name"], Run.LAGEN[Run.lage]["name"].to_lower(),
				"The fire burns on." if handed else "Then the fire went out."]}
	out["moment"] = _moment(book["best"])
	# Wer das Tor hielt
	var top := ""
	for who in book["hold"]:
		if top == "" or book["hold"][who][0] > book["hold"][top][0]:
			top = who
	if top == "":
		out["holder"] = ["The Keeper", "No one else stood there."]
	else:
		var h: Array = book["hold"][top]
		var end: Array = dead.filter(func(x): return x["name"] == top)
		out["holder"] = [top, "%d slain, the first on night %d. %s" % [h[0], h[1],
				"Fell on night %d." % end[0]["n"] if not end.is_empty() else ("Still standing." if handed else "Stood to the end.")]]
	# Wer fiel: wer jemanden zurückließ, zuerst
	var alive := folk.map(func(r): return r["name"])
	var list := dead.duplicate()
	list.sort_custom(func(a, b): return _weight(a, alive) > _weight(b, alive))
	out["dead_title"] = "Did not see the morning" if not dead.is_empty() else ("No one died" if handed else "The last night")
	if list.size() > 8:   # eine Nacht, die das Dorf brach: erst die Zahlen, dann ein paar Namen
		var by := {}
		for x in dead:
			by[int(x["n"])] = by.get(int(x["n"]), 0) + 1
		var days := by.keys()
		days.sort_custom(func(a, b): return by[a] > by[b])
		out["dead"] = days.slice(0, 2).map(func(n): return [str(by[n]), "on night %d" % n])
		var rest: int = list.size() - days.slice(0, 2).reduce(func(sum, n): return sum + by[n], 0)
		if rest > 0:
			out["dead"].append([str(rest), "on other nights"])
		out["dead"].append(["", "%s, %s, %s among them" % [list[0]["name"], list[1]["name"], list[2]["name"]]])
	else:
		out["dead"] = list.slice(0, 4 if list.size() <= 4 else 3).map(func(x): return [x["name"], "night %d, %s" % [x["n"],
			"of hunger" if x["cause"] == "hunger" else ("in the woods" if x["place"] == "woods" else "by the " + x["place"])]])
	if list.size() > 4 and list.size() <= 8:
		out["dead"].append(["", "and %d more" % (list.size() - 3)])
	elif list.is_empty():
		out["dead"] = [["", "All %d saw the morning." % folk.size()]] if handed else [["", "The dark took all %d at once." % folk.size()]]
	out["quote"] = _quote(folk)
	return out


static func _weight(x: Dictionary, alive: Array) -> float:
	return (4.0 if x["child"] else 0.0) + (3.0 if x["forged"] else 0.0) + (2.0 if x["kin"] in alive else 0.0) + x["n"] * 0.01


static func _moment(m: Dictionary) -> String:
	match m.get("kind", ""):
		"gate": return "Night %d. The gate held with %d percent left." % [m["n"], maxi(roundi(m["low"] * 100), 1)]
		"boss": return "Night %d. %s fell before the gate." % [m["n"], m["boss"]]
		"storm": return "Night %d. %d fell in four seconds." % [m["n"], m["kills"]]
		"keeper": return "Night %d. %s was laid to rest at his cold fire." % [m["n"], m["who"]]
		"saved": return "Night %d. %s was as good as dead. You came." % [m["n"], m["who"]]
	return ""


## Ein Satz aus dem Mund eines Überlebenden: seine Erinnerung, seine Stimme (MusingData).
static func _quote(folk: Array) -> Array:
	for k in VOICES:
		for r in folk:
			for m in r["mind"]:
				if m["kind"] != k:
					continue
				var ok := func(x): return not "|" in x and not "{d}" in x
				var facts: Array = MusingData.LINES[k]["fact"].filter(ok)
				var voice := "all"
				for t in r["traits"]:
					if MusingData.VOICE.has(t):
						voice = MusingData.VOICE[t]
						break
				var own: Array = MusingData.LINES[k].get(voice, MusingData.LINES[k]["all"]).filter(ok)
				if facts.is_empty() or own.is_empty():   # nur Zeilen mit Platzhaltern: nächste Erinnerung
					continue
				var i := absi(hash(r["name"]))
				return [("%s %s" % [facts[i % facts.size()], own[i / 7 % own.size()]]).format({"n": m["who"], "p": m["place"]}),
						"%s, who %s on night %d" % [r["name"], ResidentMind.KINDS[k][4].format({"n": m["who"]}), m["day"]]]
	return ["Nobody is left to say it.", ""] if folk.is_empty() else ["Ask me again when it is light.", folk[0]["name"]]
