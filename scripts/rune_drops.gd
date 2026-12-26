## Beute (28. Chat, Wunsch Max): Runen, Talismane und Asche von Gegnern.
## - Runen (24.12.): die ersten drei nach je Config.rune_kills_first Gegnern (alle verschieden, Auslöser, die jeder sofort
##   hat), danach eine am Tag nach Config.rune_kills_day Gegnern, dazu eine von jedem Boss (lieber eine, die noch fehlt).
## - Talismane (19.12.): Rottenführer Config.loot_mini_chance, Nacht-Bosse und Hauptmann loot_boss_chance, Verlorene
##   loot_lost_talisman – solange noch einer fehlt.
## - Ember Heart (26.12.): jeder Nacht-Boss, für die vierte Stufe eines Gebäudes (BuildingData.PATHS).
## - Eisen (26.12., Max: „kaum Eisen im Lager“): Brecher, Schildträger und Bosse immer, Verlorene mit
##   Config.loot_iron_lost. Wie die Asche: braucht keinen Platz, muss heim ins Lager.
## - Asche (24.12.) für die Formen-Karten: Bosse und Erzfeind immer (Config.loot_ash_boss/_mini), Verlorene und
##   Brecher mit Config.loot_ash_strong. Sie liegt in der Trage (ohne Platz zu brauchen) und muss heim ins Lager.
class_name RuneDrops
extends RefCounted

const LostScript := preload("res://scripts/enemies/lost.gd")
const BreakerScript := preload("res://scripts/enemies/breaker.gd")
const ShieldScript := preload("res://scripts/enemies/shieldbearer.gd")
const FIRST := ["glut", "hall", "dorn", "stein", "flink"]


static func on_enemy_died(e: Node3D) -> void:
	var pl := e.get_tree().get_first_node_in_group("player")
	if pl == null:
		return
	_drop_ash(e, pl)
	_drop_iron(e, pl)
	var boss := e.is_in_group("boss")
	var r: Runes = pl.runes
	var day: int = e.get_tree().get_first_node_in_group("fortress").day
	if boss or r.found < 3 and r.kills >= Config.rune_kills_first or r.last_day < day and r.kills >= Config.rune_kills_day:
		if not boss:
			r.kills = 0
			r.last_day = day
		_drop_rune(e, r)
	var talisman: float = Config.loot_lost_talisman if e.get_script() == LostScript else 0.0
	if boss:
		talisman = Config.loot_mini_chance if e.mini > 0 else Config.loot_boss_chance
		if e.mini == 0:
			LootDrop.drop(e.get_parent(), e.global_position, Goods.color_of("herz"), "Ember Heart", "heart", func() -> String:
				pl.goods["herz"] = pl.goods.get("herz", 0) + 1
				pl.get_tree().call_group("hud", "toast", "Carry it home: it raises one building to level 4", 6.0)
				return "Ember Heart")
	if randf() < talisman:
		_drop_talisman(e, pl)


static func _drop_rune(e: Node3D, r: Runes) -> void:
	var fresh := func(id): return not r.bag.has(id) and not r.slots.has(id)
	var pool: Array = FIRST if r.found < 3 else RuneData.ORDER
	if (r.found < 3 or e.is_in_group("boss")) and pool.any(fresh):
		pool = pool.filter(fresh)
	r.found += 1
	var id: String = pool.pick_random()
	LootDrop.drop(e.get_parent(), e.global_position, AshFx.EMBER, "Rune", "rune", func() -> String:
		r.add(id)
		if r.slots.has(""):
			r.get_tree().call_group("hud", "toast", "Set it into your staff: Gear", 5.0)
		return RuneData.name_of(id), id)


static func _drop_ash(e: Node3D, pl: Node3D) -> void:
	var n := 0
	if e.has_meta("nemesis"):
		n = Config.loot_ash_mini
	elif e.is_in_group("boss"):
		n = Config.loot_ash_mini if e.mini > 0 else Config.loot_ash_boss
	elif e.get_script() in [LostScript, BreakerScript] and randf() < Config.loot_ash_strong:
		n = 1
	_drop_good(e, pl, "asche", n, "ash", Color(1.0, 0.42, 0.12))


static func _drop_iron(e: Node3D, pl: Node3D) -> void:
	var n := 0
	match e.get_script():
		BreakerScript: n = Config.loot_iron_breaker
		ShieldScript: n = Config.loot_iron_shield
		LostScript: n = int(randf() < Config.loot_iron_lost)
	if e.is_in_group("boss"):
		n = Config.loot_iron_boss
	_drop_good(e, pl, "eisen", n, "iron", Color(0.55, 0.68, 0.85))


## n Stück einer Ware fallen lassen, die ohne Platz zu brauchen in die Trage wandert.
static func _drop_good(e: Node3D, pl: Node3D, g: String, n: int, kind: String, col: Color) -> void:
	if n > 0:
		LootDrop.drop(e.get_parent(), e.global_position, col, kind, kind, func() -> String:
			pl.goods[g] = pl.goods.get(g, 0) + n
			return "+%d %s" % [n, kind])


## Einen noch nicht gefundenen Talisman fallen lassen. false = alle schon gefunden.
static func _drop_talisman(e: Node3D, pl: Node3D) -> bool:
	var open := TalismanData.DEFS.keys().filter(func(id): return not pl.talismans.has(id))
	if open.is_empty():
		return false
	var tid: String = open[randi() % open.size()]
	LootDrop.drop(e.get_parent(), e.global_position, Color(1.0, 0.68, 0.28), "Talisman", "talisman", func() -> String:
		pl.gain_talisman(tid)
		return TalismanData.name_of(tid))
	return true
