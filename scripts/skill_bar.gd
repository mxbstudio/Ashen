## Die Skill-Leiste (Kern des Kampfes).
## Ablauf pro Feld: erst ausholen (Cast-Zeit, Feld füllt sich) -> wenn voll: Skill wird ausgelöst.
## - Felder werden automatisch von links nach rechts abgearbeitet, dann wieder links (Kreis).
##   Mit dem Talisman „Pendel“ läuft sie links -> rechts -> zurück: mittlere Felder kommen doppelt so oft dran.
## - Kein Cooldown: jeder Skill hat eine Cast-Zeit, danach ist das nächste Feld dran.
## - Angriffe wirken selbst. Modifikatoren werden "vorgemerkt" und verändern den
##   nächsten Angriff (auch über das Ende der Leiste hinweg auf das erste Feld).
## - Lage zählt (v0.3): Spiegel kopiert das Feld davor, Schwur im letzten Feld stärkt die ganze nächste Runde.
## - Ohne Angriff in der Leiste passiert nichts.
## - Die Leiste läuft, sobald ein Angriff der Leiste einen Gegner in Reichweite hat (+2 m). Mit dem Knopf
##   „Leiste: AN/AUS“ (Taste R) lässt sie sich ganz abschalten.
## - Ein Dash unterbricht nichts (1.1., Max): das Ausholen läuft in der Bewegung weiter. Ist danach niemand mehr in Reichweite,
##   bleibt der angefangene Cast geladen und holt beim nächsten Gegner nur noch den Rest aus.
## - Jedes Feld holt mit seiner Animation aus, der Treffmoment fällt aufs Ende der Ausholzeit.
## - Combos (24.12.): passen zwei Angriffe hintereinander zusammen (SkillData.COMBOS), wird der zweite zur Combo
##   (skills/combo.gd), höchstens alle Config.combo_every s.
extends Node

signal skill_fired(id: String, slot: int)

var slots: Array[String] = ["sickle", "bow", ""]
var index := 0                     # aktueller Slot
var progress := 0.0                # Sekunden, die der aktuelle Cast schon läuft
var pending_mods: Array[String] = []   # vorgemerkte Modifikatoren
var running := false
var waiting := false               # kein Angriff der Leiste hat einen Gegner in Reichweite -> nichts lädt
var active := true                 # Leiste an? (runder Knopf links neben dem Trank, Taste V; 17. Chat) – false = „Aus“
var always := false                # „Dauer“: läuft durchgehend, auch ohne Gegner (Wunsch Max, 17. Chat)
var stash: Array[String] = []          # Vorrat: besessene Skills, die nicht in der Leiste sind
var levels := {"sickle": 1, "bow": 1}  # jeder Skill nur einmal – dafür mit Stufe
var branches := {}                     # gewählte Abzweigung je Skill: "a" oder "b" (ab Stufe 3)
var forms := {}                        # 56. Chat: gewählte Reichweiten-Form je Angriff (fehlt = Grundform)
var run_forms := {}                    # 24.12.: in diesem Lauf mit Asche gekaufte Formen {Form: Stufe}

var round_bonus := 0.0             # Schwur: Schadensbonus für die laufende Runde
var _oath_pending := 0.0           # Schwur: Bonus für die nächste Runde
var _carry_mods: Array[String] = []    # Bleiche Hand: Modifikatoren wirken noch einmal
var _attack_count := 0             # Glockenseil: jeder 3. Angriff doppelt
var _pdir := 1                     # Pendel: aktuelle Laufrichtung (+1 rechts, −1 zurück)
var _last_index := -1              # zuletzt ausgelöstes Feld (für den Spiegel)
var _haste_next := []              # Hast (20. Chat): Ausholen-Faktoren für die nächsten Angriffe/Segen
var _paused := false              # angefangener Cast ruht (niemand in Reichweite), die Figur hat losgelassen
var _held := 0.0                   # s, die der Schlag schon auf einen Gegner im Feld wartet
var combo: Combo                   # geladen: der nächste Angriff wird zur Combo
var combo_wait := 0.0              # s, bis die nächste Combo laden kann

