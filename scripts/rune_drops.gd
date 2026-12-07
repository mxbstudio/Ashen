## Beute (28. Chat, Wunsch Max): Runen und Talismane gibt es nur noch selten von Bossen.
## - Rottenführer (kleiner Boss): Config.loot_mini_chance (25 %) · Nacht-Bosse und Hauptmann: Config.loot_boss_chance (50 %)
## - Treffer: entweder ein noch nicht gefundener Talisman oder eine Rune (Rottenführer mittel, große Bosse selten)
## - normale Gegner und Verlorene lassen nichts fallen
## Runen am Boden (rune_pickup.gd) gibt es weiter für alte Spielstände; spawn_pickup bleibt dafür.
class_name RuneDrops
extends RefCounted

const PickupScript := preload("res://scripts/rune_pickup.gd")


static func on_enemy_died(e: Node3D) -> void:
	if not e.is_in_group("boss"):
		return
	var pl := e.get_tree().get_first_node_in_group("player")
	if pl == null or not pl.has_method("add_rune"):
		return
	var mini := int(e.get("mini")) if e.get("mini") != null else 0
	if randf() >= (Config.loot_mini_chance if mini > 0 else Config.loot_boss_chance):
		return
	var from := "dem Rottenführer" if mini > 0 else (
			"dem Hauptmann" if int(e.get("tier")) == 0 else str(e.get("boss_name")).replace("Der ", "dem ").replace("Die ", "der "))
	var open := TalismanData.DEFS.keys().filter(func(id): return not pl.talismans.has(id))
	if not open.is_empty() and randf() < 0.5:
		pl.find_talisman(from)
	else:
		pl.add_rune(RuneData.random_of_tier(2 if mini > 0 else 3), from)


static func spawn_pickup(parent: Node, id: String, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.set_script(PickupScript)
	p.rune_id = id
	parent.add_child(p)
	p.global_position = Vector3(pos.x, 0.0, pos.z)
	return p
