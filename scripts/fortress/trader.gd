## Händler (59. Chat, Wunsch Max): kommt alle Config.trader_every Tage morgens mit seinem Karren an den Lagerplatz und zieht
## zum Feierabend weiter – nachts und während einer Belagerung nie. Er nimmt, wovon das Dorf viel hat, und bringt, was
## fehlt (Ware gegen Ware, kein Gold – Max). Kurse etwas schlechter als selbst herstellen (Config.trader_markup).
## Ab und zu hat er ein Tier für einen Stall mit freien Plätzen. Getauscht wird im Lager-Menü, die Ware liegt sofort im Lager.
extends Node3D

var fortress: Node3D
var here := false
var next_day := 0                  # an diesem Tag kommt er wieder (0 = erster Besuch nach Config.trader_first_day)
var offers := []                   # {"give", "gn", "get", "tn", "left"}; get "tier:<Art>" = ein Tier
var _rng := RandomNumberGenerator.new()

## Wert je Einheit (Holz = 1), daraus die Kurse.
const VALUE := {"holz": 1.0, "stein": 1.5, "bretter": 2.5, "getreide": 1.0, "pilze": 1.0, "fisch": 1.5, "eier": 1.5,
		"gemuese": 1.5, "brei": 1.5, "milch": 2.0, "brot": 3.0, "bier": 3.0, "fleisch": 3.0, "obst": 2.0, "werkzeug": 10.0,
		"holzkohle": 2.0, "eisenerz": 3.0, "eisen": 6.0, "stoff": 4.0, "haeute": 3.0, "leder": 5.0, "pfeile": 0.5,
		"heilkraeuter": 2.0}
const ANIMAL := {"henhouse": "huhn", "pigsty": "schwein", "sheepfold": "schaf", "cattle": "kuh"}


func _ready() -> void:
	_rng.randomize()
	visible = false
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.32, 0.22, 0.14)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.55, 0.47, 0.36)
	_box(Vector3(1.4, 0.5, 2.2), Vector3(0, 0.75, 0), wood)          # Wagenkasten
	_box(Vector3(1.5, 0.08, 2.3), Vector3(0, 1.75, 0), cloth)         # Plane
	for x in [-0.7, 0.7]:
		_box(Vector3(0.08, 0.9, 2.2), Vector3(x, 1.3, 0), cloth)
		var wheel := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.45
		cm.bottom_radius = 0.45
		cm.height = 0.1
		wheel.mesh = cm
		wheel.material_override = wood
		wheel.position = Vector3(x * 1.1, 0.45, 0.3)
		wheel.rotation.z = PI / 2
		add_child(wheel)
	_box(Vector3(0.08, 0.08, 1.4), Vector3(0, 0.6, -1.8), wood)       # Deichsel
	for i in 3:
		_box(Vector3(0.5, 0.4, 0.5), Vector3(-0.2 + 0.4 * (i % 2), 1.2, -0.6 + 0.6 * i), cloth if i == 1 else wood)
	var who := Node3D.new()
	who.position = Vector3(-0.5, 0, 1.7)   # vor dem Karren
	add_child(who)
	Figur.make(who, "Male_Peasant")


func _box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


## Morgens (fortress._clock_step): ist sein Tag gekommen und keine Belagerung im Gange?
func morning(day: int) -> void:
	if next_day == 0:
		next_day = Config.trader_first_day
	var sg := get_tree().get_first_node_in_group("siege")
	if day < next_day or (sg and sg.get("active")):
		return
	next_day = day + _every()
	_make_offers()
	if offers.is_empty():
		return
	_show(true)
	fortress.message.emit("A trader is at the stockpile – trade in the Storage menu (until end of work)")
	Sfx.play_at("gate", global_position, 0.0, 0.0)


func evening() -> void:
	if here:
		_show(false)
		fortress.message.emit("The trader moves on – he'll be back in %d days" % _every())


## Markt (Technik im Vorratslager): kommt öfter, mehr Angebote, besserer Kurs.
func _every() -> int:
	return Config.trader_every - (1 if fortress.crafting.has_tech("market") else 0)


