## Führt die Angriffe des Hüters aus und wendet Modifikatoren an.
## Hängt als Kind am Hüter ("Combat").
##
## v0.3: Zustände & Kombos, Abzweigungen, Talismane, Wahnsinn und dunkle Skills.
## Jeder Angriff trägt einen "ctx" (Kontext) mit sich: welcher Skill, Heilung (Labung), Brand (Zündschnur) …
## Der Pfeil gibt ihn beim Aufprall an hit() zurück.
extends Node

const AshStormScript := preload("res://scripts/skills/ash_storm.gd")
const SeedScript := preload("res://scripts/skills/ember_seed.gd")
const DawnScript := preload("res://scripts/skills/dawn_light.gd")
const SpawnerScript := preload("res://scripts/enemy_spawner.gd")

@onready var player: Node3D = get_parent()
var _trail := []                   # Form „Spur“: [Zeit, Wabenmitte] der zuletzt betretenen Waben
var last_target: Node3D = null     # zuletzt getroffener Gegner (Kette: Vorstoß, Fernwelle)


## Alle lebenden Gegner (alles in der Gruppe "enemies").
func enemies() -> Array:
	var out := []
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.is_alive():
			out.append(e)
	return out


## Nächster Gegner in Reichweite, zu dem freie Sicht besteht.
func nearest_enemy(max_range: float) -> Node3D:
	var list := nearest_enemies(max_range, 1)
	return list[0] if not list.is_empty() else null


## Die n nächsten Gegner in Reichweite mit freier Sicht.
func nearest_enemies(max_range: float, n: int) -> Array:
	var candidates := []
	var now := Time.get_ticks_msec() / 1000.0
	for e in enemies():
		var d := _flat_dist(e.global_position, player.global_position)
		# nur, was man sieht (nur nach vorn) – 39. Chat (Max): wer den Helden getroffen hat, zählt auch (enemy_sight)
		if d <= max_range and (Lights.hero_can_see(e.global_position, player) or e.revealed_until > now):
			candidates.append([d, e])
	candidates.sort_custom(func(a, b): return a[0] < b[0])
	var out := []
	for c in candidates:
		if out.size() >= n:
			break
		if has_line_of_sight(c[1]):
			out.append(c[1])
	return out


## Freie Sicht vom Hüter zum Gegner? (Welt und Tor blockieren, Gegner nicht)
func has_line_of_sight(e: Node3D) -> bool:
	var space := player.get_world_3d().direct_space_state
	var from: Vector3 = player.global_position + Vector3(0, 1.0, 0)
	var to: Vector3 = e.global_position + Vector3(0, 1.0, 0)
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 16)
	q.exclude = [player.get_rid()]
	return space.intersect_ray(q).is_empty()


## Reichweite eines Angriffs (m) – erst wenn ein Gegner so nah ist, lädt das Feld. Kommt nur aus der Karte (20.12., Max:
## kein Skill hat eine eigene Reichweite, auch die Grundform ist eine Karte).
func skill_range(id: String) -> float:
	var f := form(id)
	var H := Hex.height()
	var combo: Combo = player.skill_bar.combo
	if combo and combo.id() == id:
		return combo.reach()
	match f:
		"trail": return H * 2.5 + 0.5
		"chain": return Config.bow_range
		"far": return Config.form_far_range
	var reach := 0
	for c in FormPatterns.CELLS[f][form_level(id) - 1]:
		reach = maxi(reach, _hex_steps(c[0], c[1]))
	return reach * H + 0.5


func in_range(id: String) -> bool:
	return nearest_enemy(skill_range(id)) != null


## Hat irgendein Angriff der Leiste einen Gegner in Reichweite (+ Config.bar_range_margin)?
func bar_in_range() -> bool:
	var best := 0.0
	for id in player.skill_bar.slots:
		if SkillData.is_attack(id):
			best = maxf(best, skill_range(id))
	return best > 0.0 and nearest_enemy(best + Config.bar_range_margin) != null


## Bewegt dieser Angriff den Helden selbst (Ansturm, Enterhaken)?
func moves_hero(id: String) -> bool:
	return form(id) == "charge" or (id == "hook" and _br("hook", "a"))


## Träfe der Angriff gerade jemanden?
func reaches(id: String) -> bool:
	var area := form_area(id)
	return not _in_cells(area["cells"], area["tiers"], false).is_empty()


func enemy_near() -> bool:
	return nearest_enemy(Config.combat_range) != null


func _lvl(id: String) -> int:
	return player.skill_bar.level_of(id)


func _br(id: String, b: String) -> bool:
	return player.skill_bar.has_branch(id, b)


func _tal(id: String) -> bool:
	return player.has_talisman(id)


