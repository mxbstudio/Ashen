## Belagerungen kommen nachts: ab Nacht 2 jede Nacht (Balancing 30.11., vorher 2, 4, 6, 8), ohne Ende (31.12.).
## Ablauf:
##   1. Warnung: Die Wache ruft Config.watch_warning (5 s) vor der Nachtruhe (Wunsch Max,
##      achter Chat – ersetzt das unruhige Flackern und Grollen). 
##      Die Bewohner draußen kommen weiterhin Config.siege_warning (30 s) vorher heim.
##   2. Mit der Nachtruhe läutet die Glocke: Gegner erscheinen vor dem Tor und schlagen darauf ein.
##   3. Bewohner steigen auf den Wachturm und schießen von dort (ohne Turm: niemand). Der Hüter kann draußen mitkämpfen.
##   4. Ende: alle Angreifer tot -> überstanden. Tor fällt -> Einbruch (Balancing 30.11.): die Angreifer dringen
##      ins Lager ein, jagen Bewohner, plündern und treten das Feuer aus (fire.gd), bis sie erschlagen sind oder nach
##      Config.raid_time Sekunden mit ihrer Beute abziehen.
## Der Lauf endet erst, wenn das Feuer ausgeht. Wer den Hauptmann besiegt, hat es im Sturm des Avatars leichter.
## Boss-Nächte (Wunsch Max 2.12.): alle Config.boss_night_every Nächte kommt einer der vier Nacht-Bosse mit (reihum), alle
## Config.avatar_every Nächte der Avatar der Dunkelheit (enemies/boss.gd). Die Belagerung endet erst, wenn auch er fällt.
extends Node

signal siege_ended(held: bool, avatar: bool)

const ArrowScript := preload("res://scripts/arrow.gd")
const Gravecaller := preload("res://scripts/enemies/gravecaller.gd")
const WorldScript := preload("res://scripts/world.gd")
const Crawler := preload("res://scripts/enemies/crawler.gd")
const BossScript := preload("res://scripts/enemies/boss.gd")
const Crow := preload("res://scripts/enemies/crow.gd")
const SquadScript := preload("res://scripts/enemies/squad.gd")
const TorchScript := preload("res://scripts/enemies/enemy_torch.gd")


@export var fortress: Node3D
@export var fire: Node3D
@export var gate: Node3D
@export var spawner: Node3D
@export var player: Node3D

var active := false
var last_night := 0                # in dieser Nacht (= Tag) gab es zuletzt eine Belagerung
var count := 0                     # wie viele Belagerungen schon waren
var _to_spawn := 0
var _foes := 0                     # so viele kamen in dieser Belagerung (Chronik) …
var _boss_name := ""               # … und dieser Boss
var _elites := 0                    # so viele Runenträger kommen noch …
var _elite_gap := 0                 # … verteilt: der nächste, sobald nur noch _elites × so viele Angreifer fehlen
var _spawn_t := 0.0
var _enemies: Array[Node3D] = []
var _defense_t := 0.0
var night_id := "march"            # Art dieser Belagerungsnacht (NightData)
var _night: Dictionary = NightData.DEFS["march"]
var raiding := false               # Tor gefallen: Angreifer sind im Lager
var raid_left := 0.0               # s, bis sie mit der Beute abziehen
var ram := false                   # First Night: zuletzt kommt noch ein Rammbock-Träger
var _spared := 0                   # … und so viele Bewohner überleben den Einbruch sicher
var spoils := {}                   # Ware → was die einfachen Angreifer dieser Nacht schon fallen ließen (rune_drops.gd)
var _hushed_day := 0               # Tag, dessen stille Nacht schon bemerkt wurde
var dread := 0.0                   # wie viel stärker die Dunkelheit wurde, weil das Tor zu leicht hielt (0 – Config.dread_max; im Spielstand)
var _turn := ""                    # diese Nachtart folgt noch, wenn die erste fast geschlagen ist
var _caller: EnemyBase = null      # The Gravecaller (enemies/gravecaller.gd), solange er da ist …
var _call_t := -1.0                # … kommt nach so vielen Sekunden (−1 = nicht mehr)
var _fallen: Array = []            # die er zurückruft: [Skript, Ort, s bis dahin]
var _escaped := 0                  # so viele sind mit Beute entkommen
var _omen_announced := false
var _announced_day := 1            # für die Morgen-Meldung „Heute Nacht: Belagerung!“
var _rng := RandomNumberGenerator.new()
var rain_day := 0                  # 16.12.: an diesem Tag fällt Ascheregen (Aschefänger × rain_catch, nachts mehr Angreifer)
var _boss_tier := 0                # Boss dieser Belagerung (0 = keiner) …
var _boss_t := -1.0                # … erscheint nach so vielen Sekunden (−1 = schon da / keiner)
var _mini := 0                     # kleiner Boss dieser Belagerung (die wievielte, 0 = keiner)
var _crow_flocks := 0              # Krähenschwärme, die noch kommen …
var _crow_t := 0.0
var _assign_t := 0.0
var _squads: Array = []            # 24. Chat: Trupps, die gerade anrücken (siehe enemies/squad.gd)
var _horn_ms := -100000              # 25. Chat: letztes Kriegshorn
var _column_done := false          # 27. Chat: der lange Zug dieser Belagerung ist schon aufgebrochen
var _open_squad = null             # … dieser nimmt gerade neue Angreifer auf
var _horde: Horde = null           # 28.12.: die Schwarm-Nacht (enemies/horde.gd) …
var _risers: Array = []            # Bonereach: [Haufen, so viele davon] – die lagen schon beim Läuten draußen und stehen auf
var _riser_t := 0.0
var _wave := 0                     # … so viele ihrer Welle müssen noch erscheinen


func _ready() -> void:
	add_to_group("siege")
	_rng.randomize()
	gate.broken.connect(_on_gate_broken)


## Kommt in Nacht n eine Belagerung?
func is_siege_night(n: int) -> bool:
	return boss_tier(n) == 5 or n >= Config.siege_first_night and (n - Config.siege_first_night) % maxi(Config.siege_every, 1) == 0


## Kommt heute Nacht noch eine Belagerung?
func siege_tonight() -> bool:
	return is_siege_night(fortress.day) and last_night < fortress.day and not silent()


## Muss das Dorf damit rechnen? Dass eine Nacht still bleibt, merkt es erst, wenn die Glocke schweigt.
func due() -> bool:
	return siege_tonight() if fortress.phase() == "night" else is_siege_night(fortress.day) and last_night < fortress.day


