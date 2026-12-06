## Der Hüter: läuft, dasht, trägt die Laterne und kämpft über die Skill-Leiste.
extends CharacterBody3D

signal dashed
signal died
signal respawned
signal leveled_up(level: int)

@export var camera_rig: Node3D
@export var respawn_point: Node3D      # das Feuer – hier erscheint er nach dem Tod

@onready var model: Node3D = $Model
@onready var lantern: Node3D = $Model/Lantern
@onready var combat: Node = $Combat
@onready var skill_bar: Node = $SkillBar

const MadnessScript := preload("res://scripts/madness.gd")
var _kk: KayKit = null              # 26. Chat: Stilprobe Grafik (KayKit-Ritter), siehe kaykit.gd
var _kk_on := false
var _road_fort: Node3D = null       # 23. Chat: für das Tempo auf Wegen
var madness: Node                  # Wahnsinn (v0.3), siehe madness.gd
var talismans: Array[String] = []  # gefundene Talismane
var equipped: Array[String] = []   # angelegte Talismane (höchstens Config.talisman_slots)

var facing := Vector3(0, 0, 1)     # Blickrichtung auf dem Boden
## Sichtfeld (vierzehnter Chat): folgt nur der Laufrichtung, weich gedreht – nicht dem automatischen Drehen zu
## Gegnern/Skills und nicht dem Loslassen des Joysticks. Bild (darkness.gd) und Logik (Lights) nutzen genau diese.
var view_dir := Vector3(0, 0, 1)
var _dash_time := 0.0
var _dash_cd := 0.0
var _dash_dir := Vector3.ZERO

var health := 0.0
var potions := 0
var xp := 0
var level := 1
var hurt_flash := 0.0              # für die rote Anzeige am Bildschirmrand
var dead_timer := 0.0              # > 0 solange er tot ist
var protect_timer := 0.0           # > 0: unverwundbar (nach dem Wiedererscheinen)
var carry := {"wood": 0, "food": 0, "stone": 0}   # Inhalt der Trage
var _gather_t := 0.0
var _full_warned := false
var _step_t := 0.0                 # 21. Chat: Takt der Schritt-Klänge
var on_tower: Node3D = null        # Wachturm, auf dem er gerade steht (oder null)
# --- Talentbaum und Rüstung (Wunsch Max, 2.12.) – alles im Spielstand ---
var talent_points := 0             # noch nicht verteilte Talentpunkte (1 je Heldenstufe)
var talents := {}                  # Talent -> Rang (siehe talent_data.gd)
var gear := {}                     # Ausrüstung: Platz ("kopf", "torso" …) -> true, wenn das Teil angelegt ist (gear_data.gd)
var bonus_hp := 0.0                # Bonus-Karte „Zähigkeit“ (+), Ereignisse (−)
var bonus_wick := 0.0              # Bonus-Karte „Langer Docht“
var bonus_potions := 0             # Bonus-Karte „Feldflasche“
# --- Trank-Sorten (22. Chat): Heiltrank = potions (wie bisher), dazu Honig-, Licht- und Kampftrank ---
const POTION_KINDS := ["traenke", "honigtrank", "lichttrank", "kampftrank"]
const POTION_NAMES := {"traenke": "Heiltrank", "honigtrank": "Honigtrank", "lichttrank": "Lichttrank", "kampftrank": "Kampftrank"}
var flasks := {"honigtrank": 0, "lichttrank": 0, "kampftrank": 0}
var potion_sel := "traenke"        # diese Sorte trinkt Taste 1 / der Trank-Knopf
var honey_t := 0.0                 # s Honigtrank (heilt langsam)
var light_t := 0.0                 # s Lichttrank (größere Laterne)
var fury_t := 0.0                  # s Kampftrank (mehr Schaden)
# --- Runen (Wunsch Max, zehnter Chat) – siehe rune_data.gd, alles im Spielstand ---
var runes := {}                    # Runenbeutel: Rune -> Anzahl
var sockets := {}                  # Platz -> Array von {"id": Rune, "left": Belagerungen übrig (-1 = dauerhaft)}
var words := {}                    # Platz -> Runenwort (dann keine einzelnen Runen in diesem Teil)
var _rune_cache := {}
var _rune_dirty := true
var _rush_t := 0.0                 # Sturmschritt: nach einem Kill kurz schneller


func talent(id: String) -> int:
	return int(talents.get(id, 0))


## Maximales Leben: Grundwert + Bonus-Karten/Ereignisse + Talent „Lebenskraft“ + Rüstung.
func max_hp() -> float:
	return maxf(Config.player_max_health + bonus_hp + talent("leben") * Config.talent_hp + gear_hp() + rune_stat("hp"), 30.0)


func lantern_max() -> float:
	return Config.lantern_burn_time + bonus_wick + talent("docht") * Config.talent_wick + rune_stat("wick")


func potions_max() -> int:
	return Config.potions_start + bonus_potions if Config.potions_enabled else 0