@onready var player: Node3D = get_parent()


func has_attack() -> bool:
	for s in slots:
		if SkillData.is_attack(s):
			return true
	return false


## Liegt diese Aura in der Leiste und wirkt gerade? (Auren werden nie gecastet, siehe zwölfter Chat)
func aura_on(id: String) -> bool:
	return slots.has(id) and player.is_alive()   # Auren wirken auch, wenn das automatische Angreifen aus ist


## Feld, das die Leiste überspringt: leer (ohne Leeren Kelch) oder eine Aura.
func _skips(i: int) -> bool:
	var id := slots[i]
	return SkillData.is_aura(id) or (id == "" and not _talisman("chalice"))


func has_branch(id: String, b: String) -> bool:
	return branches.get(id, "") == b


func _talisman(id: String) -> bool:
	return player.has_talisman(id)


func pendulum() -> bool:
	return _talisman("pendulum")


## Aktuelle Laufrichtung: +1 = nach rechts, −1 = zurück (nur mit dem Pendel).
func direction() -> int:
	return _pdir if pendulum() else 1


func _start_index() -> int:
	return 0


## Ausholzeit eines Skills mit seiner Formen-Karte (starke Karten holen länger aus, 20.12.).
func cast_time(id: String) -> float:
	var t := SkillData.cast_time(id)
	if SkillData.SKILL_FORMS.has(id):
		t += SkillData.form_windup(form_of(id), player.combat.form_level(id))
	return t


## Cast-Zeit des aktuellen Slots (Echo verlängert den Angriff, Talismane verändern das Tempo).
func current_cast_time() -> float:
	var id := slots[index]
	if id == "":
		return 0.4 if _talisman("chalice") else 0.0
	var t := cast_time(id)
	if id == "laststand" and has_branch("laststand", "b"):
		t *= 2.0   # Wiedergeburt
	if (SkillData.is_attack(id) or SkillData.is_support(id)) and pending_mods.has("echo") and not has_branch("echo", "a"):
		t *= echo_multiplier() + (0.6 if has_branch("echo", "b") else 0.0)
	if SkillData.is_attack(id) or SkillData.is_support(id):
		if pending_mods.has("haste"):
			t = t * Config.haste_slow_share if has_branch("haste", "a") else 0.12   # Hast: sofort (Eile: halb)
		elif not _haste_next.is_empty():
			t *= _haste_next[0]
	if _talisman("haste"):
		t *= 0.75
	if _talisman("wick"):
		t *= 1.15
	if combo and combo.id() == id:
		t = maxf(t, Config.combo_minor_windup if combo.minor() else Config.combo_windup)
	return t


## 0..1 Fortschritt des aktuellen Casts (für die HUD-Anzeige).
func fraction() -> float:
	var t := current_cast_time()
	return clampf(progress / t, 0.0, 1.0) if t > 0.0 else 0.0


## Leiste starten / stoppen (Knopf). Beim Stoppen beginnt sie beim nächsten Start wieder vorn.
func toggle() -> void:
	active = not active
	if not active:
		_reset_cycle()


## Knopf „Leiste“ (17. Chat): Normal → Dauer → Aus → Normal. Gibt den Namen der neuen Stufe zurück.
func cycle_mode() -> String:
	if active and not always:
		always = true
	elif always:
		always = false
		active = false
		_reset_cycle()
	else:
		active = true
	return mode_name()


func mode_name() -> String:
	return "Off" if not active else ("Hold" if always else "Normal")


## Tod: der angefangene Cast ist weg.
func interrupt() -> void:
	progress = 0.0


## Combo, die Feld i mit dem nächsten Angriff oder Segen rechts davon ergibt: [Schlüssel, Feld] oder []. Modifikatoren, Auren und leere
## Felder dazwischen zählen nicht; mit dem Pendel auf dem Rückweg nach links.
func combo_at(i: int, dir := 1) -> Array:
	var j := i + dir
	while j >= 0 and j < slots.size():
		if SkillData.is_attack(slots[j]) or SkillData.is_support(slots[j]):
			var k := SkillData.combo_of(slots[i], slots[j])
			return [k, j] if k != "" else []
		j += dir
	return []


