## Führt die Angriffe des Hüters aus und wendet Modifikatoren an.
## Hängt als Kind am Hüter ("Combat").
##
## v0.3: Zustände & Kombos, Abzweigungen, Talismane, Wahnsinn und dunkle Skills.
## Jeder Angriff trägt einen "ctx" (Kontext) mit sich: welcher Skill, Heilung (Labung), Brand (Zündschnur) …
## Der Pfeil gibt ihn beim Aufprall an hit() zurück.
extends Node

const ArrowScript := preload("res://scripts/arrow.gd")
const SlashScript := preload("res://scripts/slash_effect.gd")
const WaveScript := preload("res://scripts/bell_wave.gd")
const AshStormScript := preload("res://scripts/skills/ash_storm.gd")
const SeedScript := preload("res://scripts/skills/ember_seed.gd")
const DawnScript := preload("res://scripts/skills/dawn_light.gd")

@onready var player: Node3D = get_parent()
var _trail := []                   # Form „Spur“: [Zeit, Wabenmitte] der zuletzt betretenen Waben
var last_target: Node3D = null     # zuletzt getroffener Gegner (Kette: Vorstoß, Fernwelle)
var _ally_mult := 1.0              # Kette: Reichweite der Segen (Weitruf, Segenskreis)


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


## Reichweite eines Angriffs (m) – erst wenn ein Gegner so nah ist, lädt das Feld. Hängt von der Form ab (56. Chat).
func skill_range(id: String) -> float:
	var f := form(id)
	if f == SkillData.base_form(id):
		return _base_range(id)
	var H := Hex.height()
	match f:
		"trail": return H * 2.5 + 0.5
		"chain": return maxf(_base_range(id), Config.bow_range + player.range_bonus())
		"far": return Config.form_far_range + _bonus_cells(id) * H + player.range_bonus()
	var reach := 0
	for c in FormPatterns.CELLS[f][player.skill_bar.form_level(f) - 1]:
		reach = maxi(reach, _hex_steps(c[0], c[1]))
	return reach * H + 0.5


## Reichweite in der Grundform (wie vor den Formen).
func _base_range(id: String) -> float:
	match id:
		"sickle": return _sickle_reach() + 0.6
		"bow": return Config.bow_range + player.range_bonus() + _bonus_cells("bow") * Hex.height()
		"ember", "lance": return Config.bow_range + player.range_bonus()
		"bell": return Config.bell_radius + Config.bell_radius_per_level * (_lvl("bell") - 1) + 0.5
		"rift": return Config.rift_length * (2.0 if _br("rift", "a") else 1.0)
		"scream": return Config.scream_radius + 0.5
		"purge": return Config.purge_radius + 0.5
		"hook": return Config.hook_range + player.range_bonus()
		"bind": return Config.bow_range + player.range_bonus()
		"ashstorm": return _storm_radius() + 0.5
		"scythe": return Config.scythe_range + 0.6
		"seeds": return 6.0
	return Config.combat_range + player.range_bonus()


func in_range(id: String) -> bool:
	return nearest_enemy(skill_range(id)) != null


## Hat irgendein Angriff der Leiste einen Gegner in Reichweite (+ Config.bar_range_margin)?
func bar_in_range() -> bool:
	var best := 0.0
	for id in player.skill_bar.slots:
		if SkillData.is_attack(id):
			best = maxf(best, skill_range(id))
	return best > 0.0 and nearest_enemy(best + Config.bar_range_margin) != null


func enemy_near() -> bool:
	return nearest_enemy(Config.combat_range + player.range_bonus()) != null


func _lvl(id: String) -> int:
	return player.skill_bar.level_of(id)


func _br(id: String, b: String) -> bool:
	return player.skill_bar.has_branch(id, b)


func _tal(id: String) -> bool:
	return player.has_talisman(id)


## Einen Angriff ausführen. mods = vorgemerkte Modifikatoren, mult = zusätzlicher Faktor (Spiegel),
## extra = zusätzliche Wiederholungen (Glockenseil).
## finisher: 3. Schlag der Schwung-Kette – Getroffene werden zurückgeworfen und erschüttert.
## tr: Übergang vom vorigen Skill (42. Chat, SkillData.TRANSITIONS), z. B. "FN".
func perform(id: String, mods: Array, mult := 1.0, extra := 0, finisher := false, tr := "") -> void:
	var echoes := mods.count("echo") * (2 if _br("echo", "b") else 1)
	var repeats := 1 + echoes + extra
	var tctx := {}   # Übergang: Werte für die Skill-Funktionen (gehen in jeden ctx)
	var delay := _chain(id, tr, tctx)
	var last_mult: float = Config.chain_echo if tr == "FF" else (0.5 if tr == "RR" else 0.0)   # Doppelschuss, Nachhall
	if last_mult > 0.0:
		repeats += 1
	if tr == "NN" or tr == "SF" or (tr == "RF" and not id in ["bow", "ember"]):
		mult *= 1.0 + Config.chain_bonus + (0.05 if tr != "NN" else 0.0)
	# Schaden wächst mit der Stufe des Angriffs
	var dmg_mult := mult * (1.0 + Config.skill_damage_per_level * (_lvl(id) - 1))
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
	var mad_box := {"v": mad}   # gemeinsam für alle Wiederholungen: der erste Treffer löst ihn ein
	for r in repeats:
		if r > 0 or delay > 0.0:
			await get_tree().create_timer(0.18 if r > 0 else delay).timeout
		if not is_instance_valid(player) or not player.is_alive():
			return
		var rep_mult := dmg_mult
		if r > 0 and r <= echoes and _br("echo", "a"):
			rep_mult *= 0.6   # Nachhall
		if last_mult > 0.0 and r == repeats - 1:
			rep_mult *= last_mult
		# Labung: der erste Treffer dieses Angriffs heilt (einmal pro Wiederholung)
		var mend_amount: float = (Config.mend_heal + Config.mend_heal_per_level * (_lvl("mend") - 1)) * (1.0 + player.rune_stat("mend"))
		var ctx := {"heal": mend_amount * mods.count("mend"), "skill": id,
				"burn": burn_dps, "burn_time": burn_time, "steal": steal, "splinter": mods.count("splinter"),
				"finisher": finisher and r == 0, "mad": mad_box}
		ctx.merge(tctx)
		Sfx.play("swing" if id in ["sickle", "bell", "rift", "purge"] else "shoot")
		var f := form(id)
		if f != SkillData.base_form(id):
			_form_strike(id, f, rep_mult, ctx)
			continue
		match id:
			"sickle": _sickle(rep_mult, ctx)
			"bow": _bow(rep_mult, ctx)
			"ember": _ember(rep_mult, ctx)
			"bell": _bell(rep_mult, ctx)
			"rift": _rift(rep_mult, ctx)
			"scream": _scream(rep_mult, ctx)
			"purge": _purge(rep_mult, ctx)
			"lance": _lance(rep_mult, ctx)
			"hook": _hook(rep_mult, ctx)
			"ashstorm": _ashstorm(rep_mult, ctx)
			"scythe": _scythe(rep_mult, ctx)
			"seeds": _seeds(rep_mult, ctx)
			"bind": _bind(rep_mult, ctx)