## Gibt es überhaupt Tränke? Erst mit dem Alchemisten (Wunsch Max, achter Chat) – vorher kein Knopf, keine Anzeige.
func potions_on() -> bool:
	if not Config.potions_enabled:
		return false
	if potions > 0:
		return true
	var fort := get_tree().get_first_node_in_group("fortress") if is_inside_tree() else null
	return fort != null and (fort.has_built("alchemist") or fort.amount("traenke") >= 1.0)


## Am Feuer: Tränke aus dem Lager nachfüllen (der Alchemist braut sie).
func _refill_potions() -> void:
	if potions >= potions_max():
		return
	var fort := get_tree().get_first_node_in_group("fortress")
	if fort == null:
		return
	var n := mini(potions_max() - potions, int(fort.amount("traenke")))
	if n <= 0:
		return
	fort.add_good("traenke", -float(n))
	potions += n
	get_tree().call_group("hud", "toast", "%d Heiltrank aus dem Lager genommen" % n if n == 1 else "%d Heiltränke aus dem Lager genommen" % n)


## 22. Chat: Honig-, Licht- und Kampftränke am Feuer aus dem Lager nehmen.
func _refill_flasks() -> void:
	var fort := get_tree().get_first_node_in_group("fortress")
	if fort == null:
		return
	var got := []
	for k in flasks:
		var n := mini(int(Config.special_potions_max) - int(flasks[k]), int(fort.amount(k)))
		if n > 0:
			fort.add_good(k, -float(n))
			flasks[k] += n
			got.append("%d %s" % [n, POTION_NAMES[k]])
	if not got.is_empty():
		get_tree().call_group("hud", "toast", ", ".join(got) + " aus dem Lager genommen")


## Wie viele Tränke dieser Sorte trägt der Held?
func potion_count(k: String) -> int:
	return potions if k == "traenke" else int(flasks.get(k, 0))


## Trägt er schon andere Sorten (oder liegen welche im Lager)? Dann gibt es „wechseln“.
func has_special_potions() -> bool:
	for k in flasks:
		if flasks[k] > 0:
			return true
	var fort := get_tree().get_first_node_in_group("fortress") if is_inside_tree() else null
	if fort:
		for k in flasks:
			if fort.amount(k) >= 1.0:
				return true
	return false


## Nächste Sorte wählen (Taste 2 / kleiner Knopf): nur Sorten, die er dabeihat – Heiltrank immer.
func cycle_potion() -> void:
	var i := POTION_KINDS.find(potion_sel)
	for step in range(1, POTION_KINDS.size() + 1):
		var k: String = POTION_KINDS[(i + step) % POTION_KINDS.size()]
		if k == "traenke" or potion_count(k) > 0:
			potion_sel = k
			break
	get_tree().call_group("hud", "toast", "Trank: %s (%d dabei)" % [POTION_NAMES[potion_sel], potion_count(potion_sel)])


## Laufende Trank-Wirkungen (Lichttrank: Laterne größer; Kampftrank: mehr Schaden).
func light_potion_mult() -> float:
	return Config.light_potion_mult if light_t > 0.0 else 1.0


func fury_bonus() -> float:
	return Config.fury_potion_dmg if fury_t > 0.0 else 0.0


func _potion_effects(delta: float) -> void:
	if honey_t > 0.0:
		var dt := minf(delta, honey_t)
		honey_t -= delta
		if health < max_hp():
			heal(Config.honey_potion_heal / maxf(Config.honey_potion_seconds, 1.0) * dt)
	if light_t > 0.0:
		light_t -= delta
	if fury_t > 0.0:
		fury_t -= delta


## Talent kaufen: kostet 1 Punkt, Reihe muss frei sein. true = geklappt.
func can_learn(id: String) -> bool:
	var d: Dictionary = TalentData.DEFS[id]
	return talent_points > 0 and talent(id) < d["max"] and branch_points(d["branch"]) >= TalentData.TIER_POINTS[d["tier"]]


func learn(id: String) -> bool:
	if not can_learn(id):
		return false
	var before := max_hp()
	talents[id] = talent(id) + 1
	talent_points -= 1
	if max_hp() > before:
		health += max_hp() - before   # neues Leben gleich voll
	return true


func branch_points(branch: String) -> int:
	var n := 0
	for id in TalentData.in_branch(branch):
		n += talent(id)
	return n


## Ausrüstung: Leben aus Helm, Kettenhemd und Beinschienen.
func gear_hp() -> float:
	var h := 0.0
	for s in gear:
		if GearData.DEFS[s]["effect"] == "hp":
			h += GearData.value(s)
	return h


## Wirkung eines Teils, wenn es angelegt ist (sonst 0) – für Schaden, Angriffszeit, Tempo.
func gear_bonus(effect: String) -> float:
	for s in gear:
		if GearData.DEFS[s]["effect"] == effect:
			return GearData.value(s)
	return 0.0


## Ein Ausrüstungsteil aus der Werkstatt anlegen.
func equip_gear(slot: String) -> void:
	if gear.has(slot) or not GearData.DEFS.has(slot):
		return
	var before := max_hp()
	gear[slot] = true
	_rune_dirty = true
	health += max_hp() - before
	get_tree().call_group("hud", "toast", "%s angelegt: %s" % [GearData.DEFS[slot]["name"], GearData.effect_text(slot)])


