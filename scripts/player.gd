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
var fig: Figur = null              # 42. Chat: Held mit Skelett (Quaternius-Puppe), siehe figur.gd
var _road_fort: Node3D = null       # 23. Chat: für das Tempo auf Wegen
var madness: Node                  # Wahnsinn (v0.3), siehe madness.gd
var talismans: Array[String] = []  # gefundene Talismane
var equipped: Array[String] = []   # angelegte Talismane (höchstens Config.talisman_slots)

var facing := Vector3(0, 0, 1)     # Blickrichtung auf dem Boden
var _dash_time := 0.0
var _dash_cd := 0.0
var _dash_dir := Vector3.ZERO
var _dash_juice := false           # 18.12. (Max, Video): eigener Dash mit Ausholen, Nachbildern, Speedlines, Rutschen
var _dash_age := 0.0               # s seit Dash-Beginn (für Stauchen/Strecken)
var _ghost_t := 0.0                # Takt der Nachbilder
var _skid_t := 0.0                 # > 0: rutscht nach dem Dash aus

var health := 0.0
var xp := 0
var level := 1
var hurt_flash := 0.0              # für die rote Anzeige am Bildschirmrand
var dead_timer := 0.0              # > 0 solange er tot ist
var protect_timer := 0.0           # > 0: unverwundbar (nach dem Wiedererscheinen)
var carry := {"wood": 0, "food": 0, "stone": 0}   # Inhalt der Trage
var goods := {}                    # 57. Chat: übrige Waren in der Trage (am Gebäude abgeholt), Gut -> Menge
var _gather_t := 0.0
var _full_warned := false
# --- Rüstung (Wunsch Max, 2.12.) – im Spielstand. 28. Chat: Talentbaum entfernt ---
var gear := {}                     # Ausrüstung: Platz ("waffe", "torso", "schuhe") -> true, wenn das Teil angelegt ist (gear_data.gd)
var bonus_hp := 0.0                # Bonus-Karte „Zähigkeit“, Herkunft
var bonus_wick := 0.0              # Bonus-Karte „Langer Docht“
# --- Runen (Wunsch Max, zehnter Chat) – siehe rune_data.gd, alles im Spielstand ---
var runes := {}                    # Runenbeutel: Rune -> Anzahl
var sockets := {}                  # Platz -> Array von {"id": Rune, "left": Belagerungen übrig (-1 = dauerhaft)}
var words := {}                    # Platz -> Runenwort (dann keine einzelnen Runen in diesem Teil)
var _rune_cache := {}
var _rune_dirty := true
var _rush_t := 0.0                 # Sturmschritt: nach einem Kill kurz schneller
var _stuck_t := 0.0                # Takt der Prüfung, ob er in einem Gebäude steckt
var _push_t := 0.0                 # s, die er laufen will (_check_pocket)
var _push_from := Vector3.ZERO
var _push_n := 0                   # Sekunden in Folge ohne Vorankommen


## Maximales Leben: Grundwert + Bonus-Karten + Rüstung + Runen.
func max_hp() -> float:
	return maxf(Config.player_max_health + bonus_hp + gear_hp() + rune_stat("hp"), 30.0)