## Kette (42. Chat): Bewegung und Wirkung des Übergangs vor dem Angriff. Gibt zurück, wie lange der Treffer
## noch wartet (der Held setzt erst nach oder springt ab). Schreibt Werte für die Skill-Funktionen in tctx.
func _chain(id: String, tr: String, tctx: Dictionary) -> float:
	if tr != "":
		_combo(player, SkillData.TRANSITIONS[tr] + "!")
	var near := nearest_enemy(Config.combat_range)
	var last: Node3D = last_target if is_instance_valid(last_target) and last_target.is_alive() else near
	match tr:
		"FN": return player.lunge(last, Config.chain_dash)   # Vorstoß
		"NF": return player.lunge(near, Config.chain_hop_back, true)   # Absprung
		"NR": tctx["rad"] = 1.3   # Weiter Schwung
		"FR":
			if last:
				tctx["at"] = last.global_position   # Fernwelle
		"RN":   # Sog: Gegner heranziehen, der Hieb trifft rundum
			tctx["circle"] = true
			for e in enemies():
				var to: Vector3 = player.global_position - e.global_position
				to.y = 0.0
				if to.length() < Config.chain_pull and to.length() > 1.5:
					e.knockback(to.normalized() * to.length() * 3.0)
			return 0.25
		"RF": tctx["shots"] = 2   # Fächer
		"SN": tctx["t_heal"] = Config.chain_heal   # Lichtklinge
		"SR": player.ally_shield(Config.chain_shield, 4.0, 0.0)   # Schildwelle
	if SkillData.kind(id) == "N":
		return player.lunge(near, Config.momentum_step)   # Nahkampf setzt immer nach
	return 0.0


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
	if skill == "sickle" and target.is_staggered():
		amount *= Config.combo_shatter
		_combo(target, "Zerschmettern!")
	if skill == "bell" and target.is_burning():
		var burst: float = target.burn_left() * Config.combo_kindle
		target.extinguish()
		amount += burst
		_combo(target, "Entfachen!")
	if skill == "bow" and target.is_burning():
		_combo(target, "Flammenpfeil!")
		_explode(target.global_position, Config.combo_flamearrow_radius, amount * 0.5, target, 3.0)
	if skill == "scythe" and target.has_method("is_frightened") and target.is_frightened():
		amount *= Config.scythe_fear_crit
		_combo(target, "Mondsichel!")
	if skill == "bow" and target.has_method("is_rooted") and target.is_rooted():
		target.mark(Config.mark_time)   # Fessellicht: gefesselte Ziele sind für den Bogen immer markiert
		_combo(target, "Lichtmal!")
	if skill == "sickle" and _br("sickle", "b"):
		var limit: float = target.max_hp * (0.1 if boss else 0.25)
		if target.hp - amount <= limit:
			amount = target.hp   # Ernte
			if not boss:
				_combo(target, "Ernte")
	amount *= 1.0 + player.gear_bonus("dmg")   # Schwert
	amount *= _rune_mult(skill, boss)
	var dealt: float = minf(amount, target.hp)
	target.take_damage(amount, player)
	var mad: Dictionary = ctx.get("mad", {})
	if mad.get("v", 0.0) != 0.0:
		player.madness.add(mad["v"])
		mad["v"] = 0.0
	# --- Heilung ---
	var h: float = ctx.get("heal", 0.0)
	if h > 0.0:
		var give := h * 0.25 if _br("mend", "a") else h   # Max: 40 % war zu stark
		_heal(give)
		if not _br("mend", "a"):
			ctx["heal"] = 0.0
	if skill == "rift" and _br("rift", "b"):
		_heal(dealt * 0.2)
	if ctx.get("t_heal", 0.0) > 0.0:
		_heal(ctx["t_heal"])   # Lichtklinge
	# Blutmond (20. Chat)
	var st: float = ctx.get("steal", 0.0)
	if st > 0.0:
		_heal(dealt * st)
		if _br("bloodmoon", "a"):
			for a in allies(6.0, false):
				if a.ally_missing() > 0.5:
					a.ally_heal(dealt * st * 0.5)
	if skill == "scythe" and _br("scythe", "b"):
		_heal(2.0)
	# Splitter (20. Chat): der erste Treffer springt auf weitere Gegner über
	if int(ctx.get("splinter", 0)) > 0 and not ctx.get("is_splinter", false):
		var times := int(ctx["splinter"])
		ctx["splinter"] = 0
		_splinter(target, amount, times)
	# --- Zustände ---
	if target.is_alive():
		var burn: float = maxf(ctx.get("burn", 0.0), player.rune_stat("burn"))   # Runen „Glut“, „Wachfeuer“ …
		if burn > 0.0:
			target.ignite(burn, ctx.get("burn_time", Config.ember_burn_time))
		if skill == "bow" and _br("bow", "b"):
			target.mark(Config.mark_time)
		if ctx.get("finisher", false):   # Schwung, 3. Schlag
			target.stagger(Config.momentum_stagger)
			var away: Vector3 = target.global_position - player.global_position
			away.y = 0.0
			target.knockback((away.normalized() if away.length() > 0.1 else player.facing) * Config.momentum_knockback)
			if not ctx.get("finisher_shown", false):
				ctx["finisher_shown"] = true
				_combo(target, "Schwung!")
	if skill == "bell" and _br("bell", "b"):
		_lantern(1.0)
	if skill == "scream" and _br("scream", "b"):
		_lantern(2.0)