## Totenglocke: ein getöteter Gegner lädt den laufenden Cast auf.
func on_kill() -> void:
	if running and _talisman("deathbell"):
		progress = minf(progress + current_cast_time() * 0.3, current_cast_time() * 0.95)


func _physics_process(delta: float) -> void:
	player.combat.aura_step(delta)
	combo_wait = maxf(combo_wait - delta, 0.0)
	var dashing: bool = progress > 0.0 and player.is_evading()   # im Dash läuft der Cast weiter, auch wenn die Gegner kurz fern sind
	running = active and has_attack() and player.is_alive() and (always or dashing or player.combat.enemy_near())
	if not running:
		waiting = false
		_pause()
		return
	index = clampi(index, 0, slots.size() - 1)
	# leere Slots (mit dem Leeren Kelch nicht) und Auren überspringen
	var guard := 0
	while _skips(index) and guard < slots.size():
		_advance_index()
		guard += 1
	# Die Leiste lädt, sobald irgendein Angriff der Leiste einen Gegner in Reichweite hat (+ etwas Puffer).
	waiting = not always and not dashing and not player.combat.bar_in_range()
	if waiting:
		_pause()
		return
	if (progress == 0.0 or _paused) and (SkillData.is_attack(slots[index]) or SkillData.is_support(slots[index])):
		player.anim_windup(slots[index], current_cast_time() - progress)   # Animation holt aus
	_paused = false
	if _holds_back(delta):
		return
	progress += delta
	if progress >= current_cast_time():
		progress = 0.0
		var id := slots[index]
		if id == "":
			player.lantern.fuel = minf(player.lantern.fuel + 3.0, player.lantern_max())   # Leerer Kelch
		else:
			_execute(id)
		_advance_index()


func _pause() -> void:
	if progress > 0.0 and not _paused:
		_paused = true
		if player.fig:
			player.fig.art.release()


## Ausgeholt, aber niemand steht im Feld: höchstens Config.strike_wait s in der Ausholpose bleiben, statt in die Luft zu schlagen.
## Ein Dash zählt dabei nicht mit, und Angriffe, die den Helden selbst bewegen, warten sein Ende ab.
func _holds_back(delta: float) -> bool:
	if not SkillData.is_attack(slots[index]):
		return false
	var art: Kampfkunst = player.fig.art if player.fig else null
	var gate := current_cast_time() - (art.lead() if art else 0.1)
	var dashing: bool = player.is_evading()
	var late := progress + delta >= gate
	if not (late and dashing and player.combat.moves_hero(slots[index])) and (always or not late or progress >= gate
			or _held >= Config.strike_wait or player.combat.reaches(slots[index])):
		_held = 0.0
		return false
	if not dashing:
		_held += delta
	if art:
		art.wait(delta * 1.5)
	return true


## Zum nächsten Feld (in Laufrichtung). Beim Rundenwechsel greift ein vorgemerkter Schwur.
## Pendel: am rechten bzw. linken Ende kehrt die Richtung um; eine Runde ist einmal hin und zurück.
func _advance_index() -> void:
	if pendulum() and slots.size() > 1:
		var next := index + _pdir
		if next < 0 or next >= slots.size():
			_pdir = -_pdir
			next = index + _pdir
		index = next
	else:
		_pdir = 1
		index = wrapi(index + 1, 0, slots.size())
	if index == _start_index():
		round_bonus = _oath_pending
		_oath_pending = 0.0
		if round_bonus > 0.0 and has_branch("oath", "b"):
			player.take_damage(3.0, null, true)   # Blutschwur


## Ist dieses Feld das letzte belegte (ganz rechts)? Mit dem Pendel: der Umkehrpunkt rechts.
func _is_last_filled(i: int) -> bool:
	for j in range(i + 1, slots.size()):
		if slots[j] != "":
			return false
	return true