## Einen Angriff ausführen. mods = vorgemerkte Modifikatoren, mult = zusätzlicher Faktor (Spiegel),
## extra = zusätzliche Wiederholungen (Glockenseil).
## combo: dieser Schlag ist die Combo – er trifft deren Waben mit deren Bild (skills/combo.gd), Wiederholungen schlagen normal.
func perform(id: String, mods: Array, mult := 1.0, extra := 0, combo: Combo = null) -> void:
	var echoes := mods.count("echo") * (2 if _br("echo", "b") else 1)
	var repeats := 1 + echoes + extra
	# Schaden wächst mit der Stufe des Angriffs
	var dmg_mult := mult * Config.attack_damage * (1.0 + Config.skill_damage_per_level * (_lvl(id) - 1))
	var mad := 0.0   # 16.12. (Max): Wahnsinn ändert sich erst, wenn der Angriff etwas trifft (siehe hit)
	for i in mods.count("sacrifice"):
		dmg_mult *= Config.sacrifice_multiplier + Config.sacrifice_per_level * (_lvl("sacrifice") - 1)
		if _br("sacrifice", "a"):
			player.take_damage(6.0, null, true)
		elif _br("sacrifice", "b"):
			player.madness.add(5.0)
		else:
			player.lantern.drain(Config.sacrifice_lantern_cost)
	for i in mods.count("pact"):
		var strength := 1.0 + 0.1 * (_lvl("pact") - 1)
		if _br("pact", "a"):
			strength *= 2.0
		elif _br("pact", "b"):
			strength *= 0.5
		dmg_mult *= 1.0 + (100.0 - player.madness.value) / 50.0 * strength   # klarer Geist: stärker
		if not _br("pact", "b"):
			mad += Config.pact_madness * (2.0 if _br("pact", "a") else 1.0)
	dmg_mult *= 1.0 + Config.oath_next * mods.count("oath")
	if mods.has("haste"):
		dmg_mult *= Config.haste_damage   # 16.12. (Max: „viel zu stark“): Angriff mit Hast macht weniger Schaden
	dmg_mult *= 1.0 + player.skill_bar.round_bonus
	dmg_mult *= 1.0 + player.rally_bonus()   # Weckruf
	dmg_mult *= 1.0 + player.madness.damage_bonus()
	if player.builds.lifted.has("bar"):
		dmg_mult *= 1.0 + Config.bar_lift
	if _tal("ashheart") and player.lantern.fraction() < 0.3:
		dmg_mult *= 1.4
	if SkillData.is_light(id):
		dmg_mult *= 0.7 + 0.6 * player.madness.value / 100.0   # Licht-Skills: je wahnsinniger, desto stärker
		var calm := Config.purge_madness if id == "purge" else Config.lance_madness
		if id == "purge" and _br("purge", "b"):
			calm *= 2.0
			dmg_mult *= 0.5
		mad -= calm
	for i in mods.count("vigil"):
		var v := Config.vigil_madness + 0.3 * (_lvl("vigil") - 1)
		mad -= v * (2.0 if _br("vigil", "a") else 1.0)
		if _br("vigil", "b"):
			dmg_mult *= 1.2
	if SkillData.is_dark(id):
		dmg_mult *= 1.3 - 0.6 * player.madness.value / 100.0   # Dunkel-Skills: je klarer der Geist, desto stärker
		if _tal("madstone"):
			dmg_mult *= 1.5
		match id:
			"rift": mad += Config.rift_madness
			"scythe": mad += Config.scythe_madness
			_: mad += Config.scream_madness
	# Blutmond (20. Chat): Lebensraub, nährt den Wahnsinn
	var steal := 0.0
	for i in mods.count("bloodmoon"):
		var st := Config.bloodmoon_steal + 0.1 * (_lvl("bloodmoon") - 1)
		if _br("bloodmoon", "b"):
			st *= 2.0
			player.take_damage(5.0, null, true)
		steal += st
		mad += Config.bloodmoon_madness
	# Brand aus Zündschnur oder Glutkrone
	var burn_dps := 0.0
	var burn_time := Config.ember_burn_time
	if mods.has("kindle"):
		burn_dps = (Config.kindle_burn_dps + Config.kindle_per_level * (_lvl("kindle") - 1)) * mods.count("kindle")
		if _br("kindle", "a"):
			burn_dps *= 2.0
		if _br("kindle", "b"):
			burn_time *= 3.0
	if _tal("crown"):
		burn_dps = maxf(burn_dps, 2.0)
	if id == "purge" and _br("purge", "a"):
		burn_dps = maxf(burn_dps, 3.0)   # Heilige Flamme
	# 19.12. Wind der Nacht, Ahnengruft (Segen „Fury“), Patzer
	var siege := get_tree().get_first_node_in_group("siege")
	if siege:
		dmg_mult *= siege.wind_factor(SkillData.DEFS.get(id, {}).get("elem", ""))
	if Run.mask.get("skill", "") == id:
		dmg_mult *= 1.0 + Run.mask_bonus("skill_dmg")
	if randf() < Config.miscast_chance[player.madness.stage()]:
		dmg_mult *= Config.miscast_power
		_combo(player, "Miscast!")
		Lights.cold_flash(player.global_position, 3.0, Color(0.7, 0.25, 1.0), 1.2)
		if Outland.is_outside(player.global_position, 3.0):
			get_tree().call_group("spawner", "spawn_miscast", player.global_position)
		else:
			player.take_damage(player.max_hp() * Config.miscast_backlash, null, true)
	var mad_box := {"v": mad}   # gemeinsam für alle Wiederholungen: der erste Treffer löst ihn ein
	for r in repeats:
		if r > 0:
			await get_tree().create_timer(0.18).timeout
		if not is_instance_valid(player) or not player.is_alive():
			return
		var rep_mult := dmg_mult
		if r > 0 and r <= echoes and _br("echo", "a"):
			rep_mult *= 0.6   # Nachhall
		# Labung: der erste Treffer dieses Angriffs heilt (einmal pro Wiederholung)
		var mend_amount: float = Config.mend_heal + Config.mend_heal_per_level * (_lvl("mend") - 1)
		var ctx := {"heal": mend_amount * mods.count("mend"), "skill": id,
				"burn": burn_dps, "burn_time": burn_time, "steal": steal, "splinter": mods.count("splinter"),
				"combo": combo != null and r == 0, "mad": mad_box}
		if ctx["combo"]:
			var hurt: float = _form_damage(id) * rep_mult * Config.combo_damage * SkillData.COMBOS[combo.key]["power"]
			var sum := HitTally.new()
			player.get_parent().add_child(sum)
			combo.strike(func(e: Node3D, tier: int) -> void:
				_hit_into(sum, e, hurt * SkillData.TIER_DAMAGE[tier], ctx)
				if is_instance_valid(e) and e.is_alive() and not combo.touch(e):
					_form_effect(id, e, player.global_position))
			if id == "bell":
				_detonate_seeds(player.global_position)
			continue
		Sfx.play("swing" if id in ["sickle", "bell", "rift", "purge"] else "shoot")
		_form_strike(id, form(id), rep_mult, ctx)


## Treffer austeilen. ctx["heal"] ist ein gemeinsamer "Heil-Gutschein" (Labung):
## der erste Treffer löst ihn ein, danach ist er leer (mit „Lebensband“ heilt jeder Treffer etwas).
## Hier passieren auch die Kombos.
func hit(target: Node3D, amount: float, ctx: Dictionary) -> void:
	if not is_instance_valid(target) or not target.is_alive():
		return
	if target.has_method("is_converted") and target.is_converted():
		return   # inzwischen bekehrt (Pfeil war schon unterwegs)
	var skill: String = ctx.get("skill", "")
	var boss: bool = target.is_in_group("boss")
	last_target = target
	# --- Kombos ---
	var combo: bool = ctx.get("combo", false)   # Combo-Schläge haben ihren Bonus schon (Config.combo_damage)
	if skill == "sickle" and not combo and target.is_staggered():
		amount *= Config.combo_shatter
		_combo(target, "Shatter!")
	if skill == "bell" and not combo and target.is_burning():
		var burst: float = target.burn_left() * Config.combo_kindle
		target.extinguish()
		amount += burst
		_combo(target, "Kindle!")
	if skill == "bow" and target.is_burning():
		_combo(target, "Flame Arrow!")
		_explode(target.global_position, Config.combo_flamearrow_radius, amount * 0.5, target, 3.0)
	if skill == "scythe" and target.has_method("is_frightened") and target.is_frightened():
		amount *= Config.scythe_fear_crit
		_combo(target, "Crescent Moon!")
	if skill == "bow" and target.has_method("is_rooted") and target.is_rooted():
		target.mark(Config.mark_time)   # Fessellicht: gefesselte Ziele sind für den Bogen immer markiert
		_combo(target, "Light Mark!")
	if skill == "sickle" and _br("sickle", "b"):
		var limit: float = target.max_hp * (0.1 if boss else 0.25)
		if target.hp - amount <= limit:
			amount = target.hp   # Ernte
			if not boss:
				_combo(target, "Harvest")
	if player.gear.has("waffe"):
		amount *= 1.0 + Config.gear_sword_damage
	if Run.mask.get("killer", "") != "" and Run.foe_kind(target) == Run.mask["killer"]:
		amount *= 1.0 + Config.mask_vengeance   # 20.12. Maske: Rache am Töter
	amount *= player.runes.ambush(ctx)
	var dealt: float = minf(amount, target.hp)
	var prey = target.get("_prey")
	target.take_damage(amount, player)
	if target is Keeper:
		target.hits[skill] = target.hits.get(skill, 0.0) + dealt
	player.runes.struck(target, amount, ctx)
	player.builds.struck(target)
	if not target.is_alive():   # 19.12. Ahnengruft: Kills je Skill, Bewohner gerettet
		Run.count("kills", 1.0, skill)
		Chronicle.keeper_slew(get_tree().get_first_node_in_group("fortress").day)
		if prey != null and is_instance_valid(prey) and prey.is_in_group("residents"):
			Run.count("saved")
	var mad: Dictionary = ctx.get("mad", {})
	if mad.get("v", 0.0) != 0.0:
		player.madness.add(mad["v"])
		mad["v"] = 0.0
	# --- Heilung ---
	var h: float = ctx.get("heal", 0.0)
	if h > 0.0:
		var give := h * 0.25 if _br("mend", "a") else h   # Max: 40 % war zu stark
		_heal(give * player.vital())
		if not _br("mend", "a"):
			ctx["heal"] = 0.0
	if skill == "rift" and _br("rift", "b"):
		_heal(dealt * 0.2)
	# Blutmond (20. Chat)
	var st: float = ctx.get("steal", 0.0)
	if st > 0.0:
		_heal(dealt * st)
		if _br("bloodmoon", "a"):
			for a in allies(6.0, false):
				if a.ally_missing() > 0.5:
					a.ally_heal(dealt * st * 0.5)
	if skill == "scythe" and _br("scythe", "b"):
		_heal(2.0 * player.vital())
	# Splitter (20. Chat): der erste Treffer springt auf weitere Gegner über
	if int(ctx.get("splinter", 0)) > 0 and not ctx.get("is_splinter", false):
		var times := int(ctx["splinter"])
		ctx["splinter"] = 0
		_splinter(target, amount, times)
	# --- Zustände ---
	if target.is_alive():
		var burn: float = ctx.get("burn", 0.0)
		if burn > 0.0:
			target.ignite(burn, ctx.get("burn_time", Config.ember_burn_time))
		if skill == "bow" and _br("bow", "b"):
			target.mark(Config.mark_time)
	if (skill == "bell" and _br("bell", "b")) or (skill == "lance" and _br("lance", "a")):
		_lantern(1.0)
	if skill == "scream" and _br("scream", "b"):
		_lantern(2.0)


