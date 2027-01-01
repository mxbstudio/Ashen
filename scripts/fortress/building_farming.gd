## Felder und Ställe (aus building.gd ausgelagert, 20.12.): Beete der Farm säen, wachsen lassen, ernten;
## Tiere im Stall versorgen, Milch/Eier/Wolle, Nachwuchs. me = das Gebäude.
class_name BuildingFarming
extends RefCounted

var cell_state: Array = []
var cell_t: Array = []
var _at := {}                      # Bauer -> [Beet, Arbeitssekunden daran]
const REAPED := 0.7                # Anteil der Erntezeit fürs Mähen, danach bindet er die Garbe
var crops: Array[FieldCrops] = []  # sichtbares Getreide, eins je Hof (building_model baut es je Stufe neu)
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


## Richtung eines Beets von der Hofmitte: immer zwei hintereinander, rings ums Haus. Es beginnt neben der Tür, der Weg
## davor wächst erst mit der letzten Stufe zu (gespiegelt wie das Haus).
static func bed_dir(i: int, fx: bool) -> Vector3:
	var a := deg_to_rad(-30.0 + 30.0 * (i / 2))
	return Vector3.RIGHT.rotated(Vector3.DOWN, PI / 2.0 - a if fx else a)


## [Hof, Nummer darin] eines Beets: erst die des Haupthauses, dann je Flügel Building.WING_BEDS.
func _yard_of(i: int) -> Array:
	var n := i - Building.BEDS * maxi(me.level, 1)
	return [me, i] if n < 0 else [me.wings[n / Building.WING_BEDS], n % Building.WING_BEDS]


## Mitte eines Beets (relativ zur Mitte des Haupthofs).
func _cell_local(i: int) -> Vector3:
	var q := _yard_of(i)
	return q[0].position - me.position + bed_dir(q[1], q[0].faces) * (Config.farm_yard + (0.55 if i % 2 == 0 else 1.6))


func _count_cells(st: int) -> int:
	return cell_state.count(st)


func _bare_cells() -> int:
	return _count_cells(0)


func _growing_cells() -> int:
	return _count_cells(1)


func _ripe_cells() -> int:
	return _count_cells(2)


## Was ist auf dem Feld dran? 23.12. (Max: „eben immer warten, bis alles fertig ist“): 2 = mähen, 0 = säen, 1 = warten.
## Das Feld reift als Ganzes: gemäht wird erst, wenn kein Beet mehr kurz vor der Reife steht (nach einem Ausbau
## frisch gesäte halten die alten nicht auf).
func _phase() -> int:
	if _ripe_cells() > 0 and me.output_cap() - me.output.get("getreide", 0.0) >= Config.field_yield:
		var soon := false
		for i in cell_state.size():
			soon = soon or cell_state[i] == 1 and cell_t[i] > Config.field_grow_seconds * 0.6
		if not soon:
			return 2
	return 0 if _bare_cells() > 0 else 1


func field_has_work() -> bool:
	return me.built and _phase() != 1


## Beet, an dem dieser Bauer arbeitet: er behält es bis zum Schluss, dann kommt das nächste freie der Reihe nach.
func _cell_of(w: Node3D) -> int:
	var want := _phase()
	if _at.has(w) and cell_state[_at[w][0]] == want:
		return _at[w][0]
	_at.erase(w)
	if want == 1:
		return -1
	var taken: Array = _at.values().map(func(x): return x[0])
	for i in cell_state.size():
		if cell_state[i] == want and not taken.has(i):
			_at[w] = [i, 0.0]
			return i
	return -1


## [Stelle, Blickwinkel] eines Bauern: er arbeitet sein Beet von innen nach außen ab.
func spot(w: Node3D) -> Array:
	var c := maxi(_cell_of(w), 0)
	var p := _cell_local(c)
	var q := _yard_of(c)
	var d := bed_dir(q[1], q[0].faces)
	return [me.global_position + p + d * (lerpf(-0.9, 0.0, minf(_done(w) / REAPED, 1.0))), atan2(d.x, d.z)]


## Wie weit ist sein Beet (0…1)?
func _done(w: Node3D) -> float:
	return _at[w][1] / _seconds(cell_state[_at[w][0]]) if _at.has(w) else 0.0


func _seconds(st: int) -> float:
	return Config.field_harvest_seconds if st == 2 else Config.field_sow_seconds


