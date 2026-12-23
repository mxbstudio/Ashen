## Felder und Ställe (aus building.gd ausgelagert, 20.12.): Beete der Farm säen, wachsen lassen, ernten, düngen;
## Tiere im Stall versorgen, Milch/Eier/Wolle, Nachwuchs. me = das Gebäude.
class_name BuildingFarming
extends RefCounted

var fertilize := false             # 16.12.: Farm düngt jede Ernte mit 1 Asche aus dem Lager (+Config.ash_fertilize Getreide)
var cell_state: Array = []
var cell_t: Array = []
var crops: FieldCrops              # sichtbares Getreide (building_model baut es je Stufe neu)
var fed := true                    # stehen Tiere im Stall? (28. Chat: kein Heu mehr)
var _acc := {}                     # angefangene Milch/Eier/Mist

var me: Building


func _init(host: Building) -> void:
	me = host


# --- Farm (29. Chat; vorher Getreidefeld, Etappe 6 der Mauer) ------------------------------

func _init_cells() -> void:
	var n0 := cell_state.size()
	if n0 == me.cell_count():
		return
	cell_state.resize(me.cell_count())   # neue Beete (nächste Stufe) sind leer, die alten bleiben
	cell_t.resize(me.cell_count())
	for i in range(n0, me.cell_count()):
		cell_state[i] = 0
		cell_t[i] = 0.0


## Mitte eines Beets (relativ zur Hofmitte): je Keil zwei Reihen mit je zwei Beeten.
func _cell_local(i: int) -> Vector3:
	var s: int = me.plots[clampi(i / Building.PLOT_CELLS, 0, me.plots.size() - 1)]
	var j := i % Building.PLOT_CELLS
	var a := deg_to_rad(30.0 + 60.0 * s)
	var d := Vector3(cos(a), 0, sin(a))
	var t: float = [Config.farm_yard + 0.75, Config.farm_yard + 1.75][j / 2]
	return d * t + Vector3(-d.z, 0, d.x) * t * 0.3 * (-1.0 if j % 2 == 0 else 1.0)


func _count_cells(st: int) -> int:
	return cell_state.count(st)


func _bare_cells() -> int:
	return _count_cells(0)


func _growing_cells() -> int:
	return _count_cells(1)


func _ripe_cells() -> int:
	return _count_cells(2)


## Gibt es für die Bauern etwas zu tun (ernten, wenn noch Platz am Hof ist, oder säen)?
func field_has_work(_fort: Node) -> bool:
	if not me.built:
		return false
	if _ripe_cells() > 0 and me.output_cap() - me.output.get("getreide", 0.0) >= Config.field_yield:
		return true
	return _bare_cells() > 0


## Wo arbeitet ein Bauer gerade? Ein reifes Rasterfeld, sonst ein leeres, sonst irgendeins.
func _next_work_cell() -> int:
	var n := me.cell_count()
	if n <= 0:
		return 0
	var pick := []
	for want in [2, 0]:
		for i in n:
			if cell_state[i] == want:
				pick.append(i)
		if not pick.is_empty():
			break
	if pick.is_empty():
		return randi() % n
	return pick[randi() % pick.size()]


## Bauern arbeiten (amount = Arbeitssekunden): zuerst ernten, dann säen. Gibt die Zahl der Handgriffe zurück.
func _field_work(amount: float) -> int:
	var made := 0
	me._timer += amount
	while true:
		var ripe := cell_state.find(2)
		var bare := cell_state.find(0)
		if ripe >= 0 and me.output_cap() - me.output.get("getreide", 0.0) >= Config.field_yield:
			if me._timer < Config.field_harvest_seconds:
				break
			me._timer -= Config.field_harvest_seconds
			cell_state[ripe] = 0
			cell_t[ripe] = 0.0
			var y: int = Config.field_yield + (1 if me.get_parent().crafting.has_tech("heavy_plough") else 0)   # Technik schwerer Pflug
			if fertilize and me.get_parent().amount("asche") >= 1.0:   # 16.12.: mit Asche gedüngt
				me.get_parent().add_good("asche", -1.0)
				y += Config.ash_fertilize
			me.output["getreide"] = me.output.get("getreide", 0.0) + y + me.staff._bonus(y)
			made += 1
		elif bare >= 0:
			var sow: float = Config.field_sow_seconds
			if me._timer < sow:
				break
			me._timer -= sow
			cell_state[bare] = 1
			cell_t[bare] = 0.0
			made += 1
		else:
			me._timer = 0.0               # nichts zu tun: Arbeit verfällt
			break
	if made > 0:
		me.update_label()
	return made