## Die Welle dieser Nacht käme aus einem Portal, das zu ist (zones/dungeons.gd). Nach Config.hush_most stillen Nächten schickt
## der Avatar dann einen Spähtrupp (_start).
func silent() -> bool:
	return _unsent() and fortress.day - 1 - maxi(last_night, Config.siege_first_night - 1) < Config.hush_most


func _unsent() -> bool:
	return boss_tier(fortress.day) == 0 and Gruft.is_shut(night_type(fortress.day))


## Tobt gerade der Sturm des Avatars?
func avatar_storm() -> bool:
	return active and _boss_tier == 5


## Kommt in dieser Belagerung ein Boss oder Rottenführer? (für den Dunkelheits-Look: Boss-Nacht rötlich, 19. Chat)
func has_boss() -> bool:
	return active and (_boss_tier > 0 or _mini > 0)


## Welcher Boss kommt in Nacht n? 0 = keiner, 1–4 = Nacht-Bosse reihum, 5 = Avatar der Dunkelheit.
func boss_tier(n: int) -> int:
	if n > 0 and n % Config.avatar_every == 0:
		return 5
	if Config.boss_night_every <= 0 or n % Config.boss_night_every != 0:
		return 0
	return posmod(n / Config.boss_night_every - 1 + Run.LAGEN.get(Run.lage, {}).get("boss", 0), 4) + 1


## Kommt bei der n-ten Belagerung (in Nacht night) ein kleiner Boss? Gibt seine Nummer zurück (0 = nein).
## Jede Config.miniboss_every-te Belagerung, wenn nicht schon ein großer Boss oder der Avatar kommt.
func mini_boss(n: int, night: int) -> int:
	if Config.miniboss_every <= 0 or n <= 0 or n % Config.miniboss_every != 0 or boss_tier(night) > 0:
		return 0
	return n / Config.miniboss_every


func boss_name(t: int) -> String:
	return BossScript.TIERS[t][0] if BossScript.TIERS.has(t) else ""


func omen_active() -> bool:
	return not active and due() and fortress.phase() == "free" \
			and fortress.phase_left() <= Config.siege_warning


var _rumble_t := 0.0
var _wind_told := 0                # 19.12.: Wind dieser Nacht schon angesagt (Tag)
var _fate_day := 0                 # 20.12.: Schicksalsnacht der Maske schon angesagt (Tag)
var _nemesis_day := 0              # 19.12.: Erzfeind in dieser Nacht schon losgeschickt (Tag)

## 19.12. Wind der Nacht (Max): jede Nacht weht ein Element stark, ein anderes schwach. Folgt aus Lauf-Zufall und Tag,
## muss also nicht gespeichert werden. Gibt [stark, schwach] zurück.
const WIND_ELEMS := ["Light", "Shadow", "Fire", "Blade", "Resonance"]