## ---------------------------------------------------------------- Runen
## Summe einer Wirkung aus allen eingesetzten Runen und Runenwörtern (zwischengespeichert).
func rune_stat(key: String) -> float:
	if _rune_dirty:
		_rune_cache = {}
		for slot in sockets:
			if not gear.has(slot):
				continue
			for e in sockets[slot]:
				var d: Dictionary = RuneData.fx(e["id"], slot)
				for k in d:
					_rune_cache[k] = float(_rune_cache.get(k, 0.0)) + float(d[k])
		for slot in words:
			if not gear.has(slot):
				continue
			var d: Dictionary = RuneData.WORDS[words[slot]]["fx"]
			for k in d:
				_rune_cache[k] = float(_rune_cache.get(k, 0.0)) + float(d[k])
		_rune_dirty = false
	return float(_rune_cache.get(key, 0.0))


## Leben bleibt anteilig gleich, wenn sich das maximale Leben durch Runen ändert.
func _runes_changed() -> void:
	var before := max_hp()
	_rune_dirty = true
	var after := max_hp()
	if after > before:
		health += after - before
	health = minf(health, after)


func rune_count(id: String) -> int:
	return int(runes.get(id, 0))


## Eine Rune finden (Beutel). source z. B. „einem Runenstein“.
func add_rune(id: String, source := "", n := 1) -> void:
	if not RuneData.DEFS.has(id):
		return
	runes[id] = rune_count(id) + n
	if source != "":
		get_tree().call_group("hud", "toast", "Rune gefunden: %s (von %s)" % [RuneData.name_of(id), source], 4.0)
		Sfx.play("pickup", 0.0, 0.0)


func _take_rune(id: String, n := 1) -> bool:
	if rune_count(id) < n:
		return false
	runes[id] = rune_count(id) - n
	if runes[id] <= 0:
		runes.erase(id)
	return true


func free_sockets(slot: String) -> int:
	if not gear.has(slot) or words.has(slot):
		return 0
	return RuneData.SOCKETS[slot] - (sockets[slot] as Array).size() if sockets.has(slot) else RuneData.SOCKETS[slot]


## Rune aus dem Beutel in ein Teil setzen.
func socket_rune(slot: String, id: String) -> bool:
	if free_sockets(slot) <= 0 or not _take_rune(id):
		return false
	if not sockets.has(slot):
		sockets[slot] = []
	sockets[slot].append({"id": id, "left": int(RuneData.DEFS[id].get("wear", -1))})
	_runes_changed()
	return true


## Rune herausnehmen: normale zurück in den Beutel, verborgene zerfallen.
func unsocket_rune(slot: String, idx: int) -> void:
	if not sockets.has(slot) or idx < 0 or idx >= sockets[slot].size():
		return
	var e: Dictionary = sockets[slot][idx]
	sockets[slot].remove_at(idx)
	if sockets[slot].is_empty():
		sockets.erase(slot)
	if RuneData.is_hidden(e["id"]):
		get_tree().call_group("hud", "toast", "Die Rune %s zerfällt zu Staub." % RuneData.name_of(e["id"]))
	else:
		add_rune(e["id"])
	_runes_changed()


## Alle normalen Runen eines Teils zurück in den Beutel (vor dem Runenwort). Verborgene zerfallen.
func clear_sockets(slot: String) -> void:
	while sockets.has(slot):
		unsocket_rune(slot, 0)


## Hat der Held die Runen für dieses Runenwort (Beutel + Fassungen des Teils)?
func can_make_word(wid: String) -> bool:
	var w: Dictionary = RuneData.WORDS[wid]
	if not gear.has(w["slot"]) or words.has(w["slot"]):
		return false
	var have := runes.duplicate()
	for e in sockets.get(w["slot"], []):
		have[e["id"]] = int(have.get(e["id"], 0)) + 1
	var need := {}
	for r in w["runes"]:
		need[r] = int(need.get(r, 0)) + 1
	for r in need:
		if int(have.get(r, 0)) < need[r]:
			return false
	return true


## Runen für ein bestelltes Runenwort aus dem Beutel nehmen (das Teil wird vorher geleert).
func reserve_word(wid: String) -> bool:
	if not can_make_word(wid):
		return false
	var w: Dictionary = RuneData.WORDS[wid]
	clear_sockets(w["slot"])
	for r in w["runes"]:
		_take_rune(r)
	return true


## Bestellung zurückgenommen: Runen zurück in den Beutel.
func return_word_runes(wid: String) -> void:
	for r in RuneData.WORDS[wid]["runes"]:
		add_rune(r)


## Der Schmied hat das Runenwort eingeschmiedet.
func apply_word(slot: String, wid: String) -> void:
	words[slot] = wid
	_runes_changed()
	get_tree().call_group("hud", "toast", "Runenwort „%s“ eingeschmiedet: %s" % [RuneData.WORDS[wid]["name"],
			RuneData.fx_text(RuneData.WORDS[wid]["fx"])], 5.0)


## Verschmelzen: 3 gleiche normale Runen -> 1 der nächsten.
func fuse_runes(id: String) -> bool:
	var nxt := RuneData.next_of(id)
	if nxt == "" or rune_count(id) < 3:
		return false
	_take_rune(id, 3)
	add_rune(nxt)
	return true