func _heal(amount: float) -> void:
	if amount <= 0.0:
		return
	amount *= 1.0 + Run.mask_bonus("heal")   # Ahnengruft, Segen „Mercy“
	var over: float = player.health + amount - player.max_hp()
	player.heal(amount)
	player.show_heal(amount)
	if over > 0.0 and _br("mend", "b"):
		_lantern(over)   # Überfluss


func _lantern(seconds: float) -> void:
	player.lantern.fuel = minf(player.lantern.fuel + seconds, player.lantern_max())


## Kombo-Schriftzug über dem Gegner.
func _combo(target: Node3D, text: String) -> void:
	var num := Label3D.new()
	num.set_script(preload("res://scripts/damage_number.gd"))
	num.setup(0, Color(1, 0.95, 0.4))
	num.text = text
	num.font_size = 32   # 60. Chat: leiser – die Wucht sagt es schon
	player.get_parent().add_child(num)
	num.global_position = target.global_position + Vector3(0, 2.6, 0)
	if target != player:   # 60. Chat (Wucht): Kombo trifft hart
		get_tree().call_group("camera", "impact", 0.35)
		Sfx.play_at("slam", target.global_position, -10.0, 0.1)


## Explosion: Schaden (und Brand) an allen Gegnern im Umkreis außer except.
func _explode(pos: Vector3, radius: float, dmg: float, except: Node3D, burn: float) -> void:
	for e in enemies():
		if e == except:
			continue
		if _flat_dist(e.global_position, pos) <= radius + e.hit_radius:
			e.take_damage(dmg, player)
			if burn > 0.0 and e.is_alive():
				e.ignite(burn, Config.ember_burn_time)
	AshFx.wave(player.get_parent(), pos, radius)


## Ein Gegner ist gestorben (vom Gegner gemeldet).
func on_enemy_died(e: Node3D, was_burning: bool) -> void:
	player.skill_bar.on_kill()
	if player.skill_bar.aura_on("knell") and _flat_dist(e.global_position, player.global_position) <= Config.knell_range:
		call_deferred("_knell", e.global_position)   # Grabgeläut (20. Chat), verzögert: Ketten ohne Rekursion
	player.runes.on_kill(e)
	player.builds.on_kill(e, was_burning)
	if not e.has_meta("dream"):
		RuneDrops.on_enemy_died(e)
	if e.has_meta("nemesis"):
		SpawnerScript.nemesis_slain(get_tree())
	if was_burning and player.builds.house("pyre"):   # Ember Arsenal: verzögert, Ketten ohne Rekursion
		call_deferred("_explode", e.global_position, Config.arsenal_radius, Config.arsenal_blast, e, Config.arsenal_burn)
	if was_burning and _br("ember", "b"):
		_combo(e, "Spark Death!")
		_explode(e.global_position, 3.0, 8.0 * (1.0 + Config.skill_damage_per_level * (_lvl("ember") - 1)),
				e, Config.ember_burn_dps)


## Glut schlägt ein: mit „Flächenbrand“ brennen alle in der Nähe mit.
func _ember_impact(pos: Vector3, dps: float) -> void:
	if not _br("ember", "a"):
		return
	for e in enemies():
		if _flat_dist(e.global_position, pos) <= 2.5 + e.hit_radius:
			e.ignite(dps, Config.ember_burn_time)


# --- Reichweiten-Formen (56. Chat, Wunsch Max) ------------------------------------------------
## Jeder Angriff hat eine Form (SkillData.SKILL_FORMS): sie bestimmt, welche 2-m-Waben er trifft. Seit 20.12. auch die
## Grundform (Max): jeder Angriff läuft über _form_strike – alle Gegner in den Waben, mit der Wirkung des Skills
## (_form_effect). 16.12.: jede Wabe trägt ihre Schadensfarbe (FormPatterns, SkillData.TIER_DAMAGE).

func form(id: String) -> String:
	return player.skill_bar.form_of(id)


## Stufe der Karte für diesen Angriff: gelernte Stufe, mit „Long Cut“, „Far Shot“ oder „Maw“ eine höher (bis III).
func form_level(id: String) -> int:
	return mini(3, player.skill_bar.form_level(form(id)) + _branch_bonus(id))


## Was über Stufe III hinausginge, wird zu +25 % Schaden.
func _branch_bonus(id: String) -> int:
	return 1 if id in ["sickle", "bow", "rift"] and _br(id, "a") else 0


