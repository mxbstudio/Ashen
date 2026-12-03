## Woher die Runen kommen (Wunsch Max, zehnter Chat):
## - jeder besiegte Gegner: kleine Chance (Config.rune_drop_chance) – die Rune liegt am Boden und leuchtet,
##   der Held hebt sie auf, wenn er darüber läuft (rune_pickup.gd, bleibt im Spielstand)
## - Rottenführer: 1 mittlere Rune · Nacht-Boss: 1 seltene + 1 mittlere · Hauptmann in der Arena: 1 seltene
## - Ruine repariert: 1 häufige Rune (fortress.gd)
## - Runensteine draußen vor der Mauer (rune_stone.gd), darunter die verborgenen Runen
class_name RuneDrops
extends RefCounted

const PickupScript := preload("res://scripts/rune_pickup.gd")


static func on_enemy_died(e: Node3D) -> void:
	var pl := e.get_tree().get_first_node_in_group("player")
	if pl == null or not pl.has_method("add_rune"):
		return
	if e.is_in_group("boss"):
		var t := int(e.get("tier"))
		var mini := int(e.get("mini")) if e.get("mini") != null else 0
		var from := str(e.get("boss_name")).replace("Der ", "dem ").replace("Die ", "der ")
		if mini > 0:
			pl.add_rune(RuneData.random_of_tier(2), "dem Rottenführer")
		elif t >= 1:
			pl.add_rune(RuneData.random_of_tier(3), from)
			pl.add_rune(RuneData.random_of_tier(2), from)
		else:
			pl.add_rune(RuneData.random_of_tier(3), from)
		return
	if randf() < Config.rune_drop_chance:
		var id := RuneData.random_of_tier(2 if randf() < Config.rune_drop_mid_chance else 1)
		spawn_pickup(e.get_tree().current_scene, id, e.global_position)


static func spawn_pickup(parent: Node, id: String, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.set_script(PickupScript)
	p.rune_id = id
	parent.add_child(p)
	p.global_position = Vector3(pos.x, 0.0, pos.z)
	return p