## Runen: Schaden-Faktor für diesen Treffer.
func _rune_mult(skill: String, boss: bool) -> float:
	var m: float = 1.0 + player.rune_stat("dmg")
	if boss:
		m += player.rune_stat("boss")
	if player.rune_stat("gate_dmg") > 0.0 and _flat_dist(player.global_position, Vector3(0, 0, -12.0)) < Config.rune_gate_range:
		m += player.rune_stat("gate_dmg")
	if player.madness.value >= 25.0:
		m += player.rune_stat("mad_dmg")
	if player.lantern.fuel <= 0.0:
		m += player.rune_stat("dark_lantern_dmg")
	if skill != "":
		if SkillData.is_light(skill):
			m += player.rune_stat("light")
		if SkillData.is_dark(skill):
			m += player.rune_stat("dark")
		if SkillData.DEFS.has(skill) and SkillData.DEFS[skill].get("elem", "") == "Klang":
			m += player.rune_stat("klang")
	return m


func _heal(amount: float) -> void:
	if amount <= 0.0:
		return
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
		get_tree().call_group("camera", "impact", 0.35, 0.07)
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
	var fx := MeshInstance3D.new()
	fx.set_script(WaveScript)
	player.get_parent().add_child(fx)
	fx.global_position = pos + Vector3(0, 0.3, 0)
	fx.setup(radius, true)


## Ein Gegner ist gestorben (vom Gegner gemeldet).
func on_enemy_died(e: Node3D, was_burning: bool) -> void:
	player.skill_bar.on_kill()
	if player.skill_bar.aura_on("knell") and _flat_dist(e.global_position, player.global_position) <= Config.knell_range:
		call_deferred("_knell", e.global_position)   # Grabgeläut (20. Chat), verzögert: Ketten ohne Rekursion
	player.rune_on_kill()
	RuneDrops.on_enemy_died(e)
	if was_burning and _br("ember", "b"):
		_combo(e, "Funkentod!")
		_explode(e.global_position, 3.0, 8.0 * (1.0 + Config.skill_damage_per_level * (_lvl("ember") - 1)),
				e, Config.ember_burn_dps)


func _sickle(mult: float, ctx: Dictionary) -> void:
	# Ohne Bewegung dreht sich der Hüter zum nächsten Gegner
	player.face_nearest_enemy()
	var fwd: Vector3 = player.facing
	if _br("sickle", "a"):
		mult *= 0.85   # Langer Schnitt
	var whirl: bool = ctx.get("circle", false)   # Sog
	var angle := 360.0 if whirl else Config.sickle_angle
	var half := deg_to_rad(angle) / 2.0
	var reach := _sickle_reach()
	for e in enemies():
		var to: Vector3 = e.global_position - player.global_position
		to.y = 0
		if to.length() > reach + e.hit_radius or not has_line_of_sight(e):
			continue
		if not whirl and to.length() > 0.3 and fwd.angle_to(to.normalized()) > half:
			continue
		hit(e, Config.sickle_damage * mult, ctx)
	var fx := MeshInstance3D.new()
	fx.set_script(SlashScript)
	fx.setup(reach, minf(angle, 359.0), mult > 1.0)
	player.get_parent().add_child(fx)
	fx.global_position = player.global_position + Vector3(0, 0.7, 0)
	fx.rotation.y = atan2(fwd.x, fwd.z)


func _sickle_reach() -> float:
	return Config.sickle_range + Config.sickle_range_per_level * (_lvl("sickle") - 1) + _bonus_cells("sickle") * Hex.height()


func _bow(mult: float, ctx: Dictionary) -> void:
	_shoot(Config.bow_damage * mult, ctx, false, 1)


func _ember(mult: float, ctx: Dictionary) -> void:
	_shoot(Config.ember_damage * mult, ctx, true, 1)


## Geschoss(e) auf die nächsten Gegner (Pfeil oder Glut). Die Splitterlinse trifft einen mehr.
func _shoot(damage: float, ctx: Dictionary, burning: bool, count: int) -> void:
	if _tal("lens"):
		count += 1
	count += ctx.get("shots", 0)   # Fächer
	var targets := nearest_enemies(_base_range(ctx.get("skill", "bow")), count)
	for target in targets:
		var arrow := Node3D.new()
		arrow.set_script(ArrowScript)
		player.get_parent().add_child(arrow)
		arrow.global_position = player.global_position + Vector3(0, 1.1, 0)
		var c := ctx if target == targets[0] else ctx.duplicate()
		if target != targets[0]:
			c["heal"] = 0.0
		arrow.launch(target, damage, c, self, burning)
		if burning:
			arrow.burn_dps = Config.ember_burn_dps + Config.ember_burn_per_level * (_lvl("ember") - 1)


## Glut schlägt ein: mit „Flächenbrand“ brennen alle in der Nähe mit.
func ember_impact(pos: Vector3, dps: float) -> void:
	if not _br("ember", "a"):
		return
	for e in enemies():
		if _flat_dist(e.global_position, pos) <= 2.5 + e.hit_radius:
			e.ignite(dps, Config.ember_burn_time)