## Das Getreide wächst – auch nachts und ohne Bauern (wird jede Sekunde von der Festung aufgerufen).
func grow(dt: float) -> void:
	if not me.built:
		return
	var ripened := false
	var secs: float = Config.field_grow_seconds
	for i in cell_state.size():
		if cell_state[i] == 1:
			cell_t[i] += dt * (1.0 + me.staff.helper("grow"))   # 56. Chat: Knecht
			if cell_t[i] >= secs:
				cell_state[i] = 2
				ripened = true
	if ripened:
		me.update_label()
	if crops:
		crops.update(cell_state, cell_t)


# --- Ställe (Etappe 7 der Mauer) ----------------------------------------

## Ställe (28. Chat, Max: „Tiere brauchen kein extra Futter – da reicht das Areal im Stall“): kein Heu mehr.
## Satt sind sie immer, sobald Tiere im Stall stehen.
func stall_tick(_dt: float) -> void:
	if not me.is_stall() or not me.built:
		return
	var was := fed
	fed = me.animal_count() > 0
	if was != fed:
		me.update_label()


## Melker/Hühnermagd/Schäfer: Milch, Eier und Stoff sammeln. 28. Chat: Der Stall schlachtet überzählige Tiere
## selbst (vorher der Schlachter) – alle Config.butcher_seconds Arbeit eins -> Fleisch und Häute am Stall.
func _stall_work(amount: float) -> void:
	if me.animal_count() == 0:
		return
	var days := amount / maxf(Config.day_length, 1.0)
	var rates := {"milch": me.animals.get("kuh", 0) * Config.milk_per_cow,
			"eier": me.animals.get("huhn", 0) * Config.eggs_per_hen,
			"stoff": me.animals.get("schaf", 0) * Config.wool_per_sheep}
	var changed := false
	for g in rates:
		if rates[g] <= 0.0:
			continue
		_acc[g] = _acc.get(g, 0.0) + rates[g] * days
		while _acc[g] >= 1.0 and me.output.get(g, 0.0) < Building.OUTPUT_MAX:
			_acc[g] -= 1.0
			me.output[g] = me.output.get(g, 0.0) + 1.0
			changed = true
		_acc[g] = minf(_acc[g], 1.0)
	var fort := me.get_parent()
	if me.kind != "henhouse" and fort is Fortress and me.output.get("fleisch", 0.0) < Building.OUTPUT_MAX - 3.0:
		_acc["schlachten"] = _acc.get("schlachten", 0.0) + amount
		if _acc["schlachten"] >= Config.butcher_seconds:
			_acc["schlachten"] = 0.0
			var got: Dictionary = fort.livestock.butcher_one(me.kind)
			for g in got:
				# 19.12. (Max): Gerbgrube ab Stufe 2 – die Häute werden gleich am Stall zu Leder (statt eigener Gerberei)
				var o: String = "leder" if g == "haeute" and me.level >= 2 else g
				me.output[o] = me.output.get(o, 0.0) + got[g] + me.staff.helper("slaughter")   # 56. Chat: Schlachter
				changed = true
	if changed:
		me.update_label()


## Die Festung verteilt die Tiere auf die Ställe.
func set_animals(a: Dictionary) -> void:
	if a == me.animals:
		return
	me.animals = a
	if me._herd:
		me._herd.set_animals(me.animals)
	me.update_label()
