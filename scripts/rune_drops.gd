## Beute (28. Chat, Wunsch Max): Runen und Talismane von Bossen; 19.12.: Talismane öfter, auch von Verlorenen.
## - Rottenführer (kleiner Boss): Config.loot_mini_chance (40 %) · Nacht-Bosse und Hauptmann: Config.loot_boss_chance (75 %)
## - Treffer: entweder ein noch nicht gefundener Talisman oder eine Rune (Rottenführer mittel, große Bosse selten)
## - 19.12. (Max): Talismane sind die eigentliche Beute – sie fallen öfter (Config.loot_talisman_share), und auch
##   Verlorene lassen mit Config.loot_lost_talisman einen noch nicht gefundenen Talisman fallen. Sonst nichts von normalen Gegnern.
class_name RuneDrops
extends RefCounted

const LostScript := preload("res://scripts/enemies/lost.gd")


static func on_enemy_died(e: Node3D) -> void:
	var pl := e.get_tree().get_first_node_in_group("player")
	if pl == null or not pl.has_method("add_rune"):
		return
	if e.get_script() == LostScript:
		if randf() < Config.loot_lost_talisman:
			_drop_talisman(e, pl)
		return
	if not e.is_in_group("boss"):
		return
	var mini := int(e.get("mini")) if e.get("mini") != null else 0
	if randf() >= (Config.loot_mini_chance if mini > 0 else Config.loot_boss_chance):
		return
	var from := "the Pack Leader" if mini > 0 else (
			"the Captain" if int(e.get("tier")) == 0 else str(e.get("boss_name")).replace("The ", "the ").replace("The ", "the "))
	var at := e.global_position
	# 18.12. (Max, Video): der Fund fliegt aus dem Boss, schwebt im Licht seiner Seltenheit und wird eingesammelt (LootDrop)
	if randf() < Config.loot_talisman_share and _drop_talisman(e, pl):
		pass
	else:
		var rid := RuneData.random_of_tier(2 if mini > 0 else 3)
		LootDrop.drop(e.get_parent(), at, Color(0.72, 0.8, 0.95) if mini > 0 else Color(0.85, 0.12, 0.08),
				"Rune" if mini > 0 else "Rare Rune", "rune", func() -> String:
			pl.add_rune(rid)
			Sfx.play("pickup", 0.0, 0.0)
			return RuneData.name_of(rid))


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