## Glockenschlag: Schockwelle rundum, stößt Gegner zurück (oder zieht sie heran) und erschüttert sie.
func _bell(mult: float, ctx: Dictionary) -> void:
	var c: Vector3 = ctx.get("at", player.global_position)   # Fernwelle: Mitte beim Gegner
	var rm: float = ctx.get("rad", 1.0)   # Weiter Schwung
	var radius := (Config.bell_radius + Config.bell_radius_per_level * (_lvl("bell") - 1)) * rm
	for e in enemies():
		var to: Vector3 = e.global_position - c
		to.y = 0
		if to.length() > radius + e.hit_radius or not has_line_of_sight(e):
			continue
		hit(e, Config.bell_damage * mult, ctx)
		if not is_instance_valid(e) or not e.is_alive():
			continue
		e.stagger(Config.stagger_time)
		var dir := to.normalized() if to.length() > 0.1 else Vector3(1, 0, 0)
		var falloff := 1.0 - clampf(to.length() / (radius + 1.0), 0.0, 0.7)
		if _br("bell", "a"):
			e.knockback(-dir * minf(Config.bell_knockback * 0.8, to.length() * 6.0))   # Sog
		else:
			e.knockback(dir * Config.bell_knockback * falloff)
	Sfx.play("slam", -4.0)
	var fx := MeshInstance3D.new()
	fx.set_script(WaveScript)
	player.get_parent().add_child(fx)
	fx.global_position = c + Vector3(0, 0.1, 0)
	fx.setup(radius, mult > 1.0)
	# Glutsaat: der Glockenschlag zündet alle Samen in der Nähe auf einmal
	var seeds := get_tree().get_nodes_in_group("ember_seeds")
	var n := 0
	for sd in seeds:
		if is_instance_valid(sd) and _flat_dist(sd.global_position, c) <= 12.0:
			sd.call_deferred("detonate")
			n += 1
	if n >= 2:
		_combo(player, "Glutkette!")


## Schattenriss: trifft alles in einer Linie vor dem Hüter. Stärker mit Wahnsinn.
func _rift(mult: float, ctx: Dictionary) -> void:
	player.face_nearest_enemy()
	var fwd: Vector3 = player.facing
	var length := Config.rift_length * (2.0 if _br("rift", "a") else 1.0)
	var dmg: float = Config.rift_damage * mult
	var hits := 0
	var max_hits := 99
	for e in enemies():
		var to: Vector3 = e.global_position - player.global_position
		to.y = 0
		var along := to.dot(fwd)
		if along < -0.5 or along > length:
			continue
		var side := (to - fwd * along).length()
		if side > 1.0 + e.hit_radius:
			continue
		hit(e, dmg, ctx)
		hits += 1
		if hits >= max_hits:
			break
	# Bild: dunkler, langer Streifen
	var fx := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.2, 0.08, length)
	fx.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.55, 0.15, 0.85, 0.7)
	fx.material_override = mat
	player.get_parent().add_child(fx)
	fx.global_position = player.global_position + fwd * (length / 2.0) + Vector3(0, 0.4, 0)
	fx.rotation.y = atan2(fwd.x, fwd.z)
	var tw := fx.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.35)
	tw.tween_callback(fx.queue_free)


## Läuterung: Lichtwelle rundum.
func _purge(mult: float, ctx: Dictionary) -> void:
	var c: Vector3 = ctx.get("at", player.global_position)   # Fernwelle: Mitte beim Gegner
	var rm: float = ctx.get("rad", 1.0)   # Weiter Schwung
	for e in enemies():
		if _flat_dist(e.global_position, c) > Config.purge_radius * rm + e.hit_radius:
			continue
		if has_line_of_sight(e):
			hit(e, Config.purge_damage * mult, ctx)
	Sfx.play("ignite", -4.0, 0.2)
	var fx := MeshInstance3D.new()
	fx.set_script(WaveScript)
	player.get_parent().add_child(fx)
	fx.global_position = c + Vector3(0, 0.3, 0)
	fx.setup(Config.purge_radius * rm, false)


## Lichtlanze: Strahl auf den nächsten Gegner (mit „Durchbohren“ auf alle in der Linie).
func _lance(mult: float, ctx: Dictionary) -> void:
	var target := nearest_enemy(skill_range("lance"))
	if target == null:
		return
	var dir: Vector3 = target.global_position - player.global_position
	dir.y = 0
	var length := dir.length()
	dir = dir.normalized()
	player.facing = dir
	var victims := [target]
	if _br("lance", "a"):
		length = skill_range("lance")
		for e in enemies():
			if e == target:
				continue
			var to: Vector3 = e.global_position - player.global_position
			to.y = 0
			var along := to.dot(dir)
			if along > 0.0 and along < length and (to - dir * along).length() < 0.9 + e.hit_radius:
				victims.append(e)
	for e in victims:
		hit(e, Config.lance_damage * mult, ctx)
		if _br("lance", "b") and is_instance_valid(e) and e.is_alive():
			e.stagger(2.0)
	_beam(player.global_position, dir, length, Color(1, 0.95, 0.6, 0.85), 0.5)


## Lichtstrahl / Schattenstreifen (verblasst schnell).
func _beam(from: Vector3, dir: Vector3, length: float, col: Color, width: float) -> void:
	var fx := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 0.08, length)
	fx.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	fx.material_override = mat
	player.get_parent().add_child(fx)
	fx.global_position = from + dir * (length / 2.0) + Vector3(0, 1.0, 0)
	fx.rotation.y = atan2(dir.x, dir.z)
	var tw := fx.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.3)
	tw.tween_callback(fx.queue_free)


