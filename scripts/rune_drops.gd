## Beute (28. Chat, Wunsch Max). 27.12. (Max): Es fällt nur, was zum Gegner passt (_goods); Kriecher und Krähen tragen nichts.
## - Runen (24.12.): die ersten drei nach je Config.rune_kills_first Gegnern (alle verschieden, Auslöser, die jeder sofort
##   hat), danach nur noch vom ersten Runenträger jeder Nacht (elite.gd, genau seine; bei den anderen zerspringt sie) und von
##   jedem Boss (lieber eine, die noch fehlt). In jedem Lauf gibt es nur zehn der fünfzehn (Runes.pool).
## - Talismane (19.12.): Rottenführer Config.loot_mini_chance, Nacht-Bosse und Hauptmann loot_boss_chance, Verlorene
##   loot_lost_talisman – solange noch einer fehlt.
##   Hat der Held ein Ziel (builds.gd), trägt ab Config.build_charm_night der nächste Boss sicher dessen Talisman, und Runen des Ziels
##   kommen zuerst.
## - Ember Heart (26.12.): jeder Nacht-Boss, für die vierte Stufe eines Gebäudes (BuildingData.PATHS).
## - Waren (_goods): Eisen und Asche brauchen keinen Platz in der Trage, alles muss heim ins Lager. In einer Belagerung hängt
##   die Menge nicht an der Zahl der Angreifer: je Ware höchstens Config.loot_night (_scarce), dazu, was Bosse tragen.
class_name RuneDrops
extends RefCounted

const LostScript := preload("res://scripts/enemies/lost.gd")
const BreakerScript := preload("res://scripts/enemies/breaker.gd")
const ShieldScript := preload("res://scripts/enemies/shieldbearer.gd")
const SlingerScript := preload("res://scripts/enemies/slinger.gd")
const EaterScript := preload("res://scripts/enemies/lighteater.gd")


static func on_enemy_died(e: Node3D) -> void:
	var pl := e.get_tree().get_first_node_in_group("player")
	if pl == null:
		return
	var goods := _goods(e)
	for g in goods:
		if goods[g] > 0:
			_drop_good(e, pl, g, goods[g])
	var boss := e.is_in_group("boss")
	var r: Runes = pl.runes
	var day: int = e.get_tree().get_first_node_in_group("fortress").day
	var bearer: bool = e.get_script() in [LostScript, SlingerScript, ShieldScript, BreakerScript]   # wer eine Rune tragen könnte
	var elite := e.get_node_or_null("Elite") as Elite
	if elite:
		if r.last_day < day:
			r.last_day = day
			_drop_rune(e, r, elite.rune)
	elif boss or bearer and r.found < 3 and r.kills >= Config.rune_kills_first and not FirstNight.on():
		r.kills = 0
		_drop_rune(e, r)
	var talisman: float = Config.loot_lost_talisman if e.get_script() == LostScript else 0.0
	if boss:
		talisman = Config.loot_mini_chance if e.mini > 0 else Config.loot_boss_chance
		if e.mini == 0:
			LootDrop.drop(e.get_parent(), e.global_position, Goods.color_of("herz"), "Ember Heart", "heart", func() -> String:
				pl.goods["herz"] = pl.goods.get("herz", 0) + 1
				pl.get_tree().call_group("hud", "toast", "Carry it home: it raises one building to level 4", 6.0)
				return "Ember Heart")
	var sure: String = pl.builds.goal_charm(day) if boss else ""   # Talisman seines Ziels
	if sure != "" or randf() < talisman:
		_drop_talisman(e, pl, sure)


static func _drop_rune(e: Node3D, r: Runes, id := "") -> void:
	var fresh := func(id): return not r.bag.has(id) and not r.slots.has(id)
	var pool: Array = RuneData.ALWAYS if r.found < 3 else r.pool
	if (r.found < 3 or e.is_in_group("boss")) and pool.any(fresh):
		pool = pool.filter(fresh)
	r.found += 1
	var want: Array = e.get_tree().get_first_node_in_group("player").builds.missing_runes() if r.found > 3 else []
	if id == "":
		id = want[0] if not want.is_empty() else pool.pick_random()
	LootDrop.drop(e.get_parent(), e.global_position, AshFx.EMBER, "Rune", "rune", func() -> String:
		r.add(id)
		if r.slots.has(""):
			r.get_tree().call_group("hud", "toast", "Set it into your staff: Gear", 5.0)
		return RuneData.name_of(id), id)


## Was dieser Gegner an Waren bei sich hat: Ware → Menge (0 = diesmal nicht).
static func _goods(e: Node3D) -> Dictionary:
	var out := {}
	match e.get_script():
		LostScript: out = {"asche": _maybe(Config.loot_ash_strong), "eisen": _maybe(Config.loot_iron_lost), "stoff": _maybe(Config.loot_scraps)}
		SlingerScript: out = {"asche": _maybe(Config.loot_ash_strong)}   # aus dem Korb mit den Ascheklumpen
		EaterScript: out = {"haeute": _maybe(Config.loot_scraps)}
		ShieldScript: out = {"eisen": _maybe(Config.loot_iron_shield)}
		BreakerScript: out = {"holz": 2 * _maybe(Config.loot_wood_breaker), "eisen": Config.loot_iron_breaker}
	if e.siege_gate != null:
		_scarce(out, e.get_tree().get_first_node_in_group("siege").spoils)
	if e.is_in_group("boss"):
		out = {"asche": Config.loot_ash_mini if e.mini > 0 else Config.loot_ash_boss, "eisen": Config.loot_iron_boss}
	if e.has_meta("nemesis"):
		out["asche"] = Config.loot_ash_mini
	return out


## Je mehr von einer Ware diese Nacht schon fiel, desto seltener fällt sie noch. Asche ausgenommen.
static func _scarce(out: Dictionary, spoils: Dictionary) -> void:
	for g in out:
		if g != "asche":
			out[g] *= _maybe(1.0 - float(spoils.get(g, 0)) / Config.loot_night)
			spoils[g] = spoils.get(g, 0) + out[g]


static func _maybe(chance: float) -> int:
	return int(randf() < chance)


static func _drop_good(e: Node3D, pl: Node3D, g: String, n: int) -> void:
	var col: Color = {"asche": Color(1.0, 0.42, 0.12), "eisen": Color(0.55, 0.68, 0.85)}.get(g, Goods.color_of(g))
	LootDrop.drop(e.get_parent(), e.global_position, col, Goods.name_of(g), g, func() -> String:
		if g == "holz":
			pl.carry["wood"] += n
		else:
			pl.goods[g] = pl.goods.get(g, 0) + n
		return "+%d %s" % [n, Goods.name_of(g)])


## Einen noch nicht gefundenen Talisman fallen lassen. false = alle schon gefunden.
static func _drop_talisman(e: Node3D, pl: Node3D, tid := "") -> bool:
	var day: int = e.get_tree().get_first_node_in_group("fortress").day
	var open := TalismanData.DEFS.keys().filter(func(id): return not pl.talismans.has(id) and (day >= Config.build_charm_night or not TalismanData.DEFS[id].has("late")))
	if open.is_empty():
		return false
	if tid == "":
		tid = open[randi() % open.size()]
	LootDrop.drop(e.get_parent(), e.global_position, Color(1.0, 0.68, 0.28), "Talisman", "talisman", func() -> String:
		pl.gain_talisman(tid)
		return TalismanData.name_of(tid))
	return true
