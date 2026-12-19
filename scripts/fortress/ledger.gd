## Dorfgedächtnis (19.12., Max: „Essen pro Tag“, Grundlage der denkenden Bewohner): merkt sich je Gut, wie viel in den
## letzten Config.ledger_days Tagen ins Lager kam und herausging. Alles Essbare zählt zusätzlich als "food".
## Gerechnet wird in Abschnitten von 1/4 Tag; die Bilanz gilt pro Tag. Nicht im Spielstand (nach dem Laden neu).
extends RefCounted

const SLICES_PER_DAY := 4

var _in := {}        # Gut -> Array[float] je Abschnitt
var _out := {}
var _slice := 0      # aktueller Abschnitt (zählt nur hoch)
var _t := 0.0        # s im aktuellen Abschnitt
var _age := 0.0      # s seit Beginn (für die ersten Tage, in denen noch nicht alles gefüllt ist)


func _slices() -> int:
	return int(Config.ledger_days * SLICES_PER_DAY)


func step(dt: float) -> void:
	_age += dt
	_t += dt
	var len := Config.day_length / SLICES_PER_DAY
	while _t >= len:
		_t -= len
		_slice += 1
		var i := _slice % _slices()
		for d in [_in, _out]:
			for g in d:
				d[g][i] = 0.0


## Eine Bewegung im Lager: n > 0 kam herein, n < 0 ging hinaus.
func add(id: String, n: float) -> void:
	if n == 0.0:
		return
	_put(_in if n > 0.0 else _out, id, absf(n))
	if Goods.is_food(id):
		_put(_in if n > 0.0 else _out, "food", absf(n))


func _put(d: Dictionary, id: String, n: float) -> void:
	if not d.has(id):
		var a := []
		a.resize(_slices())
		a.fill(0.0)
		d[id] = a
	d[id][_slice % _slices()] += n


## Herein bzw. heraus pro Tag (Schnitt über die gemerkten Tage, am Anfang über die bisherige Zeit).
func per_day_in(id: String) -> float:
	return _sum(_in, id) / _days()


func per_day_out(id: String) -> float:
	return _sum(_out, id) / _days()


func net(id: String) -> float:
	return per_day_in(id) - per_day_out(id)


## Weiß das Gedächtnis schon genug (mindestens einen halben Tag)?
func ready() -> bool:
	return _age >= Config.day_length * 0.5


func _days() -> float:
	var len := Config.day_length / SLICES_PER_DAY
	return maxf(minf(_age, (_slices() - 1) * len + _t) / Config.day_length, 0.25)


func _sum(d: Dictionary, id: String) -> float:
	var s := 0.0
	for v in d.get(id, []):
		s += v
	return s