## Leerenschrei: Gegner rundum nehmen Schaden und fliehen voller Furcht.
func _scream(mult: float, ctx: Dictionary) -> void:
	var c: Vector3 = ctx.get("at", player.global_position)   # Fernwelle: Mitte beim Gegner
	var rm: float = ctx.get("rad", 1.0)   # Weiter Schwung
	var fear := Config.scream_fear * (2.0 if _br("scream", "a") else 1.0)
	for e in enemies():
		if _flat_dist(e.global_position, c) > Config.scream_radius * rm + e.hit_radius:
			continue
		hit(e, Config.scream_damage * mult, ctx)
		if is_instance_valid(e) and e.is_alive():
			e.frighten(fear)
	Sfx.play("omen", -2.0, 0.3)
	var fx := MeshInstance3D.new()
	fx.set_script(WaveScript)
	player.get_parent().add_child(fx)
	fx.global_position = c + Vector3(0, 0.1, 0)
	fx.setup(Config.scream_radius * rm, true)


# --- Reichweiten-Formen (56. Chat, Wunsch Max) ------------------------------------------------
## Jeder Angriff hat eine Form (SkillData.SKILL_FORMS): sie bestimmt, welche 2-m-Waben er trifft. Die Grundform läuft
## über die alte Skill-Funktion (wie bisher), jede andere Form über _form_strike: alle Gegner in den Waben, mit der
## Wirkung des Skills (_form_effect). 16.12.: jede Wabe trägt ihre Schadensfarbe (FormPatterns, SkillData.TIER_DAMAGE).

func form(id: String) -> String:
	return player.skill_bar.form_of(id)


## Abzweigungen „Langer Schnitt“ (Sichel) und „Weitschuss“ (Pfeil): so viele Waben mehr Reichweite.
func _bonus_cells(id: String) -> int:
	if id == "sickle" and _br("sickle", "a"):
		return 1
	if id == "bow" and _br("bow", "a"):
		return 2
	return 0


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
	var f := form(id)
	var base := f == SkillData.base_form(id)
	var H := Hex.height()
	var h0 := Hex.center(player.global_position)
	var bonus := _bonus_cells(id)
	var target := nearest_enemy(skill_range(id))
	var to: Vector3 = (target.global_position - h0) if target else player.facing
	to.y = 0.0
	var a := rad_to_deg(atan2(to.z, to.x))
	a = deg_to_rad(roundf((a - 30.0) / 60.0) * 60.0 + 30.0)   # auf eine der sechs Wabenseiten
	var dir := Vector3(cos(a), 0, sin(a))
	if not base:
		return _pattern_area(id, f, h0, dir)
	var center := h0
	var rings := 1
	match f:
		"line":
			# Grundform mit einem Ziel (Pfeil, Glut, Lanze …): Linie bis zum Ziel, sonst ganze Länge
			var reach := _base_range(id)
			if target and not id in ["rift", "seeds"]:
				reach = to.length()
			elif id == "seeds":
				reach = 4.6
			rings = maxi(1, roundi(reach / H))
		"cone":
			rings = maxi(1, roundi(_base_range(id) / H))
		"ring":
			rings = maxi(1, roundi(_base_range(id) / H))
		"far":
			var c = _far_center(id)
			if c == null:
				return {"cells": [], "center": h0, "dir": dir, "rings": 0}
			center = c
	var lim := rings * H + 0.1
	if f in ["cone", "ring"]:
		lim = _base_range(id) - 0.2   # Grundform: so weit, wie der Skill wirklich reicht
	var cells := []
	var ext := lim + 0.5
	for c in Hex.centers_in(center.x - ext, center.z - ext, center.x + ext, center.z + ext):
		var off: Vector3 = c - center
		var d := off.length()
		match f:
			"line":
				var along := off.dot(dir)
				if along > 0.1 and along <= lim and (off - dir * along).length() < 0.3:
					cells.append(c)
			"cone":
				if d > 0.1 and d <= lim and dir.angle_to(off) <= deg_to_rad(60.5):
					cells.append(c)
			_:
				if d <= lim:
					cells.append(c)
	return {"cells": cells, "center": center, "dir": dir, "rings": rings}


## Waben einer gewählten Form (nicht der Grundform) auf ihrer Stufe, mit Schadensfarbe je Wabe ("tiers", 1–4).
## Muster aus FormPatterns: (q, r) mit (0, -1) = vorn, (1, -1) = vorn rechts.
func _pattern_area(id: String, f: String, h0: Vector3, dir: Vector3) -> Dictionary:
	var st: int = player.skill_bar.form_level(f)
	var pat: Array = FormPatterns.CELLS[f][st - 1]
	var tiers := pat.map(func(p): return p[2])
	var H := Hex.height()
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
	var side := dir.rotated(Vector3.UP, deg_to_rad(-60.0))
	var cells := []
	var rings := 0
	for p in pat:
		var q: int = p[0] - mid.x
		var r: int = p[1] - mid.y
		cells.append(Hex.center(origin + (dir * (-r - q) + side * q) * H))
		rings = maxi(rings, _hex_steps(q, r))
	return {"cells": cells, "tiers": tiers, "center": origin, "dir": dir, "rings": rings}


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