## Form „Spur“: merkt sich die Waben, über die der Held läuft (nur die letzten Config.trail_time s).
func _physics_process(_dt: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var c := Hex.center(player.global_position)
	if _trail.is_empty() or _flat_dist(_trail[-1][1], c) > 0.1:
		_trail.append([now, c])
	while _trail.size() > 1 and now - _trail[0][0] > Config.trail_time:
		_trail.pop_front()


## Form „Sprungkette“: erster Gegner in Reichweite, dann je der nächste noch nicht getroffene in Sprungweite.
func _chain_targets(id: String, n: int) -> Array:
	var first := nearest_enemy(skill_range(id))
	if first == null:
		return []
	var out := [first]
	for i in n - 1:
		var best: Node3D = null
		for e in enemies():
			var d := _flat_dist(e.global_position, out[-1].global_position)
			if not out.has(e) and d <= Config.chain_reach and (best == null or d < _flat_dist(best.global_position, out[-1].global_position)):
				best = e
		if best == null:
			break
		out.append(best)
	return out


## Getroffene Waben des Angriffs id in seiner jetzigen Form (auch für die Anzeige beim Ausholen):
## {"cells": Wabenmitten, "center": Mitte der Wirkung, "dir": Richtung (auf eine Wabenseite gerastet), "rings": Ringe}.
func form_area(id: String) -> Dictionary:
	var h0 := Hex.center(player.global_position)
	var target := nearest_enemy(skill_range(id))
	var to: Vector3 = (target.global_position - h0) if target else player.facing
	to.y = 0.0
	var combo: Combo = player.skill_bar.combo
	if combo and combo.id() == id:
		return combo.area(h0, snap_dir(to))
	var f := form(id)
	return _pattern_area(id, f, h0, _best_dir(id, f, h0, snap_dir(to)) if f in AIMED else snap_dir(to))


const AIMED := ["line", "cone", "crescent", "trident", "wall"]   # Formen mit einer Richtung
var _aim := {}                     # zuletzt gewählte Richtung: {"id", "at" (ms), "dir"}

## Richtung, in der die Form am meisten austeilt (vorher: immer zum nächsten Gegner, auch wenn die Meute woanders stand).
## Höchstens alle 0,15 s neu und nur bei klar besserem Ziel, damit das Feld beim Ausholen nicht springt.
func _best_dir(id: String, f: String, h0: Vector3, near: Vector3) -> Vector3:
	var now := Time.get_ticks_msec()
	if _aim.get("id", "") == id and now - _aim["at"] < 150:
		return _aim["dir"]
	var list := nearest_enemies(skill_range(id) + 1.0, 40)
	var best := near
	var most := 0.0
	var old: Vector3 = _aim["dir"] if _aim.get("id", "") == id and now - _aim["at"] < 600 else near
	for i in 6:
		var dir := snap_dir(near.rotated(Vector3.UP, i * PI / 3.0))
		var a := _pattern_area(id, f, h0, dir)
		var worth := 1.25 if dir.dot(old) > 0.99 else 1.0
		var sum := 0.0
		for e in list:
			var t := 0
			for k in a["cells"].size():
				if _flat_dist(e.global_position, a["cells"][k]) <= Hex.height() * 0.5 + e.hit_radius * 0.5:
					t = maxi(t, a["tiers"][k])
			sum += minf(SkillData.TIER_DAMAGE[t] * _form_damage(id) * Config.attack_damage, e.hp)
		if sum * worth > most:
			most = sum * worth
			best = dir
	_aim = {"id": id, "at": now, "dir": best}
	return best


## Richtung auf eine der sechs Wabenseiten gerastet
static func snap_dir(to: Vector3) -> Vector3:
	var a := deg_to_rad(roundf((rad_to_deg(atan2(to.z, to.x)) - 30.0) / 60.0) * 60.0 + 30.0)
	return Vector3(cos(a), 0, sin(a))


## Waben der Form auf ihrer Stufe, mit Schadensfarbe je Wabe ("tiers", 1–4).
## Muster aus FormPatterns: (q, r) mit (0, -1) = vorn, (1, -1) = vorn rechts.
func _pattern_area(id: String, f: String, h0: Vector3, dir: Vector3) -> Dictionary:
	var st := form_level(id)
	var pat: Array = FormPatterns.CELLS[f][st - 1]
	var tiers := pat.map(func(p): return p[2])
	var origin := h0
	var mid := Vector2i.ZERO
	match f:
		"trail":   # die zuletzt betretenen Waben, die neueste zuerst
			var cs := []
			for i in range(_trail.size() - 1, -1, -1):
				if cs.size() < pat.size() and not cs.any(func(x): return _flat_dist(x, _trail[i][1]) < 0.1):
					cs.append(_trail[i][1])
			return {"cells": cs, "tiers": tiers.slice(0, cs.size()), "center": h0, "dir": dir, "rings": 1}
		"chain":
			var ts := _chain_targets(id, pat.size())
			return {"cells": ts.map(func(e): return Hex.center(e.global_position)), "tiers": tiers.slice(0, ts.size()),
					"center": h0 if ts.is_empty() else Hex.center(ts[0].global_position), "dir": dir, "rings": 0, "targets": ts}
		"far":
			var c = _far_center(id)
			if c == null:
				return {"cells": [], "tiers": [], "center": h0, "dir": dir, "rings": 0}
			origin = c
			mid = Vector2i(FormPatterns.FAR_MID[st - 1][0], FormPatterns.FAR_MID[st - 1][1])
	return place(pat, origin, dir, mid)


## Muster (q, r, Schadensfarbe) auf den Boden gelegt: mid landet auf origin, vorn = dir.
static func place(pat: Array, origin: Vector3, dir: Vector3, mid := Vector2i.ZERO) -> Dictionary:
	var H := Hex.height()
	var side := dir.rotated(Vector3.UP, deg_to_rad(-60.0))
	var cells := []
	var rings := 0
	for p in pat:
		var q: int = p[0] - mid.x
		var r: int = p[1] - mid.y
		cells.append(Hex.center(origin + (dir * (-r - q) + side * q) * H))
		rings = maxi(rings, _hex_steps(q, r))
	return {"cells": cells, "tiers": pat.map(func(p): return p[2]), "center": origin, "dir": dir, "rings": rings}


## Schritte von Wabe (0, 0) bis (q, r).
static func _hex_steps(q: int, r: int) -> int:
	return (absi(q) + absi(r) + absi(q + r)) / 2


## Ferner Kreis: Mitte auf dem Gegner in Reichweite, um den die meisten anderen stehen (bei Gleichstand der nächste).
func _far_center(id: String) -> Variant:
	var list := nearest_enemies(skill_range(id), 99)
	var best: Node3D = null
	var best_n := -1
	for e in list:   # schon nach Abstand sortiert
		var n := 0
		for o in list:
			if _flat_dist(o.global_position, e.global_position) <= Hex.height() * 1.2:
				n += 1
		if n > best_n:
			best_n = n
			best = e
	return Hex.center(best.global_position) if best else null


## Gegner, die in einer der Waben stehen (große ragen hinein): {Gegner: stärkste Schadensfarbe seiner Waben}.
func _in_cells(cells: Array, tiers: Array, need_sight: bool) -> Dictionary:
	var out := {}
	for e in enemies():
		var t := 0
		for i in cells.size():
			if _flat_dist(e.global_position, cells[i]) <= Hex.height() * 0.5 + e.hit_radius * 0.5:
				t = maxi(t, tiers[i])
		if t > 0 and (not need_sight or has_line_of_sight(e)):
			out[e] = t
	return out


func _form_damage(id: String) -> float:
	match id:
		"sickle": return Config.sickle_damage
		"scythe": return Config.scythe_damage
		"rift": return Config.rift_damage
		"bow": return Config.bow_damage
		"ember": return Config.ember_damage
		"lance": return Config.lance_damage
		"hook": return Config.hook_damage
		"bind": return Config.bind_damage
		"bell": return Config.bell_damage
		"purge": return Config.purge_damage
		"scream": return Config.scream_damage
	return 0.0


## Jeder Angriff: trifft die Waben seiner Karte (Grundform oder gekaufte Form).
func _form_strike(id: String, f: String, mult: float, ctx: Dictionary, back := false) -> void:
	var area := form_area(id)
	if back:   # Rückschwung der Sense: Waben gespiegelt hinter den Helden
		var h0 := Hex.center(player.global_position)
		area["cells"] = area["cells"].map(func(c): return h0 * 2.0 - c)
		area["dir"] = -area["dir"]
	var cells: Array = area["cells"]
	if cells.is_empty():
		return
	var center: Vector3 = area["center"]
	var H := Hex.height()
	if f != "far" and f != "ring":
		player.face_strike(area["dir"])
	if f == "ring" and SkillData.KIND.get(id, "") == "F":
		player.hop()   # Fernkampf rundum: hochspringen und von oben schießen
	var clock := {} if f == "charge" else _strike_fx(id, f, area)
	match id:
		"ashstorm":   # der Sturm entsteht dort
			ctx["at"] = center
			ctx["rad"] = (area["rings"] + 0.5) * H
			_ashstorm(mult, ctx)
			return
		"seeds":   # Samen auf die Waben (nicht unter den Helden)
			var spots := cells.filter(func(c): return _flat_dist(c, player.global_position) > 1.0)
			spots.shuffle()
			var n := 6 if f == "ring" else 4
			var dmg := Config.seeds_damage * mult
			var rad := Config.seeds_radius
			if _br("seeds", "a"):   # Streusaat
				n += 2
				dmg *= 0.6
				rad *= 0.75
			elif _br("seeds", "b"):   # Glutkern
				n = 1
				dmg *= 2.0
				rad *= 1.6
			_plant(spots.slice(0, n), dmg, rad)
			return
	var tiers: Array = area["tiers"]
	var dmg := _form_damage(id) * mult
	if player.skill_bar.form_level(f) + _branch_bonus(id) > 3:
		dmg *= 1.25   # „Long Cut“ & Co. auf Stufe III
	var origin: Vector3 = center if f == "far" else player.global_position
	if f == "chain":   # von Gegner zu Gegner
		var from: Vector3 = player.global_position
		for i in area["targets"].size():
			var e: Node3D = area["targets"][i]
			if not is_instance_valid(e) or not e.is_alive():
				continue
			var to: Vector3 = e.global_position - from
			to.y = 0.0
			hit(e, dmg * SkillData.TIER_DAMAGE[tiers[i]], ctx)
			if is_instance_valid(e) and e.is_alive():
				_form_effect(id, e, from)
			from = e.global_position
			await get_tree().create_timer(0.12).timeout
		return
	if f == "roll":   # der Kreis rollt Wabe für Wabe nach vorn, jeder Gegner wird einmal getroffen
		var done := []
		var h0 := Hex.center(player.global_position)
		for k in range(1, area["rings"]):
			var m: Vector3 = h0 + area["dir"] * H * k
			var near := range(cells.size()).filter(func(i): return _flat_dist(cells[i], m) <= H + 0.1)
			var hits := _in_cells(near.map(func(i): return cells[i]), near.map(func(i): return tiers[i]), false)
			for e in hits:
				if not done.has(e):
					done.append(e)
					hit(e, dmg * SkillData.TIER_DAMAGE[hits[e]], ctx)
					if is_instance_valid(e) and e.is_alive():
						_form_effect(id, e, m - area["dir"] * H)
			await get_tree().create_timer(0.2).timeout
			if not is_instance_valid(player) or not player.is_alive():
				return
		return
	if f == "charge":   # erst vorstürmen, dann der Aufprall
		var run: float = player.charge(area["dir"], (area["rings"] - 2) * H) + 0.02
		clock = _strike_fx(id, f, area, run + 0.06)
		await get_tree().create_timer(run).timeout
		if not is_instance_valid(player) or not player.is_alive():
			return
		area["center"] = player.global_position
		origin = player.global_position
	if f in ["far", "rain"]:
		await get_tree().create_timer(0.35).timeout   # Salve: fällt vom Himmel, trifft beim Aufschlag (HexField.clock)
		if not is_instance_valid(player) or not player.is_alive():
			return
	var hits := _in_cells(cells, tiers, f in ["line", "cone", "ring", "star", "wall", "trident", "crescent", "ripple"])
	if id == "scythe" and hits.size() == 1:
		dmg *= 2.0   # Sense: nur einer getroffen -> doppelter Schaden
		_combo(hits.keys()[0], "Single Cut")
	if id == "hook":
		for e in hits.keys().slice(0, Config.eco(6, 3)):
			AshFx.chain(player.get_parent(), player, e, e.global_position)
		if hits.is_empty():
			AshFx.chain(player.get_parent(), player, null, origin + area["dir"] * area["rings"] * H)
	if f == "charge":
		clock["sweep"] = 0.0   # er ist schon da: alle zugleich
	_deal(id, f, hits, dmg, ctx, origin, clock)
	if id == "hook" and _br("hook", "a") and not hits.is_empty():   # Enterhaken: der Held fliegt zum nächsten Getroffenen
		var near: Node3D = hits.keys().reduce(func(a, b): return a if _flat_dist(a.global_position, origin) <= _flat_dist(b.global_position, origin) else b)
		var to: Vector3 = near.global_position - player.global_position
		to.y = 0.0
		var goal: Vector3 = player.global_position + to.normalized() * maxf(to.length() - 1.4, 0.0)
		player.create_tween().tween_property(player, "global_position", Vector3(goal.x, player.global_position.y, goal.z), 0.18)
	if id == "bell":
		_detonate_seeds(center)
	if id == "scythe" and _br("scythe", "a") and not back:   # Rückschwung
		await get_tree().create_timer(0.3).timeout
		if is_instance_valid(player) and player.is_alive():
			var c := ctx.duplicate()
			c["heal"] = 0.0
			_form_strike(id, f, mult * 0.6, c, true)


## Glutsaat: der Glockenschlag zündet alle Samen in der Nähe auf einmal.
func _detonate_seeds(center: Vector3) -> void:
	var n := 0
	for sd in get_tree().get_nodes_in_group("ember_seeds"):
		if is_instance_valid(sd) and _flat_dist(sd.global_position, center) <= 12.0:
			sd.call_deferred("detonate")
			n += 1
	if n >= 2:
		_combo(player, "Ember Chain!")


## Treffer im Takt der Klinge: jeder wird getroffen, wenn die Front bei ihm ankommt (HexField.arrive), nicht alle auf
## einmal. Der erste hält den Helden kurz fest; ab drei Getroffenen zählt eine einzige Zahl den Schaden hoch.
func _deal(id: String, f: String, hits: Dictionary, dmg: float, ctx: Dictionary, origin: Vector3, clock: Dictionary) -> void:
	var due := []   # [s bis zum Treffer, Gegner]
	for e in hits:
		due.append([HexField.arrive(clock, e.global_position) - clock["hit"], e])
	due.sort_custom(func(a, b): return a[0] < b[0])
	var sum: HitTally = HitTally.new() if due.size() >= 3 else null
	if sum:
		player.get_parent().add_child(sum)
	var t := 0.0
	var note := 0
	var rung := -1.0
	for i in due.size():
		while t < due[i][0]:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
		var e = due[i][1]   # ohne Typ: kann inzwischen tot und freigegeben sein
		if not is_instance_valid(player) or not player.is_alive():
			return
		if not is_instance_valid(e) or not e.is_alive():
			continue
		if i == 0 and player.fig:
			player.fig.art.hold(Config.hit_stop * (1.7 if id in ["bell", "scythe"] else 1.0))
		_hit_into(sum, e, dmg * SkillData.TIER_DAMAGE[hits[e]], ctx)
		if sum and t - rung >= 0.05:   # jeder Treffer einen Ton höher, leise unter dem Schlag
			rung = t
			Sfx.play("chime", -9.0, 0.0, Sfx.note(mini(note, 6)))
			note += 1
		if is_instance_valid(e) and e.is_alive():
			_form_effect(id, e, origin)
			if f == "wall":
				var away: Vector3 = e.global_position - origin
				away.y = 0.0
				e.knockback(away.normalized() * Config.wall_knockback * (0.3 if e.is_in_group("boss") else 1.0))


## Treffer, dessen Schaden in die gemeinsame Zahl des Schlags läuft (sum = null: eigene Zahl).
func _hit_into(sum: HitTally, e: Node3D, amount: float, ctx: Dictionary) -> void:
	if not is_instance_valid(sum) or not is_instance_valid(e) or not e.is_alive():
		hit(e, amount, ctx)
		return
	var before: float = e.hp
	var at: Vector3 = e.global_position + Vector3(0, e._bar_height(), 0)
	EnemyBase.tally = true
	hit(e, amount, ctx)
	EnemyBase.tally = false
	sum.add(before - e.hp, at)


## Bodenfeld und Effekt des Schlags, beide auf derselben Uhr (HexField.clock).
func _strike_fx(id: String, f: String, area: Dictionary, sweep := 0.0) -> Dictionary:
	var clock := AshFx.clock(id, f, area)
	if sweep > 0.0:
		clock["sweep"] = sweep
	if clock["angle"] and player.fig and player.fig.art.move == "sweep_b":   # Rückhand: die Schneide fegt andersherum
		var lo: float = clock["lo"]
		clock["lo"] = clock["hi"]
		clock["hi"] = lo
	player.get_node("CastRing").strike(id, area, clock)
	if id not in ["ashstorm", "seeds"]:   # die haben ihr eigenes Bild
		AshFx.strike(player.get_parent(), player, id, f, area, clock)
	if SkillData.KIND.get(id, "") == "R" and f in ["ring", "star", "ripple", "outer"] and id != "ashstorm":
		Sfx.play({"bell": "slam", "scream": "omen"}.get(id, "ignite"), -4.0, 0.2)
	return clock


## Was der Skill mit jedem Getroffenen macht (außer Schaden).
func _form_effect(id: String, e: Node3D, origin: Vector3) -> void:
	var away: Vector3 = e.global_position - origin
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else player.facing
	match id:
		"ember":
			var dps := Config.ember_burn_dps + Config.ember_burn_per_level * (_lvl("ember") - 1)
			e.ignite(dps, Config.ember_burn_time)
			_ember_impact(e.global_position, dps)
		"bell":
			e.stagger(Config.stagger_time)
			e.knockback(away * Config.bell_knockback * (-0.6 if _br("bell", "a") else 0.7))
		"scream": e.frighten(Config.scream_fear * (2.0 if _br("scream", "a") else 1.0))
		"bind":
			if e.has_method("root"):
				e.root(Config.bind_time * (2.0 if _br("bind", "b") else 1.0) * 0.7)
			if _br("bind", "a"):
				e.ignite(Config.ember_burn_dps, Config.ember_burn_time)
		"hook":
			e.stagger(Config.hook_stagger * (2.0 if _br("hook", "b") else 1.0))
			if _br("hook", "a"):
				return   # Enterhaken: der Held fliegt hin (_form_strike)
			var to: Vector3 = player.global_position - e.global_position
			to.y = 0.0
			e.knockback(to.normalized() * sqrt(50.0 * maxf(to.length() - 1.4, 0.0)) * (0.3 if e.is_in_group("boss") else 1.0))
		"lance":
			if _br("lance", "b"):
				e.stagger(2.0)


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- Aura „Bekehren“ und Segen (Wunsch Max, zwölfter Chat) ---------------------------------

var _converts: Array = []          # lebende Bekehrte
var _recharge: Array = []          # s, bis ein Platz wieder frei ist
var _convert_check := 0.0
var _ring: MeshInstance3D


## Läuft jedes Bild (aus der Leiste): Bekehrte zählen, Plätze nachladen, den nächsten Gegner bekehren.
func aura_step(delta: float) -> void:
	var on: bool = player.skill_bar.aura_on("convert")
	_show_ring(on)
	for i in range(_recharge.size() - 1, -1, -1):
		_recharge[i] -= delta
		if _recharge[i] <= 0.0:
			_recharge.remove_at(i)
	if not on:
		return
	_convert_check -= delta
	if _convert_check > 0.0:
		return
	_convert_check = 0.2
	if _converts.size() + _recharge.size() >= _lvl("convert"):
		return
	var best: Node3D = null
	var best_d := Config.convert_radius
	for e in enemies():
		if e.is_in_group("boss") or e.has_node("Elite") or not e.has_method("convert"):
			continue   # Bosse, Rottenführer und Runenträger widerstehen, die Übungspuppe auch
		var d := _flat_dist(e.global_position, player.global_position)
		if d < best_d:
			best_d = d
			best = e
	if best == null:
		return
	var t := Config.convert_time + Config.convert_time_per_level * (_lvl("convert") - 1)
	if _br("convert", "a"):
		t *= 2.0
	best = best.embody()
	best.convert(t, _br("convert", "b"))
	_converts.append(best)
	best.convert_ended.connect(_on_convert_ended, CONNECT_ONE_SHOT)
	get_tree().call_group("siege", "forget_enemy", best)
	Sfx.play_at("pickup", best.global_position, -4.0)


func _on_convert_ended(e: Node3D) -> void:
	_converts.erase(e)
	_recharge.append(Config.convert_recharge)


## Schwacher Kreis am Boden: so weit reicht die Aura.
func _show_ring(on: bool) -> void:
	if _ring == null:
		if not on:
			return
		_ring = MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = Config.convert_radius - 0.06
		tm.outer_radius = Config.convert_radius
		tm.rings = 48
		tm.ring_segments = 4
		_ring.mesh = tm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.55, 0.95, 0.85, 0.25)
		_ring.material_override = m
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring.position.y = 0.05
		player.add_child(_ring)
	if _ring.visible != on:
		_ring.visible = on