## Nach jeder Belagerung: verborgene Runen in den Fassungen nutzen sich ab.
func runes_wear() -> void:
	var broke := []
	for slot in sockets.keys():
		for e in sockets[slot].duplicate():
			if int(e["left"]) < 0:
				continue
			e["left"] = int(e["left"]) - 1
			if e["left"] <= 0:
				sockets[slot].erase(e)
				broke.append(RuneData.name_of(e["id"]))
		if sockets[slot].is_empty():
			sockets.erase(slot)
	if not broke.is_empty():
		_runes_changed()
		get_tree().call_group("hud", "toast", "Zerfallen: Rune %s" % ", ".join(broke), 5.0)


## Erlittener Schaden: Anteil, der durch Runen wegfällt.
func rune_armor() -> float:
	var a := rune_stat("armor")
	if madness and madness.value >= 25.0:
		a += rune_stat("mad_armor")
	if lantern and lantern.fuel <= 0.0:
		a += rune_stat("dark_lantern_armor")
	return a


## Ein Gegner fällt: Runen-Wirkungen je Kill.
func rune_on_kill() -> void:
	if rune_stat("kill_heal") > 0.0:
		heal(rune_stat("kill_heal"))
	if rune_stat("kill_lantern") > 0.0:
		lantern.fuel = minf(lantern.fuel + rune_stat("kill_lantern"), lantern_max())
	if rune_stat("kill_calm") > 0.0:
		madness.value = maxf(madness.value - rune_stat("kill_calm"), 0.0)
	if rune_stat("rush") > 0.0:
		_rush_t = 2.0


func _ready() -> void:
	add_to_group("player")
	health = max_hp()
	potions = 0                    # Tränke gibt es erst vom Alchemisten (aus dem Lager)
	collision_layer = 2            # Ebene 2: Hüter (Gegner laufen nicht gegen ihn)
	collision_mask = 1             # stößt nur an die Welt
	madness = MadnessScript.new()
	madness.name = "Madness"
	add_child(madness)


func is_alive() -> bool:
	return dead_timer <= 0.0


func is_dashing() -> bool:
	return _dash_time > 0.0


## self_inflicted: Blutopfer/Blutschwur/Wahn – wirkt auch im Dash, tötet aber nicht.
func take_damage(amount: float, _from: Node3D = null, self_inflicted := false) -> void:
	if not is_alive():
		return
	if self_inflicted:
		health = maxf(health - amount, 1.0)
		hurt_flash = maxf(hurt_flash, 0.15)
		_spawn_number(amount, Color(0.8, 0.3, 0.9))
		return
	if is_dashing() or protect_timer > 0.0:
		return   # während des Dashs und kurz nach dem Wiedererscheinen unverwundbar
	if _now() < _invuln_until:
		return   # Letzter Wall
	amount *= 1.0 - torch_cover(global_position)   # Fackelträger
	if _shield > 0.0 and Time.get_ticks_msec() / 1000.0 < _shield_until:   # Schutzwall (zwölfter Chat)
		var a := minf(_shield, amount)
		_shield -= a
		amount -= a
		if _shield_thorns > 0.0 and _from and _from.has_method("take_damage") and _from.is_in_group("enemies"):
			_from.take_damage(a * _shield_thorns, self)
		if amount <= 0.0:
			_spawn_number(a, Color(0.55, 0.8, 1.0))
			return
	if has_talisman("haste"):
		amount *= 1.2
	amount *= maxf(1.0 - Config.talent_armor * talent("haut"), 0.2)   # Talent „Dicke Haut“
	amount *= maxf(1.0 - rune_armor(), 0.25)   # Runen
	if _from and rune_stat("thorns") > 0.0 and _from.has_method("take_damage") and _from.is_in_group("enemies"):
		_from.take_damage(rune_stat("thorns"), self)   # Runen „Dorn“, „Aschenleib“
	if _kk_on and _kk and amount >= 2.0:
		_kk.action("Hit_A", 1.6)   # 26. Chat: zuckt bei Treffern
	if _from:
		DebugOverlay.watch("Letzter Treffer", "%s (%d)" % [_from.get_script().resource_path.get_file().get_basename(), int(amount)])
	health -= amount
	if _now() < _guard_until and health < max_hp() * 0.2:   # Letzter Wall (20. Chat)
		health = max_hp() if _guard_full else maxf(health, 1.0)
		_guard_until = 0.0
		_invuln_until = _now() + Config.laststand_guard
		Lights.cold_flash(global_position, 2.5, Color(0.55, 0.75, 1.0), 2.0)
	hurt_flash = 0.35
	Sfx.play("hurt")
	_spawn_number(amount, Color(1, 0.3, 0.25))
	if health <= 0.0:
		_die()


# --- Segen (zwölfter Chat): Weckruf und Schutzwall wirken auch auf den Held ---
var _rally_until := 0.0
var _rally_dmg := 0.0
var _shield := 0.0
var _shield_until := 0.0
var _shield_thorns := 0.0


func ally_rally(dmg: float, _haste: float, _spd: float, t: float) -> void:
	_rally_until = Time.get_ticks_msec() / 1000.0 + t
	_rally_dmg = dmg