## Angriff in einer anderen Form als der Grundform.
func _form_strike(id: String, f: String, mult: float, ctx: Dictionary) -> void:
	var area := form_area(id)
	var cells: Array = area["cells"]
	if cells.is_empty():
		return
	var center: Vector3 = area["center"]
	var H := Hex.height()
	var col := SkillData.color(id)
	if f != "far" and f != "ring":
		player.facing = area["dir"]
	if f == "ring" and SkillData.KIND.get(id, "") == "F":
		player.hop()   # Fernkampf rundum: hochspringen und von oben schießen
	match id:
		"ashstorm":   # der Sturm entsteht dort
			ctx["at"] = center
			ctx["rad"] = H * 1.5 / _storm_radius()
			_ashstorm(mult, ctx)
			return
		"seeds":   # Samen auf die Waben (nicht unter den Helden)
			var spots := cells.filter(func(c): return _flat_dist(c, player.global_position) > 1.0)
			spots.shuffle()
			_plant(spots.slice(0, 6 if f == "ring" else 4), Config.seeds_damage * mult, Config.seeds_radius)
			return
	var tiers: Array = area["tiers"]
	var dmg := _form_damage(id) * mult
	var origin: Vector3 = center if f == "far" else player.global_position
	if f == "chain":   # von Gegner zu Gegner, jeder Sprung in seiner Farbe
		var from: Vector3 = player.global_position
		for i in area["targets"].size():
			var e: Node3D = area["targets"][i]
			if not is_instance_valid(e) or not e.is_alive():
				continue
			var to: Vector3 = e.global_position - from
			to.y = 0.0
			_beam(from, to.normalized(), to.length(), Color(col.lightened(0.4), 0.85), 0.25)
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
			var fx := MeshInstance3D.new()
			fx.set_script(WaveScript)
			player.get_parent().add_child(fx)
			fx.global_position = m + Vector3(0, 0.3, 0)
			fx.setup(H * 1.4, true)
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
		await get_tree().create_timer(player.charge(area["dir"], (area["rings"] - 2) * H) + 0.02).timeout
		if not is_instance_valid(player) or not player.is_alive():
			return
		area["center"] = player.global_position
		origin = player.global_position
	if f in ["far", "rain"]:
		_rain(cells, col)   # Salve: fällt vom Himmel, trifft beim Aufschlag
		await get_tree().create_timer(0.35).timeout
		if not is_instance_valid(player) or not player.is_alive():
			return
	_form_fx(f, area, col)
	var hits := _in_cells(cells, tiers, f in ["line", "cone", "ring", "star", "wall", "trident", "crescent", "ripple"])
	for e in hits:
		hit(e, dmg * SkillData.TIER_DAMAGE[hits[e]], ctx)
		if is_instance_valid(e) and e.is_alive():
			_form_effect(id, e, origin)
			if f == "wall":
				var away: Vector3 = e.global_position - origin
				away.y = 0.0
				e.knockback(away.normalized() * Config.wall_knockback * (0.3 if e.is_in_group("boss") else 1.0))


## Was der Skill mit jedem Getroffenen macht (außer Schaden).
func _form_effect(id: String, e: Node3D, origin: Vector3) -> void:
	var away: Vector3 = e.global_position - origin
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else player.facing
	match id:
		"ember": e.ignite(Config.ember_burn_dps + Config.ember_burn_per_level * (_lvl("ember") - 1), Config.ember_burn_time)
		"bell":
			e.stagger(Config.stagger_time)
			e.knockback(away * Config.bell_knockback * (-0.6 if _br("bell", "a") else 0.7))
		"scream": e.frighten(Config.scream_fear * (2.0 if _br("scream", "a") else 1.0))
		"bind":
			if e.has_method("root"):
				e.root(Config.bind_time * (2.0 if _br("bind", "b") else 1.0) * 0.7)
		"hook":
			e.stagger(Config.hook_stagger)
			var to: Vector3 = player.global_position - e.global_position
			to.y = 0.0
			e.knockback(to.normalized() * sqrt(50.0 * maxf(to.length() - 1.4, 0.0)) * (0.3 if e.is_in_group("boss") else 1.0))
		"lance":
			if _br("lance", "b"):
				e.stagger(2.0)


## Bild der Form: Strahl (Linie, Stern, Dreizack), Hieb (Fächer, Querriegel, Halbmond), sonst eine Welle.
func _form_fx(f: String, area: Dictionary, col: Color) -> void:
	var H := Hex.height()
	var rings: int = area["rings"]
	var dir: Vector3 = area["dir"]
	match f:
		"line":
			_beam(Hex.center(player.global_position), dir, rings * H + 0.6, Color(col.lightened(0.3), 0.8), 0.7)
		"star", "trident":
			for k in ([0, 1, 2, 3, 4, 5] if f == "star" else [0, 1, -1]):
				_beam(Hex.center(player.global_position), dir.rotated(Vector3.UP, deg_to_rad(60.0 * k)), rings * H + 0.6,
						Color(col.lightened(0.3), 0.8), 0.5)
		"trail":
			for c in area["cells"]:
				var fx := MeshInstance3D.new()
				fx.set_script(WaveScript)
				player.get_parent().add_child(fx)
				fx.global_position = c + Vector3(0, 0.3, 0)
				fx.setup(H * 0.6, true)
		"cone", "wall", "crescent":
			var fx := MeshInstance3D.new()
			fx.set_script(SlashScript)
			fx.setup(H * 1.6 if f == "wall" else rings * H + 0.6, 170.0 if f == "wall" else 120.0, true)
			player.get_parent().add_child(fx)
			fx.global_position = player.global_position + Vector3(0, 0.7, 0)
			fx.rotation.y = atan2(dir.x, dir.z)
		_:
			var fx := MeshInstance3D.new()
			fx.set_script(WaveScript)
			player.get_parent().add_child(fx)
			fx.global_position = area["center"] + Vector3(0, 0.3, 0)
			fx.setup(rings * H + 0.8, true)


## Salve: helle Striche fallen in die Waben.
func _rain(cells: Array, col: Color) -> void:
	for i in 9:
		var p: Vector3 = cells[i % cells.size()] + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))
		var fx := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.07, 1.2, 0.07)
		fx.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = col.lightened(0.5)
		fx.material_override = mat
		player.get_parent().add_child(fx)
		fx.global_position = p + Vector3(-1.5, 9.0, 0)
		fx.rotation.z = -0.16
		var tw := fx.create_tween()
		tw.tween_interval(randf() * 0.12)
		tw.tween_property(fx, "global_position", p + Vector3(0, 0.5, 0), 0.22)
		tw.tween_callback(fx.queue_free)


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
		if e.is_in_group("boss") or not e.has_method("convert"):
			continue   # Bosse und Rottenführer widerstehen, die Übungspuppe auch
		var d := _flat_dist(e.global_position, player.global_position)
		if d < best_d:
			best_d = d
			best = e
	if best == null:
		return
	var t := Config.convert_time + Config.convert_time_per_level * (_lvl("convert") - 1)
	if _br("convert", "a"):
		t *= 2.0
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
	radius *= _ally_mult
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