## Verbündete im Umkreis: Bewohner (keine Kinder), Bekehrte – und der Held selbst, wenn with_hero.
func allies(radius: float, with_hero: bool) -> Array:
	var out := []
	var p: Vector3 = player.global_position
	for r in get_tree().get_nodes_in_group("residents"):
		if r.is_alive() and not r.is_child() and not r.is_sheltered() and _flat_dist(r.global_position, p) <= radius:
			out.append(r)
	for c in get_tree().get_nodes_in_group("converts"):
		if c.is_alive() and _flat_dist(c.global_position, p) <= radius:
			out.append(c)
	if with_hero and player.is_alive():
		out.append(player)
	return out


## Wie bedrängt ist ein Verbündeter? (Gegner in 4 m – für den Schutzwall)
func _pressure(a: Node3D) -> int:
	var n := 0
	for e in enemies():
		if _flat_dist(e.global_position, a.global_position) < 4.0:
			n += 1
	return n


## Einen Segen wirken. mods = verbrauchte Modifikatoren (Echo, Opferlicht, Schwur), mult = Spiegel.
func support(id: String, mods: Array, mult := 1.0) -> void:
	var repeats := 1 + mods.count("echo") * (2 if _br("echo", "b") else 1)
	var strength: float = mult * (1.0 + player.skill_bar.round_bonus) * (1.0 + Config.oath_next * mods.count("oath"))
	for i in mods.count("sacrifice"):
		strength *= Config.sacrifice_multiplier + Config.sacrifice_per_level * (_lvl("sacrifice") - 1)
		_pay_sacrifice()
	for r in repeats:
		if r > 0:
			await get_tree().create_timer(0.25).timeout
		if not is_instance_valid(player) or not player.is_alive():
			return
		var k: float = strength * (0.6 if r > 0 and _br("echo", "a") else 1.0)
		Sfx.play("shimmer" if id in ["lay", "ward", "laststand", "torchbearer", "dome"] else "pickup", 0.0 if id != "rally" else -6.0)   # 25. Chat
		match id:
			"rally": _rally(k)
			"lay": _lay(k)
			"ward": _ward(k)
			"torchbearer": _torchbearer(k)
			"laststand": _laststand(k)
			"dome": _dome(k)