## Schadensbonus aus dem Weckruf (0 = keiner).
func rally_bonus() -> float:
	return _rally_dmg if Time.get_ticks_msec() / 1000.0 < _rally_until else 0.0


func ally_shield(amount: float, t: float, thorns: float) -> void:
	_shield = maxf(_shield if Time.get_ticks_msec() / 1000.0 < _shield_until else 0.0, amount)
	_shield_until = Time.get_ticks_msec() / 1000.0 + t
	_shield_thorns = thorns


func shield_left() -> float:
	return _shield if Time.get_ticks_msec() / 1000.0 < _shield_until else 0.0


# --- Neue Segen (20. Chat): Fackelträger, Letzter Wall, Hast „Flinke Füße“ ---
var _torch_until := 0.0
var _torch_bonus := 0.0
var _guard_until := 0.0
var _guard_full := false
var _invuln_until := 0.0
var _haste_until := 0.0


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Fackelträger: Laternenkreis für t Sekunden um bonus (0,6 = +60 %) größer.
func torch_boost(t: float, bonus: float) -> void:
	_torch_until = _now() + t
	_torch_bonus = bonus


## Faktor für den Laternenkreis (lantern.gd).
func torch_light_mult() -> float:
	return 1.0 + (_torch_bonus if _now() < _torch_until else 0.0)


## Steht pos im vergrößerten Laternenkreis (Fackelträger)? Dann so viel weniger Schaden (0 … 1).
func torch_cover(pos: Vector3) -> float:
	if _now() >= _torch_until or not is_alive():
		return 0.0
	var d := Vector2(pos.x - global_position.x, pos.z - global_position.z).length()
	return Config.torchbearer_armor if d <= lantern.get_light_radius() else 0.0


func ally_guard(t: float, full: bool) -> void:
	_guard_until = _now() + t
	_guard_full = full


func haste_run(t: float) -> void:
	_haste_until = _now() + t


func ally_missing() -> float:
	return 0.0   # Handauflegen heilt den Held nicht (dafür gibt es Labung)


func ally_heal(amount: float) -> void:
	heal(amount)


func heal(amount: float) -> void:
	if not is_alive():
		return
	health = minf(health + amount, max_hp())


func gain_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_for_next_level():
		xp -= xp_for_next_level()
		level += 1
		talent_points += 1
		Sfx.play("levelup", 0.0, 0.0)
		leveled_up.emit(level)


## EP, die für die nächste Stufe nötig sind.
func xp_for_next_level() -> int:
	return Config.xp_first_level + Config.xp_level_step * (level - 1)


func show_heal(amount: float) -> void:
	_spawn_number(amount, Color(0.4, 1, 0.5), "+")


func drink_potion() -> void:
	if potion_sel != "traenke":
		_drink_special(potion_sel)
		return
	if not is_alive() or potions <= 0 or health >= max_hp():
		return
	potions -= 1
	var h: float = Config.potion_heal * (1.0 + Config.talent_potion * talent("trank") + rune_stat("potion"))   # Talent „Heilkunde“, Runen
	heal(h)
	Sfx.play("drink", 0.0, 0.08)   # 25. Chat
	anim_action("Use_Item")
	_spawn_number(h, Color(0.4, 1, 0.5), "+")


## 22. Chat: Honig-, Licht- oder Kampftrank trinken.
func _drink_special(k: String) -> void:
	if not is_alive():
		return
	if int(flasks.get(k, 0)) <= 0:
		get_tree().call_group("hud", "toast", "Kein %s dabei – am Feuer aus dem Lager nachfüllen (Taste 2: Sorte wechseln)" % POTION_NAMES[k])
		return
	match k:
		"honigtrank":
			if health >= max_hp() and honey_t <= 0.0:
				return
			honey_t = Config.honey_potion_seconds
			get_tree().call_group("hud", "toast", "Honigtrank: heilt %d s lang" % int(Config.honey_potion_seconds))
		"lichttrank":
			light_t = Config.light_potion_seconds
			get_tree().call_group("hud", "toast", "Lichttrank: die Laterne leuchtet %d s lang weiter" % int(Config.light_potion_seconds))
		"kampftrank":
			fury_t = Config.fury_potion_seconds
			get_tree().call_group("hud", "toast", "Kampftrank: +%d %% Schaden für %d s" % [roundi(Config.fury_potion_dmg * 100), int(Config.fury_potion_seconds)])
	flasks[k] -= 1
	Sfx.play("drink", 0.0, 0.08)   # 25. Chat
	if flasks[k] <= 0:
		potion_sel = "traenke"


func _spawn_number(amount: float, col: Color, prefix := "") -> void:
	var num := Label3D.new()
	num.set_script(preload("res://scripts/damage_number.gd"))
	num.setup(amount, col)
	num.text = prefix + num.text
	get_parent().add_child(num)
	num.global_position = global_position + Vector3(0, 2.4, 0)


# --- Talismane (v0.3) ------------------------------------------------------------

func has_talisman(id: String) -> bool:
	return equipped.has(id)


