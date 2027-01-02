## Drei Fassungen für Glutrunen: einsetzen, erwachen, Runenwort, Symbole im Boden. Grundlage für den Stab (runes.gd) und das
## Dorffeuer (fortress/hearth_runes.gd); beide greifen in denselben Beutel. Eine Rune ist kalt, wenn sie eingesetzt wird, und
## erwacht durch Glut (feed). Der Satz spricht, sobald WHEN und THEN wach sind; AND kommt dazu, wenn es wacht.
class_name RuneSockets
extends Node

const SaveGameScript := preload("res://scripts/save_game.gd")
const NOTES := {"glut": 0, "flink": 3, "stein": 5, "hall": 7, "dorn": 10, "docht": 12, "wacht": 15, "nacht": -2, "morgen": 17,
		"knochen": -5, "schlund": -9, "kette": 2, "stille": 14, "hort": 8, "schwur": -7}

var place := "say"                 # Ort: "say" = Stab, "hearth" = Dorffeuer (Texte und Wörter in RuneData)
var symbol_size := 1.10           # m Größe der Symbole
var bag := {}                     # Rune -> Anzahl
var slots := ["", "", ""]
var embers := [0.0, 0.0, 0.0]     # gesammelte Glut je Fassung, wach ab Config.rune_wake

var _t := 0.0
var _oath_at := 0.0               # The Covenant: ab dann ruft dieser Satz wieder den am anderen Ort
var _symbols: Array[MeshInstance3D] = [null, null, null]
var _heat := [0.6, 0.6, 0.6]
var _glow := [0.0, 0.0, 0.0]      # Glut und Füllung der Symbole laufen ihrem Ziel weich nach
var _full := [0.0, 0.0, 0.0]
var _calm := 1.0                  # im Kampf glimmen die Symbole schwächer, damit Angriffe am Boden lesbar bleiben


func add(id: String, n := 1) -> void:
	bag[id] = int(bag.get(id, 0)) + n


## Rune in Fassung i setzen ("" = nur herausnehmen). Sie ist danach kalt.
func put(i: int, id: String) -> void:
	if slots[i] == id or id != "" and int(bag.get(id, 0)) <= 0:
		return
	if slots[i] != "":
		add(slots[i])
	if id != "":
		bag[id] -= 1
		if bag[id] <= 0:
			bag.erase(id)
	_socket(i, id, 0.0)


func _socket(i: int, id: String, glut: float) -> void:
	slots[i] = id
	embers[i] = glut
	if _symbols[i]:
		_symbols[i].queue_free()
		_symbols[i] = null


func awake(i: int) -> bool:
	return slots[i] != "" and embers[i] >= Config.rune_wake


## Glut füllt die Fassungen der Reihe nach.
func feed(amount: float) -> void:
	for i in 3:
		if slots[i] == "" or awake(i):
			continue
		var take := minf(amount, Config.rune_wake - embers[i])
		embers[i] += take
		amount -= take
		_heat[i] = maxf(_heat[i], 1.0)
		if awake(i):
			_wake(i)
		if amount <= 0.0:
			return


## So viel Glut fehlt noch, bis alle eingesetzten Runen wach sind.
func lacking() -> int:
	return range(3).reduce(func(sum, i): return sum + (ceili(Config.rune_wake - embers[i]) if slots[i] != "" else 0), 0)


func _wake(i: int) -> void:
	_heat[i] = 3.4
	Sfx.play("chime", 3.0, 0.0, pitch(slots[i]))
	ImpactFx.sparks(_world(), _symbols[i].global_position if _symbols[i] else middle(), 8)
	if word() != "":
		_reveal(word())
	elif awake(0) and awake(1):
		get_tree().call_group("hud", "toast", RuneData.sentence(_said(), place), 5.0)
	if sworn():
		_reveal("covenant")


## The Covenant (Geheimnis): Oath steckt als AND im Stab und am Dorffeuer.
func sworn() -> bool:
	return awake(2) and slots[2] == "schwur" and _other().awake(2) and _other().slots[2] == "schwur"


## Der Satz hat gesprochen: Unter dem Covenant weckt er den am anderen Ort (der ruft nicht zurück).
func _call() -> void:
	if _t < _oath_at or not sworn():
		return
	var o := _other()
	_oath_at = _t + 15.0
	o._oath_at = o._t + 1.0
	o.answer()