func _pay_sacrifice() -> void:
	if _br("sacrifice", "a"):
		player.take_damage(6.0, null, true)
	elif _br("sacrifice", "b"):
		player.madness.add(5.0)
	else:
		player.lantern.drain(Config.sacrifice_lantern_cost)


func _rally(k: float) -> void:
	var radius := Config.rally_radius * (0.5 if _br("rally", "b") else 1.0)
	var t := Config.rally_time * (2.0 if _br("rally", "b") else 1.0)
	var dmg := (Config.rally_damage + Config.rally_per_level * (_lvl("rally") - 1)) * k
	var spd := 0.3 if _br("rally", "a") else 0.0
	for a in allies(radius, true):
		a.ally_rally(dmg, Config.rally_haste * k, spd, t)
	_pulse(radius)
	Lights.cold_flash(player.global_position, radius * 0.8, Color(0.6, 0.78, 1.0), 1.8)   # kaltes Segenslicht (nur Bild)


func _lay(k: float) -> void:
	var amount := (Config.lay_heal + Config.lay_heal_per_level * (_lvl("lay") - 1)) * k
	var list := allies(Config.lay_radius, false).filter(func(a): return a.ally_missing() > 0.5)
	if _br("lay", "b"):
		# Quell: alle in 4 m um den am schwersten Verletzten, über 4 s
		if list.is_empty():
			return
		list.sort_custom(func(a, b): return a.ally_missing() > b.ally_missing())
		var c: Vector3 = list[0].global_position
		for t in 4:
			for a in allies(Config.lay_radius + 4.0, false):
				if _flat_dist(a.global_position, c) <= 4.0:
					a.ally_heal(amount * 0.35)
			Lights.cold_flash(c, 4.0, Color(0.55, 0.9, 1.0), 1.2)
			await get_tree().create_timer(1.0).timeout
			if not is_instance_valid(player):
				return
		return
	list.sort_custom(func(a, b): return a.ally_missing() > b.ally_missing())
	var n := 3 if _br("lay", "a") else 1
	for i in mini(n, list.size()):
		list[i].ally_heal(amount * (0.5 if n > 1 else 1.0))
		Lights.cold_flash(list[i].global_position, 2.5, Color(0.55, 0.9, 1.0), 1.5)