## Einen Segen wirken. mods = verbrauchte Modifikatoren (Echo, Opferlicht, Schwur), mult = Spiegel, tr = Übergang.
func support(id: String, mods: Array, mult := 1.0, tr := "") -> void:
	_chain(id, tr, {})
	if tr == "SS":
		mult *= 1.0 + Config.chain_bonus + 0.05   # Doppelsegen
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
		Sfx.play("shimmer" if id in ["lay", "ward", "laststand", "torchbearer"] else "pickup", 0.0 if id != "rally" else -6.0)   # 25. Chat
		_ally_mult = 1.5 if tr == "FS" else (2.0 if tr == "RS" else 1.0)   # Weitruf, Segenskreis
		match id:
			"rally": _rally(k)
			"lay": _lay(k)
			"ward": _ward(k)
			"torchbearer": _torchbearer(k)
			"laststand": _laststand(k)
		_ally_mult = 1.0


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
	_pulse(radius, Color(1.0, 0.8, 0.35))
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
				a.ally_shield(amount * 0.5, Config.ward_time, thorns)
		Lights.cold_flash(best.global_position, 4.0, Color(0.5, 0.65, 1.0), 2.0)
	else:
		best.ally_shield(amount, Config.ward_time, thorns)
		Lights.cold_flash(best.global_position, 2.5, Color(0.5, 0.65, 1.0), 2.0)


## Kurzer leuchtender Ring um den Held (Weckruf).
func _pulse(radius: float, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	tm.rings = 40
	tm.ring_segments = 4
	mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(col, 0.6)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	player.get_parent().add_child(mi)
	mi.global_position = player.global_position + Vector3(0, 0.1, 0)
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * radius, 0.4)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.4)
	tw.chain().tween_callback(mi.queue_free)



# --- Neue Skills (20. Chat, Wunsch Max) ------------------------------------------------------

## Kettenhaken: Kette auf den ersten Gegner, zieht ihn heran (oder mit „Enterhaken“ dich zu ihm). Erschüttert.
func _hook(mult: float, ctx: Dictionary) -> void:
	var n := 2 if _br("hook", "b") else 1
	var targets := nearest_enemies(skill_range("hook"), n)
	if not targets.is_empty():
		Sfx.play("chain", 0.0, 0.1)   # 25. Chat
	for t in targets:
		var to: Vector3 = t.global_position - player.global_position
		to.y = 0
		var d := to.length()
		var dir := to / maxf(d, 0.01)
		player.facing = dir
		_beam(player.global_position, dir, d, Color(0.75, 0.72, 0.68, 0.9), 0.12)
		hit(t, Config.hook_damage * mult, ctx)
		if not is_instance_valid(t) or not t.is_alive():
			continue
		if t.has_method("stagger"):
			t.stagger(Config.hook_stagger)
		var pull := maxf(d - 1.4, 0.0)
		if _br("hook", "a") and t == targets[0]:
			var goal: Vector3 = player.global_position + dir * pull
			var tw := player.create_tween()
			tw.tween_property(player, "global_position", Vector3(goal.x, player.global_position.y, goal.z), 0.18)
		elif t.has_method("knockback"):
			if t.is_in_group("boss"):
				pull *= 0.3   # schwer: kommt kaum von der Stelle
			t.knockback(-dir * sqrt(50.0 * pull))   # bremst mit 25 m/s² -> landet ~1,4 m vor dem Helden


func _storm_radius() -> float:
	return Config.ashstorm_radius * (1.5 if _br("ashstorm", "b") else 1.0)


## Aschesturm: Wirbel am Helden (bleibt liegen; „Wanderwirbel“ folgt ihm).
func _ashstorm(mult: float, ctx: Dictionary) -> void:
	var c: Vector3 = ctx.get("at", player.global_position)   # Fernwelle: Mitte beim Gegner
	var rm: float = ctx.get("rad", 1.0)   # Weiter Schwung
	for old in get_tree().get_nodes_in_group("ash_storms"):
		old.queue_free()   # nur ein Sturm zur Zeit (sonst stapeln sie sich mit Hast/Echo)
	var st := Node3D.new()
	st.set_script(AshStormScript)
	st.combat = self
	st.radius = _storm_radius() * rm
	st.time_left = Config.ashstorm_time
	st.dps = Config.ashstorm_dps * mult
	st.ctx = ctx.duplicate()
	st.ctx["heal"] = ctx.get("heal", 0.0)
	if _br("ashstorm", "a"):
		st.follow = player
	player.get_parent().add_child(st)
	st.global_position = Vector3(c.x, 0, c.z)
	Sfx.play("blast", 0.0, 0.2)   # 25. Chat (vorher Entzünden)


## Sense des Mondes: weiter Bogen vor dem Helden. Nur einer getroffen -> doppelter Schaden.
func _scythe(mult: float, ctx: Dictionary) -> void:
	_scythe_swing(mult, ctx, false)
	if _br("scythe", "a"):
		await get_tree().create_timer(0.3).timeout
		if is_instance_valid(player) and player.is_alive():
			var c := ctx.duplicate()
			c["heal"] = 0.0
			_scythe_swing(mult * 0.6, c, true)


