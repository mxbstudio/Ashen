## Beute (28. Chat, Wunsch Max): Runen und Talismane gibt es nur noch selten von Bossen.
## - Rottenführer (kleiner Boss): Config.loot_mini_chance (25 %) · Nacht-Bosse und Hauptmann: Config.loot_boss_chance (50 %)
## - Treffer: entweder ein noch nicht gefundener Talisman oder eine Rune (Rottenführer mittel, große Bosse selten)
## - normale Gegner und Verlorene lassen nichts fallen
class_name RuneDrops
extends RefCounted

static func on_enemy_died(e: Node3D) -> void:
	if not e.is_in_group("boss"):
		return
	var pl := e.get_tree().get_first_node_in_group("player")
	if pl == null or not pl.has_method("add_rune"):
		return
	var mini := int(e.get("mini")) if e.get("mini") != null else 0
	if randf() >= (Config.loot_mini_chance if mini > 0 else Config.loot_boss_chance):
		return
	var from := "the Pack Leader" if mini > 0 else (
			"the Captain" if int(e.get("tier")) == 0 else str(e.get("boss_name")).replace("The ", "the ").replace("The ", "the "))
	var open := TalismanData.DEFS.keys().filter(func(id): return not pl.talismans.has(id))
	var at := e.global_position
	# 18.12. (Max, Video): der Fund fliegt aus dem Boss, schwebt im Licht seiner Seltenheit und wird eingesammelt (LootDrop)
	if not open.is_empty() and randf() < 0.5:
		var tid: String = open[randi() % open.size()]
		LootDrop.drop(e.get_parent(), at, Color(1.0, 0.68, 0.28), "Talisman", "talisman", func() -> String:
			pl.gain_talisman(tid)
			return TalismanData.name_of(tid))
	else:
		var rid := RuneData.random_of_tier(2 if mini > 0 else 3)
		LootDrop.drop(e.get_parent(), at, Color(0.72, 0.8, 0.95) if mini > 0 else Color(0.85, 0.12, 0.08),
				"Rune" if mini > 0 else "Rare Rune", "rune", func() -> String:
			pl.add_rune(rid)
			Sfx.play("pickup", 0.0, 0.0)
			return RuneData.name_of(rid))