func _ward(k: float) -> void:
	var amount := (Config.ward_amount + Config.ward_per_level * (_lvl("ward") - 1)) * k
	var thorns := Config.ward_thorns if _br("ward", "a") else 0.0
	var list := allies(Config.ward_radius, true)
	if list.is_empty():
		return
	var best: Node3D = list[0]
	var best_p := -1
	for a in list:
		var pr := _pressure(a)
		if pr > best_p:
			best_p = pr
			best = a
	if _br("ward", "b"):
		for a in list:
			if _flat_dist(a.global_position, best.global_position) <= 4.0:
				a.ally_shield(amount * 0.5 * (player.vital() if a == player else 1.0), Config.ward_time, thorns)
				AshDome.on(a, Config.ward_time)
		Lights.cold_flash(best.global_position, 4.0, Color(0.5, 0.65, 1.0), 2.0)
	else:
		best.ally_shield(amount * (player.vital() if best == player else 1.0), Config.ward_time, thorns)
		AshDome.on(best, Config.ward_time)
		Lights.cold_flash(best.global_position, 2.5, Color(0.5, 0.65, 1.0), 2.0)


## Kurzer leuchtender Ring um den Held (Weckruf).
func _dome(k: float) -> void:
	var lv := _lvl("dome") - 1
	var wide := _br("dome", "b")
	var amount := (Config.dome_amount + Config.dome_per_level * lv) * k * (0.7 if wide else 1.0)
	player.light_dome(amount * player.vital(), Config.dome_time + lv, (Config.dome_radius + Config.dome_radius_per_level * lv) * (1.5 if wide else 1.0), _br("dome", "a"))
	Lights.cold_flash(player.global_position, 3.0, Color(1.0, 1.0, 0.95), 1.2)


func _pulse(radius: float) -> void:
	AshFx.wave(player.get_parent(), player.global_position, radius, 1.0, 0.4, 0.0, 0.5)



# --- Neue Skills (20. Chat, Wunsch Max) ------------------------------------------------------