func lantern_max() -> float:
	return Config.lantern_burn_time + bonus_wick + rune_stat("wick")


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
	get_tree().call_group("hud", "toast", "%s equipped: %s" % [GearData.DEFS[slot]["name"], GearData.effect_text(slot)])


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
		get_tree().call_group("hud", "toast", "Rune found: %s (from %s)" % [RuneData.name_of(id), source], 4.0)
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
		get_tree().call_group("hud", "toast", "The rune %s crumbles to dust." % RuneData.name_of(e["id"]))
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
	get_tree().call_group("hud", "toast", "Runeword “%s” forged: %s" % [RuneData.WORDS[wid]["name"],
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
		get_tree().call_group("hud", "toast", "Crumbled: rune %s" % ", ".join(broke), 5.0)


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
	if _from and "revealed_until" in _from:
		_from.revealed_until = _now() + Config.attacker_reveal   # 37. Chat (Max): Angreifer kurz sichtbar
	if is_dashing() or protect_timer > 0.0:
		return   # während des Dashs und kurz nach dem Wiedererscheinen unverwundbar
	if _now() < _invuln_until:
		return   # Letzter Wall
	amount *= 1.0 - torch_cover(global_position)   # Fackelträger
	if _shield > 0.0 and Time.get_ticks_msec() / 1000.0 < _shield_until:   # Schutzwall (zwölfter Chat)
		var a := minf(_shield, amount)
		_shield -= a
		amount -= a
		ShieldDome.hit(self)
		if _shield_thorns > 0.0 and _from and _from.has_method("take_damage") and _from.is_in_group("enemies"):
			_from.take_damage(a * _shield_thorns, self)
		if amount <= 0.0:
			_spawn_number(a, Color(0.55, 0.8, 1.0))
			return
	if has_talisman("haste"):
		amount *= 1.2
	var foe := Run.foe_kind(_from)   # 19.12. Ahnengruft: Last „Old Wound“, Schaden je Gegnerart
	if foe != "" and foe == Run.mask.get("foe", ""):
		amount *= 1.0 + Run.mask_bonus("foe_dmg")
	amount *= maxf(1.0 - rune_armor(), 0.25)   # Runen
	if _from and rune_stat("thorns") > 0.0 and _from.has_method("take_damage") and _from.is_in_group("enemies"):
		_from.take_damage(rune_stat("thorns"), self)   # Runen „Dorn“, „Aschenleib“
	if _from:
		DebugOverlay.watch("Last hit", "%s (%d)" % [_from.get_script().resource_path.get_file().get_basename(), int(amount)])
	if foe != "":
		Run.count("hurt", minf(amount, health), foe)
		Run.stats["last_foe"] = foe   # 20.12.: Töter der Maske (Rache)
	health -= amount
	if _now() < _guard_until and health < max_hp() * 0.2:   # Letzter Wall (20. Chat)
		health = max_hp() if _guard_full else maxf(health, 1.0)
		_guard_until = 0.0
		_invuln_until = _now() + Config.laststand_guard
		Lights.cold_flash(global_position, 2.5, Color(0.55, 0.75, 1.0), 2.0)
	hurt_flash = 0.35
	Sfx.play("hurt")
	get_tree().call_group("camera", "impact", clampf(amount / max_hp() * 3.0, 0.15, 0.6))   # 60. Chat: Wucht
	_spawn_number(amount, Color(1, 0.3, 0.25))
	if _from:
		var away := global_position - _from.global_position
		Blood.hit(get_parent(), global_position + Vector3(0, 1.1, 0), away, clampf(amount / max_hp() * 2.5, 0.1, 0.8))
		if health <= 0.0:
			Blood.burst(get_parent(), global_position + Vector3(0, 1.1, 0), away, 1.0)
	if health <= 0.0:
		_die()


# --- Segen (zwölfter Chat): Weckruf und Schutzwall wirken auch auf den Held ---
var _rally_until := 0.0
var _rally_dmg := 0.0
var _shield := 0.0
var _shield_until := 0.0
var _shield_thorns := 0.0
var _shield_max := 0.0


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
	_shield_max = _shield


## Lichtkuppel (18.12., Max): Schild + weiße Halbkugel um den Helden (shield_dome.gd).
func light_dome(amount: float, t: float, radius: float, reflect: bool) -> void:
	ally_shield(amount, t, 0.0)
	ShieldDome.on(self, radius, reflect)


func shield_left() -> float:
	return _shield if Time.get_ticks_msec() / 1000.0 < _shield_until else 0.0


func shield_max() -> float:
	return _shield_max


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
	Run.count("healed", minf(amount, max_hp() - health))   # 19.12. Ahnengruft
	health = minf(health + amount, max_hp())


func gain_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_for_next_level():
		xp -= xp_for_next_level()
		level += 1
		leveled_up.emit(level)   # gefeiert wird erst, wenn die Glut in der Leiste ankommt (hud)


## EP, die für die nächste Stufe nötig sind (lv: von dieser Stufe aus, 0 = jetzige).
## Glut (ember_stream.gd) ist beim Helden angekommen: die Leiste füllt sich, die Laterne bekommt Öl und lodert auf.
func gather_embers(amount: int) -> void:
	lantern.feed(amount)
	get_tree().call_group("hud", "xp_arrived", amount)


## Ein einzelnes Korn schlägt ein: Klang steigt, je dichter die Glut kommt.
var _ember_run := 0
var _ember_ms := 0
func ember_hit() -> void:
	var now := Time.get_ticks_msec()
	if now - _ember_ms > 900:
		_ember_run = 0
	_ember_ms = now
	_ember_run = mini(_ember_run + 1, 40)
	Sfx.play("pickup", -15.0, 0.02, 0.0, 0.7 + 0.02 * _ember_run)


func xp_for_next_level(lv := 0) -> int:
	return Config.xp_first_level + Config.xp_level_step * ((lv if lv > 0 else level) - 1)


func show_heal(amount: float) -> void:
	_spawn_number(amount, Color(0.4, 1, 0.5), "+")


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


func gain_talisman(id: String) -> void:
	if talismans.has(id):
		return
	talismans.append(id)
	Sfx.play("levelup", -4.0, 0.0)
	if equipped.size() < Config.talisman_slots:
		equipped.append(id)
		skill_bar.reset_cycle()
		get_tree().call_group("hud", "toast", "Equipped: " + TalismanData.name_of(id), 4.0)
	else:
		get_tree().call_group("hud", "toast", "Equip via “Bar” at the top left", 4.0)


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


## 45. Chat: steckt er in einem Hindernis (Anbau fertig gebaut, alter Spielstand), auf den nächsten freien Fleck.
## 20.12. (Max: klemmte nach dem Bauen zwischen zwei Gebäuden): der neue Fleck braucht 0,8 m Luft ringsum und liegt
## außerhalb der Ecke, in der er feststeckt (pocket = Felder, die er von hier aus erreicht).
func unstick(pocket := {}) -> void:
	var q := _body_query(BODY_R)
	var p := global_position + Vector3(0, 0.9, 0)
	q.transform = Transform3D(Basis(), p)
	var space := get_world_3d().direct_space_state
	if pocket.is_empty() and space.intersect_shape(q, 1).is_empty():
		return
	(q.shape as CylinderShape3D).radius = 0.8
	for r in range(2, 25):   # Ringe zu 0,5 m, je 16 Richtungen
		for i in 16:
			var a := TAU * i / 16.0
			var o := Vector3(sin(a), 0, cos(a)) * r * 0.5
			if pocket.has(Vector2i(roundi(o.x * 2.0), roundi(o.z * 2.0))):
				continue
			q.transform = Transform3D(Basis(), p + o)
			if space.intersect_shape(q, 1).is_empty():
				global_position = q.transform.origin - Vector3(0, 0.9, 0)
				return


## BODY_R = Kapsel aus player.tscn (0,4 m), knapp darunter, damit Anlehnen an eine Wand nicht zählt – mit 0,3 m hielt
## die Prüfung Spalte für frei, durch die der Held nicht passt, und übersah, dass er in einem Haus steckte (20.12.).
const BODY_R := 0.39


## Figur als Zylinder (0,1 … 1,7 m hoch, auch niedrige Zäune zählen).
func _body_query(radius: float) -> PhysicsShapeQueryParameters3D:
	var q := PhysicsShapeQueryParameters3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = 1.6
	q.shape = cyl
	q.collision_mask = collision_mask
	return q


## Drückt er eine Sekunde gegen etwas, ohne voranzukommen: Felder (0,5 m), die er von hier aus erreicht. Kommt er
## damit nicht 6 m weit, ist er eingeschlossen -> unstick(Felder). Sonst steht er nur an einer Wand.
func _check_pocket() -> void:
	var q := _body_query(BODY_R)
	var space := get_world_3d().direct_space_state
	var base := global_position + Vector3(0, 0.9, 0)
	var seen := {Vector2i.ZERO: true}
	var todo: Array[Vector2i] = [Vector2i.ZERO]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if seen.has(n):
				continue
			q.transform = Transform3D(Basis(), base + Vector3(n.x, 0, n.y) * 0.5)
			if not space.intersect_shape(q, 1).is_empty():
				continue
			if n.length_squared() >= 144:   # 6 m weit gekommen: frei
				return
			seen[n] = true
			todo.append(n)
	unstick(seen)


func _die() -> void:
	health = 0.0
	dead_timer = Config.respawn_delay
	Sfx.play("death", 0.0, 0.0)
	model.visible = false
	skill_bar.interrupt()
	Run.count("deaths")
	died.emit()


func _respawn() -> void:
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
	if rune_stat("regen") > 0.0 and health < max_hp():
		heal(rune_stat("regen") * delta)   # Runen
	if _rush_t > 0.0:
		_rush_t -= delta

	# Am Feuer: langsam heilen, Trage abladen (28. Chat: Tränke entfernt)
	var src := Lights.refill_source_at(global_position)
	if src != null:
		heal(Config.fire_heal_per_second * delta)
		unload()
	_dig = ""
	_gather(delta)
	if fig and _pray_at == null:   # 23.12.: Der Held schwingt Axt oder Hacke
		fig.work(_swing if _dig != "" else "", {"wood": "axt", "stone": "hacke"}.get(_dig, ""))
	if _pray_at:
		_praying(delta)

	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var move := Vector3.ZERO
	if input.length() > 0.05 and camera_rig:
		move = camera_rig.screen_to_ground(input)
		if move.length() > 1.0 or not Config.joystick_analog:
			move = move.normalized()
		facing = move.normalized()
	elif _walk_to != Vector3.INF and _dash_time <= 0.0:   # beim Holzmachen zur nächsten Stelle am Baum
		var way := _flat(_walk_to) - _flat(global_position)
		move = Vector3(way.x, 0, way.y).normalized() * minf(0.5, way.length() / (Config.player_speed * delta))
		facing = move.normalized()
	elif _pray_at:
		var d := _flat(_pray_at.global_position) - _flat(global_position)
		if d.length() > 0.1:
			facing = Vector3(d.x, 0, d.y).normalized()   # beim Beten zum Altar
	elif _dash_time <= 0.0 and not _mouse_aim:
		face_nearest_enemy()   # steht er still, schaut er zum nächsten Gegner
	if _mouse_aim and _dash_time <= 0.0 and _pray_at == null:
		var md := _mouse_dir()
		if md != Vector3.ZERO:
			facing = md   # 30. Chat: Figur schaut zum Mauszeiger, gelaufen wird mit WASD

	if Input.is_action_just_pressed("dash"):
		try_dash()

	if _dash_time > 0.0:
		_dash_time -= delta
		velocity = _dash_dir * Config.dash_speed
		if _dash_juice:
			_dash_step(delta)
	else:
		velocity = move * Config.player_speed * (1.0 + gear_bonus("speed") + rune_stat("speed") + (0.3 if _now() < _haste_until else 0.0)
				+ (rune_stat("rush") if _rush_t > 0.0 else 0.0))   # Lederstiefel, Runen
		if Config.road_hero:
			if _road_fort == null:
				_road_fort = get_tree().get_first_node_in_group("fortress")
			var rf: Node3D = _road_fort
			if rf and rf.paths:
				velocity *= rf.road_speed_at(global_position)   # 23. Chat: der Held läuft auf Wegen schneller
		if _skid_t > 0.0:   # ausrutschen: Rest-Schwung des Dashs klingt ab, Laufen übernimmt
			_skid_t -= delta
			var k := maxf(_skid_t, 0.0) / Config.dash_skid
			velocity = velocity * (1.0 - k) + _dash_dir * Config.dash_speed * 0.3 * k

	var mask := collision_mask
	if _walk_to != Vector3.INF and _walk_t > 0.3:
		collision_mask = 0
	move_and_slide()
	collision_mask = mask
	global_position.y = 0.0
	_stuck_t -= delta
	if _stuck_t <= 0.0:
		_stuck_t = 0.5
		unstick()
	# will er laufen, kommt aber 1 s lang keine 0,5 m voran (auch wenn er zittert): eingeschlossen? (20.12.)
	if move.length() > 0.3 and _dash_time <= 0.0:
		if _push_t == 0.0:
			_push_from = global_position
		_push_t += delta
		if _push_t > 1.0:
			_push_t = 0.0
			_push_n = _push_n + 1 if global_position.distance_to(_push_from) < 0.5 else 0
			if _push_n == 1:
				_check_pocket()
			elif _push_n >= 3 and respawn_point and not Lights.below:   # Notausgang (Max, 20.12.): 3 s fest -> ans Lagerfeuer
				_push_n = 0
				global_position = respawn_point.global_position + Vector3(0, 0, 2.5)
				get_tree().call_group("hud", "toast", "Stuck – back at the fire", 3.0)
	else:
		_push_t = 0.0
		_push_n = 0
	# Schritte (21. Chat)
	var spd := Vector2(velocity.x, velocity.z).length()
	if spd > 0.8 and _dash_time <= 0.0 and fig and fig.foot_down():   # 54. Chat: Klang beim Aufsetzen des Fußes
		Sfx.play("step", 0.0, 0.15)

	# Figur in Blickrichtung drehen
	if _dig != "" and _walk_to == Vector3.INF:
		facing = Vector3(_dig_at.x - global_position.x, 0, _dig_at.z - global_position.z).normalized()
	var target_angle := atan2(facing.x, facing.z)
	model.rotation.y = lerp_angle(model.rotation.y, target_angle, 1.0 - exp(-40.0 * delta))
	model.scale = model.scale.lerp(_dash_shape(), 0.5)
	_fig_step(spd)

	DebugOverlay.watch("Pos", "%.1f / %.1f" % [global_position.x, global_position.z])
	DebugOverlay.watch("Level", "%d (XP %d/%d)" % [level, xp, xp_for_next_level()])


## 30. Chat (Max): Am PC schaut der Held zum Mauszeiger – an, sobald sich die Maus bewegt (am Handy nie).
var _mouse_aim := false


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not _mouse_aim and not UiStyle.is_phone():
		_mouse_aim = true


## Richtung vom Helden zur Stelle unter dem Mauszeiger (am Boden), ZERO wenn die Maus auf ihm steht.
func _mouse_dir() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector3.ZERO
	var mp := get_viewport().get_mouse_position()
	for c in get_tree().get_nodes_in_group("touch_blockers"):
		if c.is_visible_in_tree() and c.get_global_rect().has_point(mp):
			return Vector3.ZERO   # über Knöpfen (Skill-Leiste, Menüs): Blick bleibt, wie er ist
	var o := cam.project_ray_origin(mp)
	var d := cam.project_ray_normal(mp)
	if absf(d.y) < 0.001:
		return Vector3.ZERO
	var to := o + d * (-o.y / d.y) - global_position
	to.y = 0.0
	return to.normalized() if to.length() > 0.4 else Vector3.ZERO


func _fig_step(spd: float) -> void:
	if fig == null:
		for n in ["Body", "Head", "Nose"]:
			model.get_node(n).visible = false
		fig = Figur.make(model)
		fig.art.struck.connect(_struck)
		for mi: MeshInstance3D in fig.root.find_children("*", "MeshInstance3D", true, false):
			if not mi.material_override is ShaderMaterial:   # sein Körper hat eigenes Randlicht (waechter.gdshader)
				mi.material_overlay = Lights.rim_material()   # 39. Chat: Randlicht (lesbarer)
		var glow: MeshInstance3D = lantern.get("_glow")
		if glow:
			glow.get_parent().remove_child(glow)
			fig.hang_lantern(glow)
	fig.update(spd)


## Der Stab trifft (22.12.): Sprungschlag bricht den Boden auf, der Wirbel fegt Asche weg.
func _struck(move: String) -> void:
	if move == "slam":
		if camera_rig:
			camera_rig.impact(0.45)
	elif move == "spin":
		ImpactFx.dust(get_parent(), global_position, facing)


## Von skill_bar.gd, sobald ein Feld zu laden beginnt: die Skill-Animation holt aus, ihr Treffmoment fällt aufs Ende.
func anim_windup(id: String, time: float) -> void:
	if fig:
		fig.art.windup(id, time)


## Reichweiten-Form „Kreis um dich“ bei Fernkampf (56. Chat): die Figur springt hoch und landet wieder.
func hop() -> void:
	var tw := model.create_tween()
	tw.tween_property(model, "position:y", 1.1, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(model, "position:y", 0.0, 0.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


## Form „Ansturm“ (16.12.): dist m nach vorn stürmen, mit der Dash-Bewegung. Gibt zurück, wie lange es dauert.
func charge(dir: Vector3, dist: float) -> float:
	if _dash_time > 0.0 or dist <= 0.05:
		return 0.0
	facing = dir
	_dash_dir = dir
	_dash_time = dist / Config.dash_speed
	return _dash_time


func try_dash() -> void:
	if _dash_cd > 0.0 or _dash_time > 0.0:
		return
	_dash_dir = facing
	var inp := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if _mouse_aim and inp.length() > 0.05 and camera_rig:
		_dash_dir = camera_rig.screen_to_ground(inp).normalized()   # mit Maus-Blick: Dash in Laufrichtung
	skill_bar.interrupt()   # Dash unterbricht den aktuellen Cast
	if fig:
		fig.art.stop()
	facing = _dash_dir
	_dash_time = Config.dash_duration
	_dash_cd = Config.dash_cooldown
	_dash_juice = true
	_dash_age = 0.0
	_ghost_t = 0.0
	_skid_t = 0.0
	model.scale = Vector3(1.25, 0.72, 1.25)   # Ausholen: kurz stauchen
	ImpactFx.dust(get_parent(), global_position, -_dash_dir)
	ImpactFx.streaks(get_parent(), self, _dash_dir)
	if camera_rig:
		camera_rig.kick()
	Sfx.play("swing", -4.0, 0.2, 0.06)
	dashed.emit()


## 18.12. (Max, Video „Make dashes juicy“): Nachbilder während des Dashs, am Ende Staub und Ausrutschen.
func _dash_step(delta: float) -> void:
	_dash_age += delta
	_ghost_t -= delta
	if _ghost_t <= 0.0 and fig:
		_ghost_t = Config.dash_duration / 3.0
		ImpactFx.ghost(get_parent(), fig.body)
	if _dash_time <= 0.0:
		_dash_juice = false
		_skid_t = Config.dash_skid
		model.scale = Vector3(1.2, 0.8, 0.9)   # Aufsetzen: stauchen
		ImpactFx.dust(get_parent(), global_position + _dash_dir * 0.4, _dash_dir)
		if camera_rig:
			camera_rig.impact(0.3)


## Form der Figur: Ausholen (gestaucht) → Dash (lang gestreckt nach vorn) → Rutschen (leicht gestaucht) → normal.
func _dash_shape() -> Vector3:
	if _dash_juice:
		return Vector3(1.2, 0.78, 1.2) if _dash_age < 0.04 else Vector3(0.82, 0.9, 1.4)
	if _skid_t > 0.0:
		return Vector3(1.12, 0.88, 0.95)
	return Vector3(1, 0.8, 1) if _dash_time > 0.0 else Vector3.ONE   # Nachsetzen/Ansturm: flacher


## Dreht den Hüter zum nächsten Gegner, falls einer in Kampfreichweite ist.
func face_nearest_enemy() -> void:
	var e: Node3D = combat.nearest_enemy(Config.combat_range)
	if e:
		var to := e.global_position - global_position
		to.y = 0
		if to.length() > 0.1:
			facing = to.normalized()


func carry_total() -> int:
	var n: int = carry["wood"] + carry["food"] + carry["stone"]
	for g in goods:
		n += goods_units(g, goods[g])
	return n


## Träger (18.12.; 19.12. Max: erst wenn die Trage voll ist, dann der ganze Schwung): Was ein Träger jetzt abnimmt –
## Holz, Essen, Stein, soweit im Lager Platz ist. Leer = noch nicht voll bzw. nichts abzugeben.
func porter_load() -> Array:
	if carry_total() < Config.carry_capacity:
		return []
	var fort := get_tree().get_first_node_in_group("fortress")
	var out := []
	for k in ["wood", "food", "stone"]:
		var room: float = {"wood": fort.wood_cap() - fort.wood, "food": fort.food_cap() - fort.food,
				"stone": fort.stone_cap() - fort.stone}[k]
		if carry[k] > 0 and room >= carry[k]:
			out.append(k)
	return out


func hand_over(kind: String) -> int:
	var n: int = carry[kind]
	carry[kind] = 0
	var fort := get_tree().get_first_node_in_group("fortress")
	if fort:
		fort.pleas.hero_brought(kind, n)   # 19.12.: auch was ein Träger abnimmt, zählt für einen Botengang
	return n


## Platz, den Waren in der Trage brauchen: Pfeile zählen im Bündel zu 10, Asche und Schwarzglas (Beute) gar nicht, alles andere je Stück.
static func goods_units(g: String, n: int) -> int:
	return ceili(n / 10.0) if g == "pfeile" else 0 if g in ["asche", "schwarzglas"] else n


## Sammeln nur auf Knopfdruck (Wunsch Max, 17. Chat – vorher automatisch beim Stehenbleiben, das störte den Kampf):
## Steht der Held neben einer Pilzstelle, einem Baum oder Felsen, erscheint der Knopf „Holz hacken“ usw. (Taste C).
## Danach sammelt er weiter, bis er sich bewegt, die Trage voll ist oder nichts mehr in Reichweite ist.
## Solange die Leiste kämpft, ruht das Sammeln weiterhin (16. Chat).
var _gather_key := ""
var gather_on := false


## Was liegt in Reichweite? "" = nichts, sonst "drop"/"build" (Baustelle: Material abladen bzw. mitbauen), "wood",
## "food" oder "stone".
func gather_kind() -> String:
	var site := _build_target()
	if site != null:
		return "drop" if _site_gift(site) > 0 else "build"
	var t := _gather_target()
	if t[0] != null:
		return "stone" if t[0].is_in_group("rocks") else t[0].kind
	_ort = _find_ort()
	if _ort != null:
		return "ort"
	return "wood" if t[1] >= 0 else ""


var _ort: Ort = null

func ort_label() -> String:
	return _ort.label if is_instance_valid(_ort) else ""


## Stelle zum Niederknien in Reichweite (Schrein, Treppe, Riss …) oder null.
func _find_ort() -> Ort:
	var best: Ort = null
	if _pray_at == null:
		for s: Ort in get_tree().get_nodes_in_group("shrines"):
			if s.global_position.distance_to(global_position) < s.reach and (best == null or s.reach < best.reach) and s.ready_now():
				best = s
	return best


## Knopf „Sammeln“ gedrückt: an/aus.
func toggle_gather() -> void:
	if gather_on:
		gather_on = false
		_ring().hide_ring()
		return
	var site := _build_target()
	if site != null:
		_unload_at_site(site)
		gather_on = site.has_site_work()
	elif gather_kind() == "ort":
		pray(_ort)
	elif gather_kind() != "":
		gather_on = true
		_full_warned = false


## 55. Chat (Max): Der Held packt an Baustellen mit an – die Baustelle, an der er steht und bauen oder Material aus
## der Trage abladen kann (oder null).
func _build_target() -> Node3D:
	var fort := get_tree().get_first_node_in_group("fortress")
	if fort == null:
		return null
	var p: Vector3 = global_position - fort.global_position
	for b in fort.construction.sites():
		var a: Array = b.rect()
		if (b.has_site_work() or _site_gift(b) > 0) and p.x > a[0] - 1.5 and p.x < a[2] + 1.5 \
				and p.z > a[1] - 1.5 and p.z < a[3] + 1.5:
			return b
	return null


const SITE_GOODS := {"holz": "wood", "stein": "stone"}   # Baumaterial, das in der Trage wie gesammelt liegt


## Was aus der Trage auf diese Baustelle passt: Gut -> Menge (16.12., Max: alle Waren, z. B. auch Bretter).
func _site_loads(b: Node3D) -> Dictionary:
	var out := {}
	for g in b.build_cost():
		var have: int = carry[SITE_GOODS[g]] if SITE_GOODS.has(g) else goods.get(g, 0)
		var n := mini(have, floori(b.site_missing(g)))
		if n > 0:
			out[g] = n
	return out


func _site_gift(b: Node3D) -> int:
	return _site_loads(b).values().reduce(func(a, n): return a + n, 0)


## Material aus der Trage auf die Baustelle legen (Knopf „Mitbauen“): sie wird schneller fertig.
func _unload_at_site(b: Node3D) -> void:
	var loads := _site_loads(b)
	if loads.is_empty():
		return
	var parts := []
	for g in loads:
		if SITE_GOODS.has(g):
			carry[SITE_GOODS[g]] -= loads[g]
		else:
			goods[g] -= loads[g]
			if goods[g] <= 0:
				goods.erase(g)
		b.input[g] = b.input.get(g, 0.0) + loads[g]
		parts.append("%d %s" % [loads[g], Goods.name_of(g)])
	b.update_label()
	Sfx.play("pickup", -4.0)
	get_tree().call_group("hud", "toast", "Delivered to the site: " + ", ".join(parts))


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
		if _dig_tree >= 0 and forest.has_wood(_dig_tree) and not forest.is_stump(_dig_tree):
			tree = _dig_tree          # angefangen: dabei bleiben, auch wenn ein anderer näher steht
		else:
			tree = forest.nearest(global_position, Config.gather_range)
	return [node, tree]


var _dig := ""                     # was der Held gerade abbaut (wood, stone)
var _dig_at := Vector3.ZERO
var _dig_tree := -1
var _swing := ""                   # Bewegung dazu ("" = geht oder wartet, Werkzeug in der Hand)
var _walk_to := Vector3.INF        # Platz am Baum, zu dem er gerade geht (forest.work_at)
var _walk_best := INF              # so nah war er schon dran …
var _walk_t := 0.0                 # … und seit so vielen s kommt er nicht näher (dann drängt er sich zwischen den Bäumen durch)


func _gather(delta: float) -> void:
	if gather_on and (Input.get_vector("move_left", "move_right", "move_up", "move_down").length() > 0.05 or _dash_time > 0.0
			or (velocity.length() >= 0.1 and _walk_to == Vector3.INF and _dig_tree < 0)):
		gather_on = false              # losgelaufen: Sammeln vorbei (neu bestätigen)
	_walk_to = Vector3.INF
	if not gather_on:
		_gather_key = ""
		_dig_tree = -1
		_ring().hide_ring()
		return
	var site := _build_target()
	if site != null:
		_gather_key = ""
		if skill_bar.running and not skill_bar.waiting and (not skill_bar.always or combat.enemy_near()):
			_ring().hide_ring()          # wie beim Sammeln: solange die Leiste kämpft, ruht das Bauen
			return
		var fort := get_tree().get_first_node_in_group("fortress")
		fort.construction.site_work(site, delta * Config.hero_build_rate)
		_ring().show_at(site.global_position, site.site_fraction(), Color(1, 0.8, 0.45), 2.5)
		if site.built:
			gather_on = false
			_ring().hide_ring()
		return
	var t := _gather_target()
	var node: Node3D = t[0]
	var tree: int = t[1]
	var forest := get_tree().get_first_node_in_group("forest")
	var key := str(node.get_instance_id()) if node else ("tree%d" % tree if tree >= 0 else "")
	_dig_tree = tree
	if key != _gather_key:
		_gather_key = key
		_gather_t = 0.0
	if key == "":
		gather_on = false
		_ring().hide_ring()
		return
	if carry_total() >= Config.carry_capacity:
		_ring().hide_ring()
		var fort0 := get_tree().get_first_node_in_group("fortress")
		if fort0 and fort0.transport.porters_on() > 0 and not porter_load().is_empty():
			return   # 18.12.: ein Träger kommt gleich und nimmt es ab – weitersammeln
		gather_on = false
		get_tree().call_group("hud", "toast", "Hands full (%d)" % Config.carry_capacity)
		return
	if skill_bar.running and not skill_bar.waiting and (not skill_bar.always or combat.enemy_near()):
		# 16. Chat (Max): nicht gleichzeitig schießen und sammeln – solange die Leiste kämpft, ruht das Sammeln
		# (der Fortschritt bleibt erhalten und läuft weiter, sobald kein Gegner mehr in Reichweite ist)
		_ring().hide_ring()
		return
	var kind: String = ("stone" if node.is_in_group("rocks") else node.kind) if node else "wood"
	var fort := get_tree().get_first_node_in_group("fortress")
	var need: float = Config.gather_seconds * (fort.crafting.tool_factor(kind) if fort else 1.0)   # Werkzeuge
	if tree >= 0:
		_chop_tree(forest, tree, need, delta)
		return
	_gather_t += delta
	# Ladekreis um das, was gerade abgebaut wird
	if kind != "food":
		_dig = kind
		_dig_at = node.global_position
		_swing = "TreeChopping"
	_ring().show_at(node.global_position, _gather_t / need, GATHER_COLOR[kind], (node.radius + 0.5) if kind == "stone" else 1.0)
	if _gather_t >= need:
		_gather_t = 0.0
		if node.take_one():
			_gathered(kind, 1)
			if kind == "food":
				Sfx.play("pickup", -6.0)   # Stein: Spitzhacke kommt aus rock_node (21. Chat)


const GATHER_COLOR := {"wood": Color(1, 0.75, 0.45), "food": Color(0.5, 1, 0.85), "stone": Color(0.8, 0.8, 0.9)}
func _gathered(kind: String, n: int) -> void:
	carry[kind] += n
	Run.count("gathered", n)
	var num := Label3D.new()
	num.set_script(preload("res://scripts/damage_number.gd"))
	num.setup(n, GATHER_COLOR[kind])
	num.text = "+%d %s" % [n, {"wood": "Wood", "food": "Food", "stone": "Stone"}[kind]]
	get_parent().add_child(num)
	num.global_position = global_position + Vector3(0, 2.4, 0)


## Holz machen (23.12.): Er geht von selbst zu der Stelle, an der der Baum gerade ist, und haut zu. Gearbeitet wird mit jedem
## Hieb, der trifft; wie weit der Baum ist, merkt sich der Wald (forest.hit).
func _chop_tree(forest: Node3D, tree: int, need: float, delta: float) -> void:
	var w: Array = forest.work_at(tree, self)
	var far := _flat(w[0]).distance_to(_flat(global_position))
	var working := _swing.begins_with("Hieb")
	_dig = "wood"
	_dig_at = w[1]
	_swing = w[2]
	if far < _walk_best - 0.05 or far > _walk_best + 0.5:
		_walk_best = far
		_walk_t = 0.0
	if far > (0.4 if working else 0.12) and _walk_t < 2.5:
		_walk_t += delta
		_walk_to = w[0]
		_swing = ""
	_ring().hide_ring()   # wie weit er ist, sieht man am Baum selbst
	if _swing == "":
		return
	_gather_t += delta / need
	if fig and fig.tool_hit():
		var got: int = forest.hit(tree, self, _gather_t, Config.carry_capacity - carry_total())
		_gather_t = 0.0
		if got > 0:
			_gathered("wood", got)


var _gather_ring: Node3D = null

# --- Beten am Holzaltar (18.12., Max) ------------------------------------------------------------------------------
var _pray_at: Node3D = null        # Altar, an dem der Held gerade kniet
var _pray_t := 0.0
var _pray_hp := 0.0                # Leben beim Hinknien (Ort: ein Treffer bricht ab)


## Knopf im Gebäude-Menü: knien, der Wahnsinn sinkt gleichmäßig über Config.pray_seconds (Max: smooth).
## Weglaufen bricht ab – was bis dahin gesunken ist, bleibt, das Gebet des Tages ist aber verbraucht.
## 24.12.: an einem Ort (Schrein, Treppe, Riss …) geschieht danach, was der Ort vorgibt.
func pray(altar: Node3D) -> void:
	if altar is Ort and altar.seconds <= 0.0:
		altar.done.call(self)
		return
	_pray_at = altar
	_pray_t = 0.0
	_pray_hp = health
	if altar is Ort:
		altar.begun.call()
	else:
		altar.prayed_day = get_tree().get_first_node_in_group("fortress").day
	if fig:
		fig.work("Fixing_Kneeling")
	Sfx.play("choir", -8.0)


func _praying(delta: float) -> void:
	var ort := _pray_at as Ort
	if Input.get_vector("move_left", "move_right", "move_up", "move_down").length() > 0.05 or not is_instance_valid(_pray_at) \
			or (ort and health < _pray_hp):
		_end_prayer()
		if ort:
			ort.stopped.call()
		get_tree().call_group("hud", "toast", "Interrupted")
		return
	var calm: float = 0.0 if ort else Config.altar_madness[clampi(_pray_at.level, 1, 3) - 1]
	var secs := ort.seconds if ort else Config.pray_seconds
	var dt := minf(delta, secs - _pray_t)
	_pray_t += dt
	madness.add(-calm * dt / secs)
	_ring().show_at(_pray_at.global_position, _pray_t / secs, Color(1.0, 0.5, 0.2) if ort else Color(0.75, 0.55, 1.0), 2.5)
	if _pray_t < secs:
		return
	Sfx.play("bell", -6.0)
	if ort:
		_end_prayer()
		ort.done.call(self)
		return
	get_tree().call_group("hud", "toast", "Your mind clears – madness −%d" % int(calm))
	_end_prayer()


## Heimweg-Schrein: der Held (samt Trage) und die Träger, die ihm folgen, stehen am Lagerfeuer.
func go_home() -> void:
	var fire := respawn_point.global_position + Vector3(0, 0, 2.5)
	for r in get_tree().get_nodes_in_group("residents"):
		if r.haul.porter and r.global_position.distance_to(global_position) < 20.0:
			r._path.clear()
			r.global_position = fire + Vector3(randf_range(-2.0, 2.0), 0, randf_range(0.5, 2.0))
	global_position = fire
	velocity = Vector3.ZERO
	ImpactFx.dust(get_parent(), fire, Vector3.UP)
	get_tree().call_group("hud", "toast", "The embers carried you home")


func _end_prayer() -> void:
	_pray_at = null
	_ring().hide_ring()
	if fig:
		fig.work("")


func _ring() -> Node3D:
	if _gather_ring == null:
		_gather_ring = MeshInstance3D.new()
		_gather_ring.set_script(preload("res://scripts/gather_ring.gd"))
		get_parent().add_child(_gather_ring)
	return _gather_ring


## Am Feuer (und per Knopf im Vorratslager): Trage in die Festung abladen.
func unload() -> void:
	if carry_total() == 0 and goods.is_empty():
		return
	var fort := get_tree().get_first_node_in_group("fortress")
	if fort == null:
		return
	var gave: Dictionary = fort.deposit(carry)
	for k in gave:
		fort.pleas.hero_brought(k, gave[k])   # 19.12.: Botengang für einen Bewohner
	var parts := []
	if gave["wood"] > 0:
		parts.append("+%d wood" % gave["wood"])
	if gave["food"] > 0:
		parts.append("+%d food" % gave["food"])
	if gave["stone"] > 0:
		parts.append("+%d stone" % gave["stone"])
	for g in goods.keys():   # 57. Chat: am Gebäude abgeholte Waren
		var n := mini(goods[g], int(fort.transport.room_for(g)))
		if n > 0:
			fort.add_good(g, n)
			goods[g] -= n
			parts.append("+%d %s" % [n, Goods.name_of(g)])
		if goods[g] <= 0:
			goods.erase(g)
	if not parts.is_empty():
		get_tree().call_group("hud", "toast", "Unloaded: " + ", ".join(parts))
	elif carry_total() > 0 and not _full_warned:
		_full_warned = true
		get_tree().call_group("hud", "toast", "Storage full – build a Storehouse!")


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