func _execute(id: String) -> void:
	match id:
		"oath":
			_oath(index)
		"mirror":
			_mirror(index)
		_:
			if SkillData.is_modifier(id):
				pending_mods.append(id)
			elif SkillData.is_support(id):
				_fire_support(id, 1.0)
			else:
				_fire_attack(id, 1.0)
	_last_index = index
	skill_fired.emit(id, index)


func _fire_attack(id: String, mult: float) -> void:
	var mods := pending_mods.duplicate()
	mods.append_array(_carry_mods)
	_carry_mods.clear()
	if _talisman("palehand") and not pending_mods.is_empty():
		_carry_mods = pending_mods.duplicate()   # wirken beim nächsten Angriff noch einmal
	pending_mods.clear()
	_use_haste(mods)
	_attack_count += 1
	var extra := 1 if _talisman("bellrope") and _attack_count % 3 == 0 else 0
	var landing := _landing(id)
	player.combat.perform(id, mods, mult, extra, landing)
	_combo_step(landing)


## Combo, die mit diesem Schlag einschlägt. Ist niemand da, wird sie nicht verschenkt: normaler Schlag.
func _landing(id: String) -> Combo:
	if combo == null or combo.id() != id:
		return null
	if player.combat.in_range(id):
		return combo
	combo.lapse()
	return null


## Nach jedem Angriff und Segen: eingeschlagene Combo freigeben, sonst mit dem nächsten Feld die nächste laden.
func _combo_step(landing: Combo) -> void:
	if landing:
		combo = null
		combo_wait = Config.combo_minor_every if landing.minor() else Config.combo_every
	if combo == null and combo_wait <= 0.0:
		var next := combo_at(index, direction())
		if not next.is_empty():
			combo = Combo.begin(next[0], player)


## Segen: Echo, Opferlicht und Schwur wirken mit (werden verbraucht), andere Modifikatoren warten auf den nächsten Angriff.
func _fire_support(id: String, mult: float) -> void:
	var used := []
	for m in pending_mods:
		if m in ["echo", "sacrifice", "oath", "haste"]:
			used.append(m)
	for m in used:
		pending_mods.erase(m)
	_use_haste(used)
	player.combat.support(id, used, mult)
	var landing := _landing(id)
	if landing:   # der Segen wirkt wie immer, dazu schlägt die Combo ein (ohne Schaden)
		landing.strike(func(e: Node3D, _tier: int) -> void: landing.touch(e))
	_combo_step(landing)


## Hast verbraucht (20. Chat): danach ggf. weitere schnellere Angriffe vormerken, „Flinke Füße“ = schneller laufen.
func _use_haste(mods: Array) -> void:
	if not _haste_next.is_empty():
		_haste_next.pop_front()
	var n := mods.count("haste")
	if n == 0:
		return
	var lvl := level_of("haste")
	if has_branch("haste", "a"):
		_haste_next = [Config.haste_slow_share]   # „Eile“: auch der nächste halb so lang
	if lvl > 1:
		_haste_next.append(maxf(1.0 - 0.1 * (lvl - 1), 0.5))   # höhere Stufe: auch der danach etwas schneller
	if has_branch("haste", "b"):
		player.haste_run(3.0)


## Schwur: im letzten Feld (oder mit „Ewiger Schwur“ überall) -> Bonus für die ganze nächste Runde.
func _oath(i: int) -> void:
	var lvl := level_of("oath") - 1
	if has_branch("oath", "a"):
		_oath_pending = maxf(_oath_pending, 0.15 + Config.oath_per_level * lvl)
	elif _is_last_filled(i):
		var base := 0.5 if has_branch("oath", "b") else Config.oath_bonus
		_oath_pending = maxf(_oath_pending, base + Config.oath_per_level * lvl)
	else:
		pending_mods.append("oath")