## Aschesturm: Wirbel in der Mitte der Karte (bleibt liegen; „Wanderwirbel“ folgt dem Helden). ctx["rad"]: so weit
## reicht die Karte.
func _ashstorm(mult: float, ctx: Dictionary) -> void:
	var c: Vector3 = ctx.get("at", player.global_position)   # Fernwelle: Mitte beim Gegner
	for old in get_tree().get_nodes_in_group("ash_storms"):
		old.queue_free()   # nur ein Sturm zur Zeit (sonst stapeln sie sich mit Hast/Echo)
	var st := Node3D.new()
	st.set_script(AshStormScript)
	st.combat = self
	st.radius = ctx["rad"] * (1.5 if _br("ashstorm", "b") else 1.0)
	st.time_left = Config.ashstorm_time
	st.dps = Config.ashstorm_dps * mult
	st.ctx = ctx.duplicate()
	st.ctx["heal"] = ctx.get("heal", 0.0)
	if _br("ashstorm", "a"):
		st.follow = player
	player.get_parent().add_child(st)
	st.global_position = Vector3(c.x, 0, c.z)
	Sfx.play("blast", 0.0, 0.2)   # 25. Chat (vorher Entzünden)


## Glutsamen an diese Stellen legen. Höchstens 9 Samen gleichzeitig – die ältesten verglühen.
func _plant(spots: Array, dmg: float, rad: float) -> void:
	for p in spots:
		var sd := Node3D.new()
		sd.set_script(SeedScript)
		sd.combat = self
		sd.damage = dmg
		sd.radius = rad
		sd.life = Config.seeds_life
		player.get_parent().add_child(sd)
		sd.global_position = Vector3(p.x, 0, p.z)
	var all := get_tree().get_nodes_in_group("ember_seeds")
	for i in maxi(all.size() - 9, 0):
		all[i].queue_free()


## Ein Samen explodiert (von ember_seed.gd).
func seed_burst(pos: Vector3, radius: float, dmg: float) -> void:
	var ctx := {"skill": "seeds", "heal": 0.0, "burn": Config.ember_burn_dps, "burn_time": Config.ember_burn_time}
	for e in enemies():
		if _flat_dist(e.global_position, pos) <= radius + e.hit_radius:
			hit(e, dmg, ctx)
	Sfx.play_at("blast", pos, 0.0, 0.2)   # 25. Chat (vorher Entzünden)
	AshFx.wave(player.get_parent(), pos, radius)


## Splitter: Schaden springt vom Ziel auf die nächsten Gegner über.
func _splinter(target: Node3D, amount: float, times: int) -> void:
	var lvl_k := 1.0 + 0.1 * (_lvl("splinter") - 1)
	var n := 4 if _br("splinter", "a") else 2
	var share := (0.25 if _br("splinter", "a") else Config.splinter_share) * lvl_k * times
	var pos: Vector3 = target.global_position
	var list := []
	for e in enemies():
		if e == target:
			continue
		var d := _flat_dist(e.global_position, pos)
		if d <= Config.splinter_range:
			list.append([d, e])
	list.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(n, list.size()):
		var e: Node3D = list[i][1]
		var to: Vector3 = e.global_position - pos
		to.y = 0
		AshFx.beam(player.get_parent(), pos, e.global_position, 1.0, false, 0.4)
		hit(e, amount * share, {"skill": "splinter", "heal": 0.0, "is_splinter": true})
		if _br("splinter", "b") and is_instance_valid(e) and e.is_alive():
			e.stagger(Config.stagger_time)


## Grabgeläut: Schockwelle um einen gefallenen Gegner.
func _knell(pos: Vector3) -> void:
	if not is_instance_valid(player) or not player.is_alive():
		return
	var dmg := Config.knell_damage * (1.0 + 0.3 * (_lvl("knell") - 1))
	var ctx := {"skill": "knell", "heal": 0.0, "mad": {"v": -2.0 if _br("knell", "b") else 0.0}}
	for e in enemies():
		if _flat_dist(e.global_position, pos) <= Config.knell_radius + e.hit_radius:
			hit(e, dmg, ctx)
			if _br("knell", "a") and is_instance_valid(e) and e.is_alive():
				e.stagger(Config.stagger_time)
	Sfx.play_at("slam", pos, -10.0, 0.2)
	AshFx.wave(player.get_parent(), pos, Config.knell_radius)


## Fackelträger: Laternenkreis größer, Verbündete darin nehmen weniger Schaden.
func _torchbearer(k: float) -> void:
	var t := (Config.torchbearer_time + 2.0 * (_lvl("torchbearer") - 1)) * minf(k, 1.5)
	player.torch_boost(t, Config.torchbearer_bonus + 0.1 * (_lvl("torchbearer") - 1))
	Lights.cold_flash(player.global_position, 4.0, Color(1.0, 0.85, 0.5), 1.0)
	_pulse(player.lantern.get_light_radius())
	if _br("torchbearer", "a"):
		player.lantern.fuel = player.lantern_max()   # 19.12.: Fackelpfähle gestrichen – füllt die Laterne
	if _br("torchbearer", "b"):
		var end := Time.get_ticks_msec() / 1000.0 + t
		while Time.get_ticks_msec() / 1000.0 < end:
			if not is_instance_valid(player) or not player.is_alive():
				return
			var r: float = player.lantern.get_light_radius()
			for e in enemies():
				if _flat_dist(e.global_position, player.global_position) <= r:
					e.ignite(2.0, 2.0)
			await get_tree().create_timer(1.0).timeout


## Letzter Wall: wacht über die Verbündeten in der Nähe.
func _laststand(k: float) -> void:
	var t := (Config.laststand_time + 3.0 * (_lvl("laststand") - 1)) * minf(k, 1.5)
	var full := _br("laststand", "b")
	for a in allies(Config.laststand_radius, _br("laststand", "a")):
		if a.has_method("ally_guard"):
			a.ally_guard(t, full)
	_pulse(Config.laststand_radius)
	Lights.cold_flash(player.global_position, Config.laststand_radius * 0.7, Color(0.55, 0.7, 1.0), 1.6)


# --- Ultimate „Morgengrauen“ (20. Chat) -------------------------------------------------------
var _ult_ready_at := 0.0


func ult_unlocked() -> bool:
	return player.level >= Config.ult_level or FirstNight.dawn()


## Sekunden, bis die Ultimate wieder bereit ist (0 = bereit).
func ult_cooldown_left() -> float:
	return maxf(_ult_ready_at - Time.get_ticks_msec() / 1000.0, 0.0)


func ultimate() -> void:
	if not ult_unlocked() or ult_cooldown_left() > 0.0 or not player.is_alive():
		return
	_ult_ready_at = Time.get_ticks_msec() / 1000.0 + Config.ult_cooldown
	var dawn := Node3D.new()
	dawn.set_script(DawnScript)
	dawn.follow = player
	dawn.radius = Config.ult_radius * (2.6 if FirstNight.dawn() else 1.0)
	dawn.duration = Config.ult_time
	player.get_parent().add_child(dawn)
	dawn.global_position = player.global_position
	player.madness.add(-Config.ult_madness)
	Sfx.play("choir", 0.0, 0.0)   # 25. Chat (vorher Aufstieg)
	get_tree().call_group("hud", "toast", "Daybreak!")
	_pulse(Config.ult_radius)
	var end := Time.get_ticks_msec() / 1000.0 + Config.ult_time
	while Time.get_ticks_msec() / 1000.0 < end:
		if not is_instance_valid(player):
			return
		for e in enemies():
			if _flat_dist(e.global_position, player.global_position) <= Config.ult_radius:
				e.frighten(1.0)
		await get_tree().create_timer(0.5).timeout