## Bewegung eines Bauern [Animation, Werkzeug]: säen, mähen, dann die Garbe aufnehmen.
func work_anim(w: Node3D) -> Array:
	if not _at.has(w):
		return BuildingStaff.WORK_ANIM["farm"]
	if cell_state[_at[w][0]] == 0:
		return ["Farm_Sow", "saat"]
	return ["Farm_Mow", "sense"] if _done(w) < REAPED else ["Farm_Gather", ""]


## Bauern arbeiten (crew = [Bauer, Arbeitskraft], dt = Arbeitszeit), jeder an seinem Beet und nur, wenn er dort steht.
## Gibt die Zahl der fertigen Beete zurück.
func _field_work(dt: float, crew: Array) -> int:
	var made := 0
	for w in _at.keys():
		if not is_instance_valid(w) or w.job != me:
			_at.erase(w)
	for c in crew:
		var w: Node3D = c[0]
		var i := _cell_of(w)
		if i < 0:
			continue
		if w.state != Resident.State.HOME or w._flat(w.global_position, spot(w)[0]) > 0.5:
			_send(w)   # noch unterwegs
			continue
		_at[w][1] += dt * c[1]
		if _at[w][1] >= _seconds(cell_state[i]):
			_at.erase(w)
			if cell_state[i] == 2:
				_reap()
			cell_state[i] = 0 if cell_state[i] == 2 else 1
			cell_t[i] = 0.0
			made += 1
		_send(w)
	if made > 0:
		me.update_label()
	return made


func _send(w: Node3D) -> void:
	var s := spot(w)
	w._target = s[0]
	w._work_face = s[1]


## Ein Beet ist gemäht: Getreide an den Hof.
func _reap() -> void:
	var fort := me.get_parent()
	var y: int = Config.field_yield + (1 if fort.crafting.has_tech("heavy_plough") else 0)   # Technik schwerer Pflug
	me.output["getreide"] = me.output.get("getreide", 0.0) + y + me.staff._bonus(y)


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
	show_crops()


func show_crops() -> void:
	var reap := {}
	for w in _at:
		if is_instance_valid(w) and cell_state[_at[w][0]] == 2:
			reap[_at[w][0]] = pow(minf(_done(w) / REAPED, 1.0), 0.6)   # der erste Schwung öffnet die Reihe
	for c in crops:
		c.update(cell_state, cell_t, reap)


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
		while _acc[g] >= 1.0 and me.output.get(g, 0.0) < me.output_cap():
			_acc[g] -= 1.0
			me.output[g] = me.output.get(g, 0.0) + 1.0
			changed = true
		_acc[g] = minf(_acc[g], 1.0)
	var fort := me.get_parent()
	if me.kind != "henhouse" and fort is Fortress and me.output.get("fleisch", 0.0) < me.output_cap() - 3.0:
		_acc["schlachten"] = _acc.get("schlachten", 0.0) + amount
		if _acc["schlachten"] >= Config.butcher_seconds:
			_acc["schlachten"] = 0.0
			var got: Dictionary = fort.livestock.butcher_one(me.kind)
			for g in got:
				# 19.12. (Max): Gerbgrube ab Stufe 2 – die Häute werden gleich am Stall zu Leder (statt eigener Gerberei)
				var o: String = "leder" if g == "haeute" and me.level >= 2 and not fort.crafting.wish_needs(g) else g
				me.output[o] = me.output.get(o, 0.0) + got[g] + me.staff.helper("slaughter")   # 56. Chat: Schlachter
				changed = true
	# 27.12.: die Gerbgrube nimmt auch Häute aus dem Lager (von Lichtfressern, vom Schlachten im Dorf, vom Händler)
	if me.level >= 2 and me.kind in ["cattle", "pigsty"] and fort is Fortress and fort.amount("haeute") - fort.crafting.on_order("haeute") >= 1.0 \
			and me.output.get("leder", 0.0) < me.output_cap():
		_acc["gerben"] = _acc.get("gerben", 0.0) + amount
		if _acc["gerben"] >= Config.butcher_seconds:
			_acc["gerben"] = 0.0
			fort.add_good("haeute", -1)
			me.output["leder"] = me.output.get("leder", 0.0) + 1.0
			changed = true
	if changed:
		me.update_label()


## Die Festung verteilt die Tiere auf die Ställe.
func set_animals(a: Dictionary) -> void:
	if a == me.animals:
		return
	me.animals = a
	me.modeler.show_herd()
	me.update_label()