## Spiegel: das zuvor gelaufene Feld wird noch einmal ausgelöst (links davon, beim Pendel-Rückweg rechts).
func _mirror(_i: int) -> void:
	var prev := _last_index
	if prev < 0 or prev >= slots.size():
		return
	var left := slots[prev]
	if left == "" or left == "mirror":
		return
	if SkillData.is_modifier(left):
		var times := 2 if has_branch("mirror", "b") else 1
		for t in times:
			if left == "oath":
				_oath(prev)
			else:
				pending_mods.append(left)
	elif SkillData.is_aura(left):
		return
	elif SkillData.is_support(left) and not has_branch("mirror", "b"):
		_fire_support(left, 1.0 if has_branch("mirror", "a") else Config.mirror_copy + Config.mirror_per_level * (level_of("mirror") - 1))
	elif not has_branch("mirror", "b"):
		var m := 1.0 if has_branch("mirror", "a") else Config.mirror_copy + Config.mirror_per_level * (level_of("mirror") - 1)
		_fire_attack(left, minf(m, 1.0))


# --- Besitz, Stufen & Umbau -----------------------------------------------

func owns(id: String) -> bool:
	return levels.has(id)


func level_of(id: String) -> int:
	return levels.get(id, 1)


## Echo: Cast-Verlängerung (sinkt mit der Echo-Stufe).
func echo_multiplier() -> float:
	return maxf(1.05, Config.echo_cast_multiplier - Config.echo_cast_per_level * (level_of("echo") - 1))


## Reichweiten-Form eines Angriffs (56. Chat). Andere als die Grundform nur, wenn in diesem Lauf gekauft (24.12.).
func form_of(id: String) -> String:
	var f: String = forms.get(id, "")
	return f if SkillData.forms_for(id, run_forms.keys()).has(f) else SkillData.base_form(id)


## Stufe einer Form (I–III, im Lauf gehoben).
func form_level(f: String) -> int:
	return run_forms.get(f, 1)


## Nächste erlaubte Form (Knopf im Leisten-Menü).
func cycle_form(id: String) -> void:
	var list: Array = SkillData.forms_for(id, run_forms.keys())
	if list.size() < 2:
		return
	forms[id] = list[(list.find(form_of(id)) + 1) % list.size()]
	_reset_cycle()


func upgrade(id: String) -> void:
	levels[id] = mini(level_of(id) + 1, Config.max_skill_level)


func choose_branch(id: String, b: String) -> void:
	branches[id] = b


## Muss bei der nächsten Stufe eine Abzweigung gewählt werden?
func needs_branch(id: String) -> bool:
	return level_of(id) + 1 >= Config.branch_level and not branches.has(id) and SkillData.BRANCHES.has(id)


## Ein weiteres Feld rechts anhängen – es bleibt leer, man füllt es selbst (Menü „Leiste“).
func add_slot() -> void:
	slots.append("")
	_reset_cycle()


## Neuen Skill bekommen: kommt in den Vorrat – einsetzen kann man ihn selbst (Menü „Leiste“).
## In der ersten Nacht gibt es das Menü noch nicht, da rückt er gleich in ein leeres Feld (dann true).
func add_skill(id: String) -> bool:
	levels[id] = 1
	stash.append(id)
	if not FirstNight.on() or not "" in slots:
		return false
	put_from_stash(slots.find(""), stash.size() - 1)
	return true


## Feld mit einem Skill aus dem Vorrat belegen (der alte wandert in den Vorrat).
func put_from_stash(slot: int, stash_index: int) -> void:
	var incoming := stash[stash_index]
	stash.remove_at(stash_index)
	if slots[slot] != "":
		stash.append(slots[slot])
	slots[slot] = incoming
	_reset_cycle()


## Feld leeren (Skill wandert in den Vorrat).
func clear_slot(slot: int) -> void:
	if slots[slot] != "":
		stash.append(slots[slot])
		slots[slot] = ""
	_reset_cycle()


func swap_slots(a: int, b: int) -> void:
	var t := slots[a]
	slots[a] = slots[b]
	slots[b] = t
	_reset_cycle()


## Nach einem Umbau beginnt die Leiste wieder am Anfang, ohne Vormerkungen.
func _reset_cycle() -> void:
	index = _start_index()
	_pdir = 1
	_last_index = -1
	progress = 0.0
	pending_mods.clear()
	_carry_mods.clear()
	_haste_next.clear()
	round_bonus = 0.0
	_oath_pending = 0.0
	if combo:
		combo.lapse()


func reset_cycle() -> void:
	_reset_cycle()