## Einen zufälligen, noch nicht gefundenen Talisman finden. source: wer ihn gebracht hat (für die Meldung).
## Gibt die id zurück ("" = alle schon gefunden -> stattdessen EP).
func find_talisman(source: String) -> String:
	var pool := []
	for id in TalismanData.DEFS:
		if not talismans.has(id):
			pool.append(id)
	if pool.is_empty():
		gain_xp(8)
		get_tree().call_group("hud", "toast", "Nichts Neues – aber Erfahrung (+8 EP)")
		return ""
	var id: String = pool[randi() % pool.size()]
	gain_talisman(id)
	get_tree().call_group("hud", "toast", "Talisman: %s (von %s)" % [TalismanData.name_of(id), source], 4.0)
	return id


func gain_talisman(id: String) -> void:
	if talismans.has(id):
		return
	talismans.append(id)
	Sfx.play("levelup", -4.0, 0.0)
	if equipped.size() < Config.talisman_slots:
		equipped.append(id)
		skill_bar.reset_cycle()
		get_tree().call_group("hud", "toast", "Angelegt: " + TalismanData.name_of(id), 4.0)
	else:
		get_tree().call_group("hud", "toast", "Über „Leiste“ oben links anlegen", 4.0)


## Talisman an- oder ablegen (Menü „Leiste“). Gibt false zurück, wenn kein Platz frei ist.
func toggle_talisman(id: String) -> bool:
	if equipped.has(id):
		equipped.erase(id)
	elif equipped.size() < Config.talisman_slots:
		equipped.append(id)
	else:
		return false
	skill_bar.reset_cycle()
	return true


## Turm besteigen: oben stehen, nicht laufen, mit mehr Reichweite schießen.
func climb(tower: Node3D) -> void:
	on_tower = tower
	skill_bar.interrupt()
	velocity = Vector3.ZERO
	global_position = tower.top_position()
	Sfx.play("gate", -4.0)


## Vom Turm herabsteigen: unten vor dem Turm abstellen.
func descend() -> void:
	if on_tower == null:
		return
	var spot: Vector3 = on_tower.work_spot()
	on_tower = null
	skill_bar.interrupt()
	global_position = spot
	Sfx.play("gate", -4.0)


## Zusätzliche Reichweite (auf dem Turm).
func range_bonus() -> float:
	return on_tower.climb_range_bonus() if on_tower else 0.0


func _die() -> void:
	on_tower = null
	honey_t = 0.0
	light_t = 0.0
	fury_t = 0.0
	health = 0.0
	dead_timer = Config.respawn_delay
	Sfx.play("death", 0.0, 0.0)
	model.visible = false
	skill_bar.interrupt()
	died.emit()


func _respawn() -> void:
	on_tower = null
	madness.add(-Config.madness_death_relief)   # der Tod klärt den Geist etwas
	health = max_hp()
	lantern.fuel = lantern_max()
	model.visible = true
	protect_timer = Config.respawn_protection
	if respawn_point:
		global_position = respawn_point.global_position + Vector3(0, 0, 2.5)
	respawned.emit()


func _physics_process(delta: float) -> void:
	_dash_cd = maxf(_dash_cd - delta, 0.0)
	hurt_flash = maxf(hurt_flash - delta, 0.0)
	if protect_timer > 0.0:
		protect_timer -= delta
		model.visible = fmod(protect_timer, 0.2) > 0.1 or protect_timer <= 0.0   # blinkt
	if not is_alive():
		dead_timer -= delta
		if dead_timer <= 0.0:
			_respawn()
		return
	if talent("regen") > 0 and health < max_hp():
		heal(Config.talent_regen * talent("regen") * delta)   # Talent „Zähes Fleisch“
	if rune_stat("regen") > 0.0 and health < max_hp():
		heal(rune_stat("regen") * delta)   # Runen
	if _rush_t > 0.0:
		_rush_t -= delta

	# Am Feuer: langsam heilen, Tränke auffüllen, Trage abladen
	var src := Lights.refill_source_at(global_position)
	if src != null:
		heal(Config.fire_heal_per_second * delta)
		if Config.potions_refill_at_fire:
			_refill_potions()
			_refill_flasks()
		if not src.is_in_group("beacon"):
			_unload()   # am Leuchtfeuer nicht – dort kann man nur einen Haufen machen (Knopf „Abladen“)
	if Config.potions_enabled and Input.is_action_just_pressed("potion"):
		drink_potion()
	if Config.potions_enabled and Input.is_action_just_pressed("potion_next"):
		cycle_potion()
	_potion_effects(delta)
	if on_tower:
		_tower_step(delta)
		return
	_gather(delta)

	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var move := Vector3.ZERO
	if input.length() > 0.05 and camera_rig:
		move = camera_rig.screen_to_ground(input)
		if move.length() > 1.0 or not Config.joystick_analog:
			move = move.normalized()
		facing = move.normalized()
		if input.length() > 0.35:   # nur bewusstes Laufen dreht das Sichtfeld
			var a := lerp_angle(atan2(view_dir.x, view_dir.z), atan2(facing.x, facing.z), 1.0 - exp(-Config.hero_view_turn * delta))
			view_dir = Vector3(sin(a), 0.0, cos(a))
	elif _dash_time <= 0.0:
		face_nearest_enemy()   # steht er still, schaut er zum nächsten Gegner

	if Input.is_action_just_pressed("dash"):
		try_dash()

	if _dash_time > 0.0:
		_dash_time -= delta
		velocity = _dash_dir * Config.dash_speed
	else:
		velocity = move * Config.player_speed * (1.0 + gear_bonus("speed") + rune_stat("speed") + (0.3 if _now() < _haste_until else 0.0)
				+ (rune_stat("rush") if _rush_t > 0.0 else 0.0))   # Lederstiefel, Runen
		if Config.road_hero:
			if _road_fort == null:
				_road_fort = get_tree().get_first_node_in_group("fortress")
			var rf: Node3D = _road_fort
			if rf and rf.paths:
				velocity *= rf.road_speed_at(global_position)   # 23. Chat: der Held läuft auf Wegen schneller

	move_and_slide()
	global_position.y = 0.0
	# Schritte (21. Chat)
	var spd := Vector2(velocity.x, velocity.z).length()
	if spd > 0.8 and _dash_time <= 0.0:
		_step_t -= delta * spd / Config.player_speed
		if _step_t <= 0.0:
			_step_t = 0.38
			Sfx.play("step", 0.0, 0.15)
	else:
		_step_t = 0.0

	# Figur in Blickrichtung drehen
	var target_angle := atan2(facing.x, facing.z)
	model.rotation.y = lerp_angle(model.rotation.y, target_angle, 1.0 - exp(-40.0 * delta))
	# kleiner Effekt: beim Dash flacher/länger
	var s := 1.0 if _dash_time <= 0.0 or _kk_on else 0.8
	model.scale = model.scale.lerp(Vector3(1, s, 1), 0.4)
	_kk_step(delta, spd)

	DebugOverlay.watch("Pos", "%.1f / %.1f" % [global_position.x, global_position.z])
	DebugOverlay.watch("Stufe", "%d (EP %d/%d)" % [level, xp, xp_for_next_level()])