func _other() -> RuneSockets:
	return null


## Der andere Satz ruft: sprechen, ohne dass der eigene Auslöser geschah.
func answer() -> void:
	pass


## Steckt diese Rune hier wach?
func has(id: String) -> bool:
	return id in _said()


## Was wach ist, der Rest ""
func _said() -> Array:
	return range(3).map(func(i): return slots[i] if awake(i) else "")


func word() -> String:
	return RuneData.word_of(_said(), place)


## Dieselbe Rune mehrfach: je Zwilling 30 % stärker.
func twins() -> float:
	var k := {}
	for i in 3:
		k[slots[i] if awake(i) else str(i)] = true
	return 1.0 + 0.3 * (3 - k.size())


## Ein Runenwort erwacht: beim ersten Mal wandert es in den Kodex (Erbe).
func _reveal(w: String) -> void:
	var e: Dictionary = SaveGameScript.erbe()
	var known: Array = e.get("words", [])
	if not known.has(w):
		known.append(w)
		e["words"] = known
		SaveGameScript.erbe_write(e)
	RuneFx.seal(_world(), middle(), slots[1] if w != "covenant" else "schwur", 2.6, 3.4)
	RuneFx.ripple(_world(), middle(), 5.0)
	Lights.cold_flash(middle(), 7.0, AshFx.EMBER, 0.9)
	get_tree().call_group("camera", "impact", 0.4)
	get_tree().call_group("hud", "found", "Runeword", RuneData.WORDS[w]["name"], AshFx.EMBER)
	Sfx.play("toll", 3.0, 0.0)
	for i in 3:
		_heat[i] = 3.4


static func known_words() -> Array:
	return SaveGameScript.erbe().get("words", [])


static func pitch(id: String) -> float:
	return pow(2.0, NOTES[id] / 12.0)


# --- Bild: die Symbole im Boden ---------------------------------------------------------------------

func middle() -> Vector3:
	return Vector3.ZERO


## Hier liegt Symbol g: Fassung i, das nth. von n; sway = m Schwanken, wenn ein Runenwort nah ist.
func _lay(_g: MeshInstance3D, _i: int, _nth: int, _n: int, _sway: float) -> void:
	pass


func _world() -> Node:
	return get_tree().get_first_node_in_group("player").get_parent()


func _draw_symbols(delta: float) -> void:
	var stirs := RuneData.almost(slots, place) != ""
	var set_n := 3 - slots.count("")
	var nth := -1
	for i in 3:
		if slots[i] == "":
			continue
		if _symbols[i] == null:
			_symbols[i] = RuneFx.symbol(slots[i], symbol_size)
			_symbols[i].top_level = true
			add_child(_symbols[i])
			_heat[i] = 0.6
			_glow[i] = 0.0   # blendet weich ein
			_full[i] = 0.0
		nth += 1
		var twin: bool = slots.count(slots[i]) > 1
		_heat[i] = lerpf(_heat[i], (1.5 if twin else 1.0) if awake(i) else 0.6, 1.0 - exp(-3.5 * delta))
		_full[i] = lerpf(_full[i], embers[i] / Config.rune_wake, 1.0 - exp(-4.0 * delta))
		_glow[i] = lerpf(_glow[i], minf(_heat[i], 2.4) * (_calm if _heat[i] < 2.0 else 1.0), 1.0 - exp(-7.0 * delta))
		var g := _symbols[i]
		g.material_override.set_shader_parameter("fill", _full[i])
		g.material_override.set_shader_parameter("heat", _glow[i])
		_lay(g, i, nth, set_n, 0.07 * sin(_t * 5.0 + i * 2.1) if stirs else 0.0)


# --- Spielstand -------------------------------------------------------------------------------------

func sockets_data() -> Dictionary:
	return {"slots": slots, "embers": embers}


func load_sockets(d: Dictionary) -> void:
	var s: Array = d.get("slots", ["", "", ""])
	for i in 3:
		_socket(i, s[i] if RuneData.DEFS.has(s[i]) else "", float(d["embers"][i]) if d.has("embers") else 0.0)