func _markup() -> float:
	return Config.trader_markup - (0.25 if fortress.crafting.has_tech("market") else 0.0)


func _show(on: bool) -> void:
	here = on
	visible = on
	if not on:
		offers.clear()


## Was er heute anbietet: er nimmt die Waren, von denen am meisten (nach Wert) im Lager liegt, und bringt, was am
## knappsten ist. Selten ein Tier für einen Stall mit freien Plätzen.
func _make_offers() -> void:
	offers.clear()
	var give := []
	var want := []
	for g in VALUE:
		var have: float = fortress.amount(g) - (Config.fire_wood_reserve if g == "holz" else 0)
		if fortress.seen_goods.has(g) and have >= 8:
			give.append(g)
		if fortress.transport.room_for(g) >= 4:
			want.append(g)
	if give.is_empty():
		return
	give.sort_custom(func(a, b): return fortress.amount(a) * VALUE[a] > fortress.amount(b) * VALUE[b])
	want.sort_custom(func(a, b): return fortress.amount(a) * VALUE[a] < fortress.amount(b) * VALUE[b])
	want = want.slice(0, 7)
	want.shuffle()
	for i in Config.trader_offers + (1 if fortress.crafting.has_tech("market") else 0):
		var g: String = give[i % mini(give.size(), 2)]
		var t := ""
		for w in want:
			if w != g and not offers.any(func(o): return o["get"] == w):
				t = w
				break
		if t == "":
			break
		var tn := maxi(1, roundi(Config.trader_deal / VALUE[t]))
		offers.append({"give": g, "gn": ceili(tn * VALUE[t] * _markup() / VALUE[g]), "get": t, "tn": tn,
				"left": Config.trader_repeats})
	if _rng.randf() < Config.trader_animal_chance:
		var stalls := []
		for b in fortress.buildings:
			if ANIMAL.has(b.kind) and b.built and b.animal_count() < b.stall_room():
				stalls.append(b.kind)
		if not stalls.is_empty():
			var sp: String = ANIMAL[stalls[_rng.randi_range(0, stalls.size() - 1)]]
			offers.append({"give": give[0], "gn": ceili(Config.trader_animal_worth * _markup() / VALUE[give[0]]),
					"get": "tier:" + sp, "tn": 1, "left": 1})


## Text für den Knopf: „20 Holz → 2 Eisen“.
func offer_text(o: Dictionary) -> String:
	var g: String = o["get"]
	var got: String = fortress.livestock.animal_name(g.substr(5), 1) if g.begins_with("tier:") else Goods.name_of(g)
	return "%d %s → %d %s" % [o["gn"], Goods.name_of(o["give"]), o["tn"], got]


## Warum dieser Tausch gerade nicht geht ("" = geht).
func blocker(o: Dictionary) -> String:
	if o["left"] <= 0:
		return "sold out"
	if fortress.amount(o["give"]) < o["gn"]:
		return "not enough %s (%d)" % [Goods.name_of(o["give"]), int(fortress.amount(o["give"]))]
	var g: String = o["get"]
	if not g.begins_with("tier:") and fortress.transport.room_for(g) < o["tn"]:
		return "no room in storage"
	return ""


func trade(i: int) -> void:
	var o: Dictionary = offers[i]
	if blocker(o) != "":
		return
	fortress.add_good(o["give"], -o["gn"])
	var g: String = o["get"]
	if g.begins_with("tier:"):
		fortress.livestock.herd[g.substr(5)] = fortress.livestock.herd.get(g.substr(5), 0) + 1
		fortress.livestock.house_animals()
	else:
		fortress.add_good(g, o["tn"])
		fortress.seen_goods[g] = true
	o["left"] -= 1
	Sfx.play("pickup")


func save_data() -> Array:
	return [next_day, here, offers]


func load_data(d: Array) -> void:
	if d.size() < 3:
		return
	next_day = int(d[0])
	offers = d[2]
	for o in offers:
		for k in ["gn", "tn", "left"]:
			o[k] = int(o[k])
	_show(bool(d[1]) and not offers.is_empty())