func wind(n: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash([Run.world_seed, n])
	var strong := r.randi() % WIND_ELEMS.size()
	var weak := (strong + 1 + r.randi() % (WIND_ELEMS.size() - 1)) % WIND_ELEMS.size()
	return [WIND_ELEMS[strong], WIND_ELEMS[weak]]


## 26.12. (Max: Nächte zufällig, mehr als drei Arten): Art der Nacht n (NightData). Folgt wie der Wind aus dem Lauf-Zufall;
## je seltener ihr Portal (Dungeons), desto seltener; keine der letzten zwei Arten kommt gleich wieder. Auch geschlossene Portale
## werden gezogen: Sonst kämen die schweren Wellen öfter, sobald die leichten fehlen. Die erste Nacht und die Boss-Nächte bringen die gewohnte Mischung.
func night_type(n: int) -> String:
	if Config.horde_always and boss_tier(n) == 0:
		return "swarm"
	if n <= Config.siege_first_night or boss_tier(n) > 0:
		return "march"
	var last := ["march"]
	for i in range(Config.siege_first_night + 1, n + 1):
		var r := RandomNumberGenerator.new()
		r.seed = hash([Run.world_seed, "night", i])
		var pool: Array = NightData.DEFS.keys().filter(func(id): return NightData.DEFS[id]["from"] <= i and not id in last)
		last.append("march" if boss_tier(i) > 0 else pool[r.rand_weighted(pool.map(func(id): return NightData.DEFS[id]["often"]))])
		if last.size() > 2:
			last.pop_front()
	return last[-1]


## Schaden-Faktor für ein Element (nur nachts)
func wind_factor(elem: String) -> float:
	if fortress.phase() != "night":
		return 1.0
	var w := wind(fortress.day)
	return Config.wind_strong if elem == w[0] else (Config.wind_weak if elem == w[1] else 1.0)


func wind_text() -> String:
	var w := wind(fortress.day)
	return "+%s −%s" % [w[0], w[1]]


## Abends ansagen; nachts den Erzfeind (Ahnengruft) losschicken
func _night_step() -> void:
	var ph: String = fortress.phase()
	if ph != "work" and _wind_told != fortress.day:
		_wind_told = fortress.day
		var w := wind(fortress.day)
		get_tree().call_group("hud", "toast", "Tonight the wind of %s blows strong – %s wanes." % [w[0], w[1]], 6.0)
	if ph == "night" and _hushed_day != fortress.day and not active and last_night < fortress.day and is_siege_night(fortress.day) and silent():
		_hushed_day = fortress.day
		Sfx.play("toll", -10.0, 0.0)
		get_tree().call_group("hud", "toast", "The bell hangs still. Nothing comes out of %s any more." % Dungeons.DEFS[night_type(fortress.day)]["name"], 7.0)
	if ph == "night" and _fate_day != fortress.day:
		_fate_day = fortress.day
		if Run.fate_night(fortress.day, boss_tier(fortress.day) > 0):   # 20.12.: der Ahne flüstert
			get_tree().call_group("hud", "toast", "\u201c%s\u201d" % Run.whisper(Run.mask), 8.0)
			Ancestor.appear(get_parent(), fortress)
		elif Unmaking.holds("stelae"):   # Weinende Stelen: jede Nacht einer
			Ancestor.appear(get_parent(), fortress)
	if ph == "night" and _nemesis_day != fortress.day and not Run.nemesis.is_empty() \
			and fortress.day >= Config.nemesis_night:
		_nemesis_day = fortress.day
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.has_meta("nemesis"):
				return   # ist noch da
		spawner.spawn_nemesis()


func _process(delta: float) -> void:
	if not fortress.is_fire_burning():
		return
	_update_omen()
	_night_step()
	if fortress.day != _announced_day:
		_announced_day = fortress.day
		# Keine Morgen-Meldung mehr für normale Belagerungen, Rottenführer und Nacht-Bosse (Wunsch Max, zehnter Chat):
		# „wer es verpennt, ist selbst schuld“ – gewarnt wird nur noch vom Hund kurz vorher. Nur der Avatar wird angesagt.
		_milestones()
		if boss_tier(fortress.day) == 5:
			get_tree().call_group("hud", "toast", "Tonight the Avatar of Darkness comes!" if fortress.day == Config.avatar_every
					else "Tonight the Avatar of Darkness returns – stronger than before!", 7.0)
		elif siege_tonight() and fortress.day >= Config.rain_first and boss_tier(fortress.day) == 0 \
				and _rng.randf() < Config.rain_chance:
			rain_day = fortress.day
			get_tree().call_group("hud", "toast", "Ash rain! Today the Ashcatcher gathers %d× as much – but more will come tonight." % roundi(Config.rain_catch), 7.0)
	if not active and siege_tonight() and fortress.phase() == "night":
		_start()
	if active and raiding:
		raid_left -= delta
		if raid_left <= 0.0:
			_raid_over()
			return
	if active:
		_spawn_step(delta)
		_riser_step(delta)
		_call_step(delta)
		_squad_step(delta)
		_extras_step(delta)
		_defend(delta)
		_mark_last()
		_check_end()


## 31.12. (endloser Lauf): Jeden Morgen – neuer Rekord, größeres Feuer, neuer Fluch. Wie viele Flüche schon dazukamen, steht
## in Run.late: so holt auch ein geladener Stand genau die fehlenden nach.
func _milestones() -> void:
	var held: int = fortress.day - 1
	if held > 1 and held == int(get_tree().get_first_node_in_group("save").erbe().get("best", 0)) + 1:
		get_tree().call_group("hud", "toast", "No fire of yours has ever burned this long.", 6.0)
	if held > 0 and held % Config.fire_grow_every == 0:
		get_tree().call_group("hud", "toast", "%s nights it has burned – the fire's light reaches further." % Run.number(held, true), 7.0)
	while fortress.day >= Config.curse_from + Config.curse_every * Run.late:
		var id := Run.late_curse()
		if id != "":
			get_tree().call_group("hud", "toast", "A curse settles over the passage: %s – %s." % [Run.CURSES[id]["name"], Run.CURSES[id]["text"]], 9.0)


## 23. Chat: Sind nur noch wenige Angreifer übrig (und keiner kommt mehr nach), sind sie markiert:
## auch im Dunkeln sichtbar – sonst führte der rote Pfeil zu einem Gegner, den man nicht sah.
func _mark_last() -> void:
	if attackers_left() > Config.siege_mark_left:
		return
	for e in _enemies:
		if is_instance_valid(e) and e.is_alive() and not e.get("siege_marked"):
			e.siege_marked = true


## 23. Chat: Die Nacht hielt lange genug an – im Morgengrauen ziehen sich die Übrigen zurück (das Tor hat gehalten).
func dawn_retreat() -> void:
	if not active:
		return
	_dismiss()
	_crow_flocks = 0
	_squads.clear()
	get_tree().call_group("hud", "toast", "Daybreak – the rest withdraw into the darkness.")
	_end(not raiding)


## Warnung kurz vor der Belagerung (früher der Hund; Wunsch Max, 28. Chat: Hundehütte weg, Warnung bleibt).
func warning_active() -> bool:
	return not active and siege_tonight() and fortress.phase() == "free" \
			and fortress.phase_left() <= Config.watch_warning


func _update_omen() -> void:
	var warn := warning_active()
	if warn:
		fortress.defense.update_defense()   # Wunsch Max (elfter Chat): bei der Warnung schon auf den Turm und ans Tor
	if warn and not _omen_announced:
		_omen_announced = true
		get_tree().call_group("save", "save_soon")
		get_tree().call_group("hud", "toast", "The watch cries out – they're coming!", 5.0)


func _start() -> void:
	active = true
	spoils.clear()
	gate.low = 1.0
	fire.omen = false
	last_night = fortress.day
	fortress.mood_shock(-Config.siege_fear)
	if not FirstNight.on():   # zählt nicht mit: neun Angreifer, die zweite Nacht bleibt wie immer
		count += 1
	_boss_tier = boss_tier(fortress.day)
	var scouts := _unsent()
	_to_spawn = _usual_size()
	if _boss_tier == 5 and fortress.day == Config.avatar_every:   # sein erstes Kommen: feste Größe
		_to_spawn = Config.avatar_siege_size_boss if get_parent().get("boss_defeated") else Config.avatar_siege_size
	elif rain_day == fortress.day:
		_to_spawn = roundi(_to_spawn * (1.0 + Config.rain_more))
	night_id = "march" if scouts else night_type(fortress.day)
	_night = NightData.DEFS[night_id]
	var share := 1.0 if _boss_tier == 0 else 1.0 - Gruft.shut_count() / float(NightData.DEFS.size())   # Bosse kommen ohne die Truppen geschlossener Portale
	if scouts:
		share = Config.scouts_share
	elif Dungeons.adrift(night_id):   # das Nichts um sein Portal nährt es
		share += Config.adrift_more
	_to_spawn = roundi(_to_spawn * _night["size"] * share * _more())
	_turn = "" if scouts else _second_type(fortress.day)
	_call_t = Config.gravecaller_after if not scouts and _is_called(fortress.day) else -1.0
	_caller = null
	_fallen.clear()
	_mini = 0 if scouts else mini_boss(count, fortress.day)
	_foes = _to_spawn
	_boss_name = ""
	_elites = 0 if _night.has("horde") or fortress.day < Config.elite_night else 1 + (fortress.day - Config.elite_night) / Config.elite_every
	if scouts:
		_elites = 1
	_elite_gap = _to_spawn / (_elites + 1)
	_setup_extras()
	_muster()
	_enemies.clear()
	_risers.clear()
	var rise := ceili(_to_spawn * Config.remains_rise)
	for r: Remains in get_tree().get_nodes_in_group("remains").filter(_lies_near):
		if rise > 0:
			_risers.append([r, mini(r.count(), rise)])
			rise -= r.count()
	if not _risers.is_empty():
		get_tree().call_group("hud", "toast", "The dead you left outside are rising.", 5.0)
	spawner.enabled = false
	# herumstreifende Gegner weit weg vom Hüter ziehen sich zurück – die Dunkelheit sammelt sich zum Sturm
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.is_in_group("boss") and not e.has_meta("gruft") and e.siege_gate == null and e.global_position.distance_to(player.global_position) > 20.0:
			e.queue_free()
	get_tree().call_group("hud", "bell")
	Sfx.play("bell", 2.0, 0.0)
	get_tree().call_group("hud", "toast",
			"The bell tolls – the Avatar's storm!" if _boss_tier == 5 else
			"The bell tolls – the Avatar has missed his host. He sends scouts." if scouts else "The bell tolls – siege!")


## „Die Dunkelheit lernt“ bringt mehr Angreifer; ein Schwarm ist schon einer und wächst nur halb so stark.
func _more() -> float:
	return 1.0 + dread * Config.dread_size * (0.5 if _night.has("horde") else 1.0)


func _usual_size() -> int:
	return mini(Config.siege_size + Config.siege_growth * (count - 1), maxi(Config.siege_size_max, Config.siege_size))


## Die Angreifer der Nachtart _night sammeln sich.
func _muster() -> void:
	if _night.has("leader"):
		_mini = maxi(count / Config.miniboss_every, 1)
	_boss_t = 9.0 if _boss_tier > 0 or _mini > 0 else -1.0   # der Boss kommt nach den ersten Gruppen
	_column_done = false
	_spawn_t = 0.0
	if _night.has("horde"):
		_horde = Horde.new()
		spawner.add_child(_horde)
		_horde.setup(gate, player)
		_wave = mini(Config.horde_max, ceili(_to_spawn * Config.horde_first))
		_spawn_t = Config.horde_muster
		Sfx.play("howl", 6.0, 0.05)


## 31.12. „Die Nacht kippt“: welche Nachtart in Nacht n noch nachkommt ("" = keine). Steht mit dem Lauf fest.
func _second_type(n: int) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = hash([Run.world_seed, "turn", n])
	if n < Config.turn_from or boss_tier(n) > 0 or r.randf() >= Config.turn_chance:
		return ""
	var pool: Array = NightData.DEFS.keys().filter(func(id): return id != "march" and id != night_id and NightData.DEFS[id]["from"] <= n and not Gruft.is_shut(id))
	if pool.is_empty():
		return ""
	return pool[r.randi() % pool.size()]


## Die erste Welle ist fast geschlagen, und das Tor steht noch gut da: Die zweite rückt an.
func _turn_step() -> void:
	if _turn == "" or raiding or _boss_t >= 0.0 or attackers_left() > mini(Config.turn_left, _foes / 3):
		return
	if gate.low < Config.turn_gate:
		_turn = ""
		return
	if _horde:   # der Rest des Schwarms kämpft als einzelne Kriecher weiter
		_enemies.append_array(_horde.break_in(_horde.count()))
		_horde.finish()
		_horde = null
	night_id = _turn
	_turn = ""
	_night = NightData.DEFS[night_id]
	var more := roundi(_usual_size() * _night["size"] * Config.turn_size * _more())
	_to_spawn += more
	_foes += more
	_elites = 0
	_mini = 0
	_crow_flocks += 0 if Unmaking.holds("crowtree") else _night.get("crows", 0)
	_muster()


## Kommt in Nacht n The Gravecaller? In Bonereach weckt schon The Bone Lord die Toten.
func _is_called(n: int) -> bool:
	var r := RandomNumberGenerator.new()
	r.seed = hash([Run.world_seed, "caller", n])
	return n >= Config.gravecaller_from and boss_tier(n) == 0 and not Run.treeless() and r.randf() < Config.gravecaller_chance


func _call_step(delta: float) -> void:
	if _call_t >= 0.0:
		_call_t -= delta
		if _call_t < 0.0 and not raiding:
			_caller = Gravecaller.new()
			_caller.player = player
			_caller.siege_gate = gate
			spawner.add_child(_caller)
			_caller.global_position = _dark_spot(_caller_pick)
			_enemies.append(_caller)
	if thief() == null:
		_fallen.clear()
	for f in _fallen:
		f[2] -= delta
	if not _fallen.is_empty() and _fallen[0][2] <= 0.0 and attackers_alive() < Config.siege_column_max:
		var f: Array = _fallen.pop_front()
		var e: EnemyBase = f[0].new()
		e.hp_scale = Config.gravecaller_life * (1.0 + dread * Config.dread_tough * Config.enemy_life_share)
		_stand(e, f[1])
		e.power *= 1.0 + dread * Config.dread_tough
		e.xp = 0
		_caller.beckon()


## Weit draußen vor dem Tor, aber nie hinter einem Baum: Man soll ihn sehen.
func _caller_pick() -> Vector3:
	var p: Vector3
	for i in 12:
		p = gate.global_position * Vector3(1, 0, 1) + Vector3(_rng.randf_range(9.0, 18.0) * (1 if _rng.randf() < 0.5 else -1), 0, -Config.gravecaller_dist * _rng.randf_range(0.85, 1.1))
		if not Umriss.hidden(p):
			break
	return p


## Wer sich gerade die Glut der Gefallenen nimmt (null = niemand, sie gehört dem Helden).
func thief() -> EnemyBase:
	return _caller if is_instance_valid(_caller) and _caller.is_alive() else null


## Ein Angreifer fiel: Lebt The Gravecaller, steht er einmal wieder auf.
func _on_fallen(e: EnemyBase) -> void:
	if thief() != null:
		_fallen.append([e.get_script(), e.global_position, Config.gravecaller_wait])


func _spawn_step(delta: float) -> void:
	_turn_step()
	if _boss_t >= 0.0:
		_boss_t -= delta
		if _boss_t < 0.0:
			_spawn_boss()
	_spawn_t -= delta
	if _horde and not raiding:
		_horde_step()
		return
	if _to_spawn <= 0 or _spawn_t > 0.0:
		return
	# Platz: nur Angreifer zählen (nicht der Hauptmann, nicht herumstreifende Gegner) – sonst konnte der
	# letzte Angreifer nie erscheinen und die Anzeige blieb bei „1 Angreifer“ stehen.
	var room := maxi(Config.siege_column_max, Config.max_enemies) - attackers_alive()   # 26.12.: Nachschub, bis der Zug wieder voll ist
	if Config.siege_squads and Config.siege_column and not raiding and not _column_done:
		# 27. Chat (Max): ein langer Belagerungszug, schmal und tief, manche mit Fackeln. 26.12.: der Rest kommt in Trupps
		# von den Seiten – so kann der Held nicht alles allein im Zug abfangen, Wachen und Bögen zählen.
		var cap := maxi(Config.siege_column_max, Config.max_enemies)
		var n := mini(ceili(_to_spawn * Config.siege_column_share), cap - attackers_alive())
		if n < mini(3, _to_spawn):
			_spawn_t = 1.0
			return
		_column_done = true
		_spawn_t = Config.siege_squad_interval * 2.0 / (1.0 + 2.0 * dread)
		_open_squad = _new_squad(true)
		for i in n:
			if _to_spawn <= 0:
				break
			_spawn_one()
		var col = _open_squad
		_open_squad = null
		if not col.members.is_empty():
			col.arrange()
			_squads.append(col)
			_give_torches(col.members)
			_horn_ms = Time.get_ticks_msec()
			Sfx.play("horn", 0.0, 0.03)
		return
	if Config.siege_squads and not raiding:
		# 24. Chat: ein ganzer Trupp auf einmal, weit draußen im Dunkeln – er marschiert dann geschlossen heran
		var size := Config.siege_squad_size
		var n := mini(mini(size, _to_spawn), room)
		if n < mini(3, _to_spawn):
			_spawn_t = 1.0   # warten, bis Platz für einen richtigen Trupp ist (kein Grüppchen aus 1–2)
			return
		_spawn_t = Config.siege_squad_interval / (1.0 + dread)
		_open_squad = _new_squad()
		for i in n:
			if _to_spawn <= 0:
				break
			_spawn_one()
		var sq = _open_squad
		_open_squad = null
		if not sq.members.is_empty():
			sq.arrange()
			_squads.append(sq)
			_give_torches(sq.members)
			var now := Time.get_ticks_msec()
			if now - _horn_ms > 15000:   # 25. Chat: Kriegshorn beim Aufbruch (höchstens alle 15 s)
				_horn_ms = now
				Sfx.play("horn", 0.0, 0.03)
		return
	_spawn_t = Config.siege_batch_interval
	var n := mini(mini(Config.siege_batch, _to_spawn), room)
	for i in n:
		if _to_spawn <= 0:
			break
		_spawn_one()


## Die Horde kommt in Wellen: Jede sammelt sich im Dunkeln vor dem Tor, dann bricht sie los. Ist sie fast erschlagen, sammelt sich die nächste.
func _horde_step() -> void:
	if _horde.waiting and _spawn_t <= 0.0:
		_horde.charge()
		Sfx.play("horn", 2.0, 0.03)
		Sfx.play("roar", -2.0, 0.05)
		get_tree().call_group("camera", "impact", 0.5)
	if _wave <= 0 and _to_spawn > 0 and not _horde.waiting and _horde.count() < Config.horde_next:
		_wave = mini(Config.horde_max, _to_spawn)
		_spawn_t = Config.horde_muster
		Sfx.play("howl", 6.0, 0.05)
	for i in mini(_wave, 4):
		var a := _rng.randf_range(-0.9, 0.9)
		var p: Vector3 = gate.global_position + Vector3(sin(a), 0, -cos(a)) * _rng.randf_range(16.0, 38.0)
		p.y = 0.0
		if not _horde.open_at(p) or p.distance_to(player.global_position) < Config.spawn_min_distance or Lights.is_lit(p):
			continue
		var e := _make(Horde.Member)
		_place(e, p)
		_horde.add(e, p)
		_wave -= 1
		if _rng.randf() < 0.03:
			_give_torch(e)


## 24. Chat: neuer Trupp – Sammelplatz weit draußen im Dunkeln, Marschziel das Tor.
func _new_squad(column := false):
	var sq = SquadScript.new()
	var g: Vector3 = gate.global_position
	g.y = 0.0
	if column:   # 27. Chat: langer Zug – fast gerade von vorn, damit das Ende des Zugs noch auf der Karte liegt
		sq.column = true
		sq.per_row_fix = Config.siege_column_width
		sq.row_gap = Config.siege_column_gap
		sq.center = _dark_spot(_column_pick)
		sq.goal = g + Vector3(0, 0, -2.0)
		sq.charge_dist = Config.siege_charge_dist
		return sq
	sq.center = _dark_spot(_front_pick)
	sq.goal = g + Vector3(0, 0, -2.0)
	sq.charge_dist = Config.siege_charge_dist
	if Config.siege_column:
		sq.per_row_fix = Config.siege_column_width
		sq.row_gap = Config.siege_column_gap
	return sq


func _front_pick() -> Vector3:
	var a := deg_to_rad(_rng.randf_range(-Config.siege_march_spread, Config.siege_march_spread))
	var g: Vector3 = gate.global_position
	g.y = 0.0
	return g + Vector3(sin(a), 0, -cos(a)) * (Config.siege_march_dist + _rng.randf_range(-2.0, 4.0))


func _column_pick() -> Vector3:
	var a := deg_to_rad(_rng.randf_range(-Config.siege_column_spread, Config.siege_column_spread))
	var g: Vector3 = gate.global_position
	g.y = 0.0
	return g + Vector3(sin(a), 0, -cos(a)) * (Config.siege_march_dist + _rng.randf_range(0.0, 4.0))


## 27. Chat (Max): manche Belagerer tragen Fackeln – im Zug gleichmäßig verteilt (nicht alle vorn).
func _give_torches(members: Array) -> void:
	if Config.siege_torch_share <= 0.0:
		return
	var every := maxi(1, roundi(1.0 / Config.siege_torch_share))
	var k := _rng.randi_range(0, every - 1)
	for e in members:
		k += 1
		if k % every == 0 and is_instance_valid(e):
			_give_torch(e)


func _give_torch(e: Node3D) -> void:
	var t := TorchScript.new()
	t.setup(e, e._bar_height() * 0.62, -1.0 if _rng.randf() < 0.5 else 1.0)
	e.get_parent().add_child(t)


## Sucht mit pick (liefert einen Vorschlag) eine Stelle draußen, die nicht im Licht und nicht beim Helden liegt.
## Findet sich keine, nimmt sie den letzten Vorschlag (die Belagerung darf auch im Licht beginnen).
func _dark_spot(pick: Callable) -> Vector3:
	var p: Vector3 = pick.call()
	for attempt in 14:
		if Outland.is_outside(p, 3.0) and Lights.fixed_source_at(p, 3.0) == null \
				and p.distance_to(player.global_position) >= Config.spawn_min_distance:
			return p
		p = pick.call()
	return p


## 25. Chat: Mitte des nächsten anrückenden Trupps (für die Marschtrommel) – null, wenn keiner marschiert.
func marching_center(from: Vector3):
	if _horde and not raiding:
		return gate.global_position + Vector3(0, 0, -14)
	var best = null
	var bd := INF
	for sq in _squads:
		if sq.charging:
			continue
		var d: float = sq.center.distance_to(from)
		if d < bd:
			bd = d
			best = sq.center
	return best


## 24. Chat: Trupps bewegen; wer losgestürmt ist, fällt aus der Liste.
func _squad_step(delta: float) -> void:
	for sq in _squads.duplicate():
		sq.step(delta)
		if sq.charging:
			_squads.erase(sq)


# --- Krähen (18. Chat) – Angriffsformen und Sturmleitern im 28. Chat entfernt (Max: verschlanken) ---------------

func _setup_extras() -> void:
	var d: int = fortress.day
	fortress.plunder_started()
	_crow_flocks = 0
	if d >= Config.crow_night and _boss_tier == 0 and not Gruft.is_shut("crows") and _rng.randf() < Config.crow_sturm_chance:
		_crow_flocks = 1
	_crow_flocks = 0 if Unmaking.holds("crowtree") else _night.get("crows", _crow_flocks)
	_crow_t = 6.0
	print("Siege %d (night %d, %s): %d attackers, crows %d" % [count, d, night_id, _to_spawn, _crow_flocks])


func _make(script: Script) -> EnemyBase:
	var e: EnemyBase = script.new()
	e.player = player
	e.siege_gate = gate
	e.raider = raiding
	e.hp_scale = _night.get("hp", 1.0) * (1.0 + dread * Config.dread_tough * Config.enemy_life_share)
	return e


func _place(e: EnemyBase, pos: Vector3) -> void:
	spawner.add_child(e)
	e.speed *= _night.get("speed", 1.0)
	e.power *= _night.get("power", 1.0) * (1.0 + dread * Config.dread_tough)
	e.xp *= _night.get("xp", 1)
	e.global_position = pos
	if not e is Horde.Member:
		e.died.connect(_on_fallen)
	if _open_squad != null:   # 24. Chat: in den Trupp
		_open_squad.add(e)
		e.global_position = _open_squad.center
	_enemies.append(e)
	_to_spawn = maxi(_to_spawn - e.weight, 0)


func _front_pos(z0 := -34.0, z1 := -28.0) -> Vector3:
	return Vector3(_rng.randf_range(-8, 8), 0, _rng.randf_range(z0, z1))


## Wer als Nächster kommt: gewürfelt aus der Mischung dieser Nacht.
func _pick_script() -> Script:
	var mix := NightData.mix(night_id, fortress.day)
	var r: float = _rng.randf() * mix.values().reduce(func(a, b): return a + b)
	for script in mix:
		r -= mix[script]
		if r < 0.0:
			return script
	return Crawler


func _spawn_one() -> void:
	if _elites > 0 and _to_spawn <= _elites * _elite_gap:
		_elites -= 1
		var pool: Array = player.builds.missing_runes().filter(func(r): return Elite.POWERS.has(r))   # was seinem Ziel fehlt, zuerst
		if pool.is_empty():
			pool = player.runes.pool.filter(func(r): return Elite.POWERS.has(r))
		var id: String = pool[_rng.randi() % pool.size()]
		var e := _make(NightData.Shield if Elite.POWERS[id][4] in ["wacht", "nacht"] else NightData.Lost)
		_place(e, _front_pos())
		Elite.make(e, id)
		return
	_place(_make(_pick_script()), _front_pos())


## Läuft neben dem Spawnen: Krähenschwärme.
func _extras_step(delta: float) -> void:
	if _crow_flocks > 0:
		_crow_t -= delta
		if _crow_t <= 0.0:
			_crow_t = 12.0 if _night.has("crows") else 25.0
			_spawn_crows()


func _spawn_crows() -> void:
	var room := Config.siege_column_max - attackers_alive()
	var n := mini(Config.crow_flock, room)
	if n <= 0:
		_crow_t = 2.0   # kein Platz: gleich noch einmal
		return
	_crow_flocks -= 1
	var c := Vector3(_rng.randf_range(-20, 20), 0, _rng.randf_range(-45, -38))
	for i in n:
		var e: EnemyBase = Crow.new()
		e.player = player
		spawner.add_child(e)
		e.global_position = c + Vector3(_rng.randf_range(-2, 2), 0, _rng.randf_range(-2, 2))
		_enemies.append(e)


## „12 Getreide, 5 Holz (draußen: 4 Holz)“ – was diese Belagerung gekostet hat.
func _loss_text() -> String:
	return fortress.plunder_summary()


func _spawn_boss() -> void:
	var b: EnemyBase = BossScript.new()
	b.configure(maxi(_boss_tier, 1), _mini if _boss_tier == 0 else 0, fortress.day)
	b.player = player
	if Unmaking.holds("pyre"):
		b.hp_scale *= Config.gift_pyre
	b.siege_gate = gate
	b.raider = raiding
	spawner.add_child(b)
	b.global_position = Vector3(0, 0, -48 if Config.siege_squads else -36)   # 24. Chat: schreitet aus dem Dunkeln heran
	b.home = b.global_position
	_enemies.append(b)
	_boss_name = b.boss_name
	get_tree().call_group("hud", "bell")
	Sfx.play("omen", 3.0, 0.0)
	Sfx.play("roar", 0.0, 0.05)   # 25. Chat
	get_tree().call_group("hud", "toast", "%s approaches from the darkness!" % b.boss_name, 5.0)


## Ein Boss ruft Kriecher aus der Dunkelheit (zählen als Angreifer).
func summon(pos: Vector3, n: int) -> void:
	if not active:
		return
	n = mini(n, Config.max_enemies + 4 - attackers_alive())
	for i in n:
		var e: EnemyBase = Crawler.new()
		e.player = player
		e.siege_gate = gate
		e.raider = raiding
		spawner.add_child(e)
		var a := _rng.randf() * TAU
		e.global_position = pos + Vector3(cos(a), 0, sin(a)) * 3.0
		_enemies.append(e)


## Bonereach: einer nach dem anderen erhebt sich, wo er lag (solange Platz ist).
func _riser_step(delta: float) -> void:
	_riser_t -= delta
	if _riser_t > 0.0 or _risers.is_empty() or attackers_alive() >= Config.siege_column_max:
		return
	_riser_t = Config.remains_wake
	_risers[0][1] -= 1
	if _risers[0][1] < 0 or not is_instance_valid(_risers[0][0]) or not _raise(_risers[0][0]):
		_risers.pop_front()


## Liegt der Haufen draußen in der Nähe des Tors?
func _lies_near(r: Remains) -> bool:
	return not Remains.is_inside(r.global_position) and r.global_position.distance_to(gate.global_position) < Config.remains_reach


func _raise(heap: Remains) -> bool:
	var d := heap.rise_one()
	if d.is_empty():
		return false
	_stand(spawner.BEARER_SCRIPTS.get(d[0], spawner.Restless).new(), d[1])
	return true


## Ein Toter erhebt sich.
func _stand(e: EnemyBase, pos: Vector3) -> void:
	e.player = player
	e.siege_gate = gate
	e.raider = raiding
	spawner.add_child(e)
	e.global_position = pos
	e.rise()
	Lights.cold_flash(pos, 2.0, Color(0.6, 0.72, 1.0), 1.2)
	_enemies.append(e)


## The Bone Lord weckt, was rings um ihn liegt – auch die eben erst Erschlagenen.
func wake(pos: Vector3) -> void:
	var heaps := get_tree().get_nodes_in_group("remains").filter(func(r): return r.global_position.distance_to(pos) < Config.remains_reach)
	heaps.sort_custom(func(a, b): return a.global_position.distance_squared_to(pos) < b.global_position.distance_squared_to(pos))
	var n := mini(Config.bonelord_wakes, Config.siege_column_max + 4 - attackers_alive()) if active else 0
	for r in heaps:
		while n > 0 and _raise(r):
			n -= 1
	if not heaps.is_empty():
		ImpactFx.shockwave(get_parent(), pos, 2.0)


## Bewohner steigen auf den Wachturm und schießen von oben (nicht mehr unsichtbar „von der Mauer“).
## Ohne Wachturm schießt niemand – je höher der Turm, desto mehr Plätze (4 / 6 / 8).
func _defend(delta: float) -> void:
	fortress.defense.update_defense()   # wer heimkommt, steigt hinauf
	_guard_step(delta)
	var shooters: Array = fortress.defense.defenders()
	if shooters.is_empty():
		return
	# Bewohner mit Bogen und gute Schützen zählen doppelt
	var n := 0.0   # Bewohner mit Bogen und gute Schützen zählen doppelt, Ungeübte schießen seltener
	for r in shooters:
		n += (1.0 + (1.0 if r.has_bow else 0.0) + (1.0 if r.has_trait("schuetze") else 0.0)) / r.attack_interval_factor()
	_defense_t -= delta
	if _defense_t > 0.0:
		return
	_defense_t = Config.resident_defense_interval / n
	var shooter: Node3D = shooters[_rng.randi() % shooters.size()]
	var best: Node3D = null
	var best_d: float = fortress.defense.shot_range(20.0)   # ohne Pfeile: Steinwurf, kürzer
	var nest: bool = shooter.fight.on_nest()   # 37. Chat: vom Steg über dem Tor zählt der Abstand am Boden
	for e in _enemies:
		if is_instance_valid(e) and e.is_alive():
			if not nest and not WorldScript.is_inside(e.global_position):
				continue   # vom Wachturm aus nicht über die Klippe
			var d: float = e.global_position.distance_to(shooter.global_position)
			if nest:
				d = Vector2(e.global_position.x - shooter.global_position.x, e.global_position.z - shooter.global_position.z).length()
			if d < best_d + 5.0:   # Ember Arsenal: lieber neben einen Brennenden
				d -= player.builds.powers["pyre"].heat(e)
			if d < best_d:
				best_d = d
				best = e
	if best == null:
		return
	var dmg := Config.resident_bow_damage if shooter.has_bow else Config.resident_defense_damage
	if shooter.has_trait("schuetze"):
		dmg *= 2.0
	dmg *= shooter.combat_factor()   # Kampftraining (v0.4)
	shooter.train("kampf", Config.combat_xp_per_shot)   # wer kämpft, wird besser (Wunsch Max)
	fortress.defense.shoot(self, shooter.global_position + Vector3(0, 1.2, 0), best, dmg, shooter.res_name)   # 1 Pfeil (sonst Stein)
	Sfx.play_at("shoot", shooter.global_position, -10.0)


var _guard_cd := {}               # Wache -> s bis zum nächsten Stich


## Wachen am Tor (Etappe 10): stechen mit dem Speer nach dem nächsten Angreifer in Reichweite (auch durchs Tor).
func _guard_step(delta: float) -> void:
	for g in fortress.defense.guards():
		var cd: float = _guard_cd.get(g, 0.0) - delta
		if cd > 0.0:
			_guard_cd[g] = cd
			continue
		var best: Node3D = null
		var best_d := Config.guard_reach
		for e in _enemies:
			if is_instance_valid(e) and e.is_alive():
				var d: float = Vector2(e.global_position.x - g.global_position.x, e.global_position.z - g.global_position.z).length() - e.hit_radius
				if d < best_d:
					best_d = d
					best = e
		if best == null:
			_guard_cd[g] = 0.3
			continue
		_guard_cd[g] = Config.guard_interval * g.attack_interval_factor() * randf_range(0.85, 1.15)
		var dmg: float = Config.guard_damage * g.combat_factor() * (Config.iron_damage if g.fight.iron else 1.0)
		g.train("kampf", Config.combat_xp_per_shot)
		g.fight.stab(best.global_position)
		best.take_damage(dmg, null)
		if not best.is_alive():
			Chronicle.slew(g.res_name, fortress.day)
		Sfx.play_at("hit", g.global_position, -12.0)


## Ein Angreifer wurde bekehrt (Aura „Bekehren“): zählt nicht mehr zur Belagerung.
func forget_enemy(e: Node3D) -> void:
	_enemies.erase(e)


## Wird vom Pfeil der Bewohner aufgerufen.
func hit(target: Node3D, amount: float, _heal: Dictionary) -> void:
	if is_instance_valid(target) and target.is_alive():
		target.take_damage(amount, null)
		fortress.defense.kindle(target)
		if not target.is_alive() and _heal.get("by", "") != "":
			Chronicle.slew(_heal["by"], fortress.day)


func _check_end() -> void:
	if _to_spawn > 0 or _boss_t >= 0.0 or _crow_flocks > 0 or not _risers.is_empty():
		return
	if ram and attackers_alive() <= 3:
		ram = false
		_place(_make(NightData.Breaker), _front_pos())
		Sfx.play("horn", 0.0, 0.03)
	for e in _enemies:
		if is_instance_valid(e) and e.is_alive():
			return
	_end(not raiding)


func _on_gate_broken() -> void:
	if not active:
		return
	raiding = true
	if thief() != null:   # er hat, was er wollte, und geht mit der geraubten Glut
		_caller.queue_free()
	Run.count("gate")   # 19.12. Ahnengruft
	_escaped = 0
	raid_left = Config.raid_time
	_spared = fortress.residents.size() - ceili(fortress.residents.size() * Config.raid_deaths)
	_elites = 0
	_risers.clear()
	_to_spawn = mini(_to_spawn, Config.raid_extra)   # ein paar strömen noch nach
	for sq in _squads:
		sq.charge()
	_squads.clear()
	fortress.mood_shock(-8.0)
	for r in fortress.residents:
		r.mind.remember("breach")
	get_tree().call_group("hud", "toast", "The gate has fallen – they come to tread out the fire!")
	get_tree().call_group("moments", "gate_falls", gate)
	for e in _enemies:
		if is_instance_valid(e) and e.is_alive() and not e.flying:
			e.raider = true
			e.root(Moments.GATE_HOLD)
	if _horde:
		_break_in.call_deferred()   # das Tor fiel mitten in ihrer Rechnung


func _break_in() -> void:
	for e in _horde.break_in(Config.horde_raiders):
		e.raider = true
		e.root(Moments.GATE_HOLD)
		_enemies.append(e)


## Einbruch: So viele sind schon tot, dass sich die anderen verbarrikadieren. Ab da stirbt keiner mehr.
func barricaded() -> bool:
	return raiding and fortress.residents.size() <= _spared


## Ein Eindringling ist mit seiner Beute durchs Tor entkommen.
func raider_escaped(_e: Node3D) -> void:
	_escaped += 1


## Die Zeit des Einbruchs ist um: wer noch lebt, zieht mit seiner Beute ab.
func _raid_over() -> void:
	_dismiss()
	_end(false)


func _dismiss() -> void:
	if _horde:
		_horde.finish()
	for e in _enemies:
		if is_instance_valid(e) and e.is_alive():
			e.queue_free()


## Erfahrung, die eine Belagerung dieser Art heute etwa brächte (für das geschlossene Portal).
func wave_xp(id: String) -> float:
	var worth := {NightData.Crawler: Config.xp_crawler, NightData.LightEater: Config.xp_lighteater, NightData.Lost: Config.xp_lost,
			NightData.Slinger: Config.xp_slinger, NightData.Breaker: Config.xp_breaker, NightData.Shield: Config.xp_shield}
	var mix := NightData.mix(id, fortress.day)
	var each := 0.0
	for s in mix:
		each += mix[s] * worth[s]
	return each * _usual_size() * NightData.DEFS[id]["size"]


## Das Portal dieser Welle ging zu, während sie am Tor steht: Sie zerfällt auf der Stelle.
func wave_ends(id: String) -> void:
	if not active or _boss_tier > 0 or night_id != id:
		return
	_to_spawn = 0
	_wave = 0
	_boss_t = -1.0
	_call_t = -1.0
	_crow_flocks = 0
	_turn = ""
	_fallen.clear()
	_risers.clear()
	raiding = false
	if _horde:
		_horde.finish()
	for e in _enemies:
		if is_instance_valid(e) and e.is_alive():
			e.player = null        # ohne Erfahrung und Beute
			e.hp = 0.0
			e._die()


## Diese Nacht in die Chronik (auch, wenn mitten in der Belagerung das Feuer erlischt: main.gd).
func chronicle(held: bool) -> void:
	Chronicle.night(fortress.day, night_id, held, _foes, gate.low if held else 0.0, _boss_name, _boss_tier > 0)


## 31.12. „Die Dunkelheit lernt“: Hielt das Tor mühelos, kommt sie stärker wieder; war es knapp oder fiel es, lässt sie nach.
## Eine feste Stärke passt nie: dieselbe Nacht zerbricht ein Dorf und lässt ein anderes unberührt.
func _learn(held: bool) -> void:
	if fortress.day < Config.dread_from:
		return
	var k := -3.0
	if held:
		k = 1.0 if gate.low > 0.85 else (0.4 if gate.low > 0.6 else (0.0 if gate.low > 0.3 else -1.0))
	dread = clampf(dread + k * Config.dread_step, 0.0, Config.dread_max)


func _end(held: bool) -> void:
	_learn(held)
	var was_raid := raiding
	var avatar := avatar_storm()
	raiding = false
	active = false
	fortress.defense.end_defense()   # alle steigen vom Turm
	_guard_cd.clear()
	_to_spawn = 0
	_boss_t = -1.0
	_risers.clear()
	_squads.clear()
	if _horde:
		_horde.finish()
		_horde = null
	spawner.enabled = true
	gate.repair_full()
	_omen_announced = false
	if held:
		var lost := _loss_text()
		get_tree().call_group("hud", "toast", "Siege survived!" + (" Plundered: " + lost if lost != "" else ""))
	elif was_raid:
		var loot: String = _loss_text()
		get_tree().call_group("hud", "toast", ("The intruders are gone." if attackers_alive() + _escaped > 0 \
				else "All intruders have been slain.") + (" Plundered: " + loot if loot != "" else ""))
	chronicle(held)
	siege_ended.emit(held, avatar)


## Angreifer, die gerade leben (ohne die noch nicht erschienenen).
func attackers_alive() -> int:
	var n := 0
	for e in _enemies:
		if is_instance_valid(e) and e.is_alive():
			n += 1
	return n


## Lebende Angreifer (für das HUD).
func attackers_left() -> int:
	var n: int = _to_spawn + _fallen.size() + (1 if _boss_t >= 0.0 else 0) + _risers.reduce(func(a, r): return a + r[1], 0)
	for e in _enemies:
		if is_instance_valid(e) and e.is_alive():
			n += 1
	return n