func _scythe_swing(mult: float, ctx: Dictionary, back: bool) -> void:
	player.face_nearest_enemy()
	var fwd: Vector3 = player.facing
	if back:
		fwd = -fwd
	var reach := Config.scythe_range
	var half := PI if ctx.get("circle", false) else deg_to_rad(200.0) / 2.0
	var victims := []
	for e in enemies():
		var to: Vector3 = e.global_position - player.global_position
		to.y = 0
		if to.length() > reach + e.hit_radius or not has_line_of_sight(e):
			continue
		if to.length() > 0.3 and fwd.angle_to(to.normalized()) > half:
			continue
		victims.append(e)
	var single := victims.size() == 1
	for e in victims:
		if single:
			_combo(e, "Einzelschnitt")
		hit(e, Config.scythe_damage * mult * (2.0 if single else 1.0), ctx)
	var fx := MeshInstance3D.new()
	fx.set_script(SlashScript)
	fx.setup(reach, 200.0, true)
	player.get_parent().add_child(fx)
	fx.global_position = player.global_position + Vector3(0, 0.7, 0)
	fx.rotation.y = atan2(fwd.x, fwd.z)


## Glutsaat: Samen vor dem Helden in Richtung des nächsten Gegners auslegen.
func _seeds(mult: float, _ctx: Dictionary) -> void:
	player.face_nearest_enemy()
	var fwd: Vector3 = player.facing
	var count := 3
	var dmg := Config.seeds_damage * mult
	var rad := Config.seeds_radius
	if _br("seeds", "a"):
		count = 5
		dmg *= 0.6
		rad *= 0.75
	elif _br("seeds", "b"):
		count = 1
		dmg *= 2.0
		rad *= 1.6
	var side := Vector3(fwd.z, 0, -fwd.x)
	var spots := []
	for i in count:
		var along := 2.5 if count == 1 else 1.4 + 3.2 * float(i) / float(count - 1)
		var off := 0.0 if count < 4 else (0.7 if i % 2 == 0 else -0.7)
		spots.append(Vector3(player.global_position.x, 0, player.global_position.z) + fwd * along + side * off)
	_plant(spots, dmg, rad)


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
	var fx := MeshInstance3D.new()
	fx.set_script(WaveScript)
	player.get_parent().add_child(fx)
	fx.global_position = pos + Vector3(0, 0.3, 0)
	fx.setup(radius, true)


## Fessellicht: Lichtband fesselt den nächsten Gegner (mit „Lichtkette“ springt es auf einen zweiten).
func _bind(mult: float, ctx: Dictionary) -> void:
	var target := nearest_enemy(skill_range("bind"))
	if target == null:
		return
	var t := Config.bind_time * (2.0 if _br("bind", "b") else 1.0)
	var chain := [target]
	if _br("bind", "a"):
		var best: Node3D = null
		var bd := 5.0
		for e in enemies():
			if e == target:
				continue
			var d := _flat_dist(e.global_position, target.global_position)
			if d < bd:
				bd = d
				best = e
		if best:
			chain.append(best)
	var from: Vector3 = player.global_position
	for e in chain:
		var to: Vector3 = e.global_position - from
		to.y = 0
		_beam(from, to.normalized(), to.length(), Color(1.0, 0.92, 0.55, 0.85), 0.25)
		from = e.global_position
		hit(e, Config.bind_damage * mult, ctx)
		if is_instance_valid(e) and e.is_alive() and e.has_method("root"):
			e.root(t)
		Lights.cold_flash(e.global_position, 1.8, Color(1.0, 0.9, 0.55), 1.0)
	var d0: Vector3 = target.global_position - player.global_position
	d0.y = 0
	if d0.length() > 0.1:
		player.facing = d0.normalized()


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
		_beam(pos, to.normalized(), to.length(), Color(0.85, 0.85, 1.0, 0.8), 0.1)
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
	var fx := MeshInstance3D.new()
	fx.set_script(WaveScript)
	player.get_parent().add_child(fx)
	fx.global_position = pos + Vector3(0, 0.1, 0)
	fx.setup(Config.knell_radius, false)


## Fackelträger: Laternenkreis größer, Verbündete darin nehmen weniger Schaden.
func _torchbearer(k: float) -> void:
	var t := (Config.torchbearer_time + 2.0 * (_lvl("torchbearer") - 1)) * minf(k, 1.5)
	player.torch_boost(t, Config.torchbearer_bonus + 0.1 * (_lvl("torchbearer") - 1))
	Lights.cold_flash(player.global_position, 4.0, Color(1.0, 0.85, 0.5), 1.0)
	_pulse(player.lantern.get_light_radius(), Color(1.0, 0.85, 0.45))
	if _br("torchbearer", "a"):
		var r: float = player.lantern.get_light_radius() * 1.5
		for tp in get_tree().get_nodes_in_group("torches"):
			if tp.has_method("is_burning") and tp.has_method("add_wood") and not tp.is_burning() \
					and _flat_dist(tp.global_position, player.global_position) <= r:
				tp.add_wood(2)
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
	_pulse(Config.laststand_radius, Color(0.6, 0.8, 1.0))
	Lights.cold_flash(player.global_position, Config.laststand_radius * 0.7, Color(0.55, 0.7, 1.0), 1.6)


# --- Ultimate „Morgengrauen“ (20. Chat) -------------------------------------------------------
var _ult_ready_at := 0.0


func ult_unlocked() -> bool:
	return player.level >= Config.ult_level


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
	dawn.radius = Config.ult_radius
	dawn.duration = Config.ult_time
	player.get_parent().add_child(dawn)
	dawn.global_position = player.global_position
	player.madness.add(-Config.ult_madness)
	Sfx.play("choir", 0.0, 0.0)   # 25. Chat (vorher Aufstieg)
	get_tree().call_group("hud", "toast", "Morgengrauen!")
	_pulse(Config.ult_radius, Color(1.0, 0.95, 0.7))
	var end := Time.get_ticks_msec() / 1000.0 + Config.ult_time
	while Time.get_ticks_msec() / 1000.0 < end:
		if not is_instance_valid(player):
			return
		for e in enemies():
			if _flat_dist(e.global_position, player.global_position) <= Config.ult_radius:
				e.frighten(1.0)
		await get_tree().create_timer(0.5).timeout