## Auf dem Turm: steht oben fest, dreht sich zum nächsten Gegner.
func _tower_step(delta: float) -> void:
	velocity = Vector3.ZERO
	global_position = on_tower.top_position()
	face_nearest_enemy()
	var target_angle := atan2(facing.x, facing.z)
	model.rotation.y = lerp_angle(model.rotation.y, target_angle, 1.0 - exp(-40.0 * delta))
	_kk_step(delta, 0.0)


# --- 26. Chat: Stilprobe Grafik (KayKit-Ritter) ------------------------------------------
## Schaltet zwischen alter Figur (Kapsel + Kopf) und KayKit-Ritter um und wählt die Animation.
func _kk_step(delta: float, spd: float) -> void:
	if Config.kaykit != _kk_on:
		_kk_on = Config.kaykit
		for n in ["Body", "Head", "Nose"]:
			model.get_node(n).visible = not _kk_on
		if _kk_on and _kk == null:
			_kk = KayKit.make(model, "knight", 0.75)
		if _kk:
			_kk.root.visible = _kk_on
	if not _kk_on or _kk == null:
		return
	_kk.update(delta, spd, "Walking_A", "Running_A", "Idle", Config.player_speed * 0.55, Config.player_speed)


## Einmalige Animation des Ritters (Schlag, Dash, Trank …).
func anim_action(anim: String, speed := 1.3) -> void:
	if _kk_on and _kk:
		_kk.action(anim, speed)


## Von combat.gd bei jedem Angriff: Nahkampf schwingt das Schwert, alles andere wird „geworfen/gezaubert“.
func anim_attack(id: String) -> void:
	if id in ["sickle", "bell", "rift", "purge", "scythe"]:
		anim_action("1H_Melee_Attack_Slice_Diagonal", 1.6)
	else:
		anim_action("Spellcast_Shoot", 1.6)


func try_dash() -> void:
	if on_tower:
		return   # auf dem Turm kein Dash
	if _dash_cd > 0.0 or _dash_time > 0.0:
		return
	_dash_dir = facing
	skill_bar.interrupt()   # Dash unterbricht den aktuellen Cast
	_dash_time = Config.dash_duration
	_dash_cd = Config.dash_cooldown
	anim_action("Dodge_Forward", 1.6)
	dashed.emit()


## Dreht den Hüter zum nächsten Gegner, falls einer in Kampfreichweite ist.
func face_nearest_enemy() -> void:
	var e: Node3D = combat.nearest_enemy(Config.combat_range + range_bonus())
	if e:
		var to := e.global_position - global_position
		to.y = 0
		if to.length() > 0.1:
			facing = to.normalized()


func carry_total() -> int:
	return carry["wood"] + carry["food"] + carry["stone"]


## Sammeln nur auf Knopfdruck (Wunsch Max, 17. Chat – vorher automatisch beim Stehenbleiben, das störte den Kampf):
## Steht der Held neben einer Pilzstelle, einem Baum oder Felsen, erscheint der Knopf „Holz hacken“ usw. (Taste C).
## Danach sammelt er weiter, bis er sich bewegt, die Trage voll ist oder nichts mehr in Reichweite ist.
## Solange die Leiste kämpft, ruht das Sammeln weiterhin (16. Chat).
var _gather_key := ""
var gather_on := false


