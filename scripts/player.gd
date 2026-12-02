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
var madness: Node                  # Wahnsinn (v0.3), siehe madness.gd
var talismans: Array[String] = []  # gefundene Talismane
var equipped: Array[String] = []   # angelegte Talismane (höchstens Config.talisman_slots)

var facing := Vector3(0, 0, 1)     # Blickrichtung auf dem Boden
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
var on_tower: Node3D = null        # Wachturm, auf dem er gerade steht (oder null)
# --- Talentbaum und Rüstung (Wunsch Max, 2.12.) – alles im Spielstand ---
var talent_points := 0             # noch nicht verteilte Talentpunkte (1 je Heldenstufe)
var talents := {}                  # Talent -> Rang (siehe talent_data.gd)
var gear := {}                     # Ausrüstung: Platz ("kopf", "torso" …) -> true, wenn das Teil angelegt ist (gear_data.gd)
var bonus_hp := 0.0                # Bonus-Karte „Zähigkeit“ (+), Ereignisse (−)
var bonus_wick := 0.0              # Bonus-Karte „Langer Docht“
var bonus_potions := 0             # Bonus-Karte „Feldflasche“


func talent(id: String) -> int:
	return int(talents.get(id, 0))


## Maximales Leben: Grundwert + Bonus-Karten/Ereignisse + Talent „Lebenskraft“ + Rüstung.
func max_hp() -> float:
	return maxf(Config.player_max_health + bonus_hp + talent("leben") * Config.talent_hp + gear_hp(), 30.0)


func lantern_max() -> float:
	return Config.lantern_burn_time + bonus_wick + talent("docht") * Config.talent_wick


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
	health += max_hp() - before
	get_tree().call_group("hud", "toast", "%s angelegt: %s" % [GearData.DEFS[slot]["name"], GearData.effect_text(slot)])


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
	if has_talisman("haste"):
		amount *= 1.2
	amount *= maxf(1.0 - Config.talent_armor * talent("haut"), 0.2)   # Talent „Dicke Haut“
	if _from:
		DebugOverlay.watch("Letzter Treffer", "%s (%d)" % [_from.get_script().resource_path.get_file().get_basename(), int(amount)])
	health -= amount
	hurt_flash = 0.35
	Sfx.play("hurt")
	_spawn_number(amount, Color(1, 0.3, 0.25))
	if health <= 0.0:
		_die()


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
	if not is_alive() or potions <= 0 or health >= max_hp():
		return
	potions -= 1
	var h: float = Config.potion_heal * (1.0 + Config.talent_potion * talent("trank"))   # Talent „Heilkunde“
	heal(h)
	Sfx.play("pickup", 0.0, 0.0)
	_spawn_number(h, Color(0.4, 1, 0.5), "+")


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

	# Am Feuer: langsam heilen, Tränke auffüllen, Trage abladen
	var src := Lights.refill_source_at(global_position)
	if src != null:
		heal(Config.fire_heal_per_second * delta)
		if Config.potions_refill_at_fire:
			_refill_potions()
		if not src.is_in_group("beacon"):
			_unload()   # am Leuchtfeuer nicht – dort kann man nur einen Haufen machen (Knopf „Abladen“)
	if Config.potions_enabled and Input.is_action_just_pressed("potion"):
		drink_potion()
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
	elif _dash_time <= 0.0:
		face_nearest_enemy()   # steht er still, schaut er zum nächsten Gegner

	if Input.is_action_just_pressed("dash"):
		try_dash()

	if _dash_time > 0.0:
		_dash_time -= delta
		velocity = _dash_dir * Config.dash_speed
	else:
		velocity = move * Config.player_speed * (1.0 + gear_bonus("speed"))   # Lederstiefel

	move_and_slide()
	global_position.y = 0.0

	# Figur in Blickrichtung drehen
	var target_angle := atan2(facing.x, facing.z)
	model.rotation.y = lerp_angle(model.rotation.y, target_angle, 1.0 - exp(-40.0 * delta))
	# kleiner Effekt: beim Dash flacher/länger
	var s := 1.0 if _dash_time <= 0.0 else 0.8
	model.scale = model.scale.lerp(Vector3(1, s, 1), 0.4)

	DebugOverlay.watch("Pos", "%.1f / %.1f" % [global_position.x, global_position.z])
	DebugOverlay.watch("Stufe", "%d (EP %d/%d)" % [level, xp, xp_for_next_level()])


## Auf dem Turm: steht oben fest, dreht sich zum nächsten Gegner.
func _tower_step(delta: float) -> void:
	velocity = Vector3.ZERO
	global_position = on_tower.top_position()
	face_nearest_enemy()
	var target_angle := atan2(facing.x, facing.z)
	model.rotation.y = lerp_angle(model.rotation.y, target_angle, 1.0 - exp(-40.0 * delta))


func try_dash() -> void:
	if on_tower:
		return   # auf dem Turm kein Dash
	if _dash_cd > 0.0 or _dash_time > 0.0:
		return
	_dash_dir = facing
	skill_bar.interrupt()   # Dash unterbricht den aktuellen Cast
	_dash_time = Config.dash_duration
	_dash_cd = Config.dash_cooldown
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


## Bleibt der Hüter neben einer Pilzstelle oder einem Baum stehen, sammelt bzw. hackt er automatisch.
## Im Laufen nicht – sonst würde er beim Durchqueren des Waldes ständig nebenbei hacken.
var _gather_key := ""

func _gather(delta: float) -> void:
	var node: Node3D = null
	var tree := -1
	var forest := get_tree().get_first_node_in_group("forest")
	if velocity.length() < 0.1:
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
	var key := str(node.get_instance_id()) if node else ("tree%d" % tree if tree >= 0 else "")
	if key != _gather_key:
		_gather_key = key
		_gather_t = 0.0
	if key == "":
		_full_warned = false
		_ring().hide_ring()
		return
	if carry_total() >= Config.carry_capacity:
		_ring().hide_ring()
		if not _full_warned:
			_full_warned = true
			get_tree().call_group("hud", "toast", "Trage voll (%d)" % Config.carry_capacity)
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
			Sfx.play("pickup" if kind == "food" else "hit", -6.0)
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