## Was liegt in Reichweite? "" = nichts, sonst "wood", "food" oder "stone".
func gather_kind() -> String:
	var t := _gather_target()
	if t[0] != null:
		return "stone" if t[0].is_in_group("rocks") else t[0].kind
	return "wood" if t[1] >= 0 else ""


## Knopf „Sammeln“ gedrückt: an/aus.
func toggle_gather() -> void:
	if gather_on:
		gather_on = false
		_ring().hide_ring()
	elif gather_kind() != "" and not on_tower:
		gather_on = true
		_full_warned = false


func _gather_target() -> Array:
	var node: Node3D = null
	var tree := -1
	var forest := get_tree().get_first_node_in_group("forest")
	for r in get_tree().get_nodes_in_group("resources"):
		if r.is_available() and _flat(r.global_position).distance_to(_flat(global_position)) < Config.gather_range:
			node = r
			break
	if node == null:
		for r in get_tree().get_nodes_in_group("rocks"):
			if r.is_available() and _flat(r.global_position).distance_to(_flat(global_position)) < r.reach():
				node = r
				break
	if node == null and forest:
		tree = forest.nearest(global_position, Config.gather_range)
	return [node, tree]


func _gather(delta: float) -> void:
	if velocity.length() >= 0.1 and gather_on:
		gather_on = false              # losgelaufen: Sammeln vorbei (neu bestätigen)
	if not gather_on:
		_gather_key = ""
		_ring().hide_ring()
		return
	var t := _gather_target()
	var node: Node3D = t[0]
	var tree: int = t[1]
	var forest := get_tree().get_first_node_in_group("forest")
	var key := str(node.get_instance_id()) if node else ("tree%d" % tree if tree >= 0 else "")
	if key != _gather_key:
		_gather_key = key
		_gather_t = 0.0
	if key == "":
		gather_on = false
		_ring().hide_ring()
		return
	if carry_total() >= Config.carry_capacity:
		_ring().hide_ring()
		gather_on = false
		get_tree().call_group("hud", "toast", "Trage voll (%d)" % Config.carry_capacity)
		return
	if skill_bar.running and not skill_bar.waiting and (not skill_bar.always or combat.enemy_near()):
		# 16. Chat (Max): nicht gleichzeitig schießen und sammeln – solange die Leiste kämpft, ruht das Sammeln
		# (der Fortschritt bleibt erhalten und läuft weiter, sobald kein Gegner mehr in Reichweite ist)
		_ring().hide_ring()
		return
	var kind: String = ("stone" if node.is_in_group("rocks") else node.kind) if node else "wood"
	var fort := get_tree().get_first_node_in_group("fortress")
	var need: float = Config.gather_seconds * (fort.tool_factor(kind) if fort else 1.0)   # Werkzeuge
	_gather_t += delta
	# Ladekreis um das, was gerade abgebaut wird
	var col: Color = {"wood": Color(1, 0.75, 0.45), "food": Color(0.5, 1, 0.85), "stone": Color(0.8, 0.8, 0.9)}[kind]
	var spot: Vector3 = node.global_position if node else forest.tree_pos(tree)
	var rr: float = (node.radius + 0.5) if node and node.is_in_group("rocks") else 1.0
	_ring().show_at(spot, _gather_t / need, col, rr)
	if _gather_t >= need:
		_gather_t = 0.0
		var ok: bool = node.take_one() if node else forest.take_one(tree)
		if ok:
			carry[kind] += 1
			if kind == "food":
				Sfx.play("pickup", -6.0)   # Holz und Stein: Holzhacken/Spitzhacke kommen aus forest/rock_node (21. Chat)
			var num := Label3D.new()
			num.set_script(preload("res://scripts/damage_number.gd"))
			num.setup(1, col)
			num.text = "+1 " + {"wood": "Holz", "food": "Nahrung", "stone": "Stein"}[kind]
			get_parent().add_child(num)
			num.global_position = global_position + Vector3(0, 2.4, 0)


var _gather_ring: Node3D = null

func _ring() -> Node3D:
	if _gather_ring == null:
		_gather_ring = MeshInstance3D.new()
		_gather_ring.set_script(preload("res://scripts/gather_ring.gd"))
		get_parent().add_child(_gather_ring)
	return _gather_ring


## Am Feuer: Trage in die Festung abladen.
func _unload() -> void:
	if carry_total() == 0:
		return
	var fort := get_tree().get_first_node_in_group("fortress")
	if fort == null:
		return
	var gave: Dictionary = fort.deposit(carry)
	var parts := []
	if gave["wood"] > 0:
		parts.append("+%d Holz" % gave["wood"])
	if gave["food"] > 0:
		parts.append("+%d Nahrung" % gave["food"])
	if gave["stone"] > 0:
		parts.append("+%d Stein" % gave["stone"])
	if not parts.is_empty():
		get_tree().call_group("hud", "toast", "Abgeladen: " + ", ".join(parts))
	elif carry_total() > 0 and not _full_warned:
		_full_warned = true
		get_tree().call_group("hud", "toast", "Lager voll – Vorratslager bauen!")


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
