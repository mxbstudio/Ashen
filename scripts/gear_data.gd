## Das Schwert des Helden: bestellt im Menü „Gear“, die Schmiede fertigt es vor ihrer üblichen Ware; liegt es im Lager,
## legt der Held es an. Seine Rüstung macht er selbst (armor_data.gd). Glutrunen sitzen im Stab (runes.gd).
## Dazu die Ausrüstung der Wachen.
class_name GearData
extends RefCounted

const DEFS := {
	"waffe": {"name": "Sword", "in": {"eisen": 2, "holzkohle": 2}},
}
## Ausrüstung für die Wachen am Tor (Wunsch Max, 15. Chat): Ware im Lager. Die Schmiede fertigt sie seit 26.12. von
## selbst, in dieser Reihenfolge, sobald jede Wache einen Speer hat (defense.guards_need).
const WATCH := {
	"wachhelm": {"name": "Watch Helm", "in": {"eisen": 2, "holzkohle": 1}},
	"schild": {"name": "Shield", "in": {"bretter": 3, "eisen": 1}},
	"lederwams": {"name": "Leather Jerkin", "in": {"leder": 2}},
}


static func watch_effect_text(g: String) -> String:
	match g:
		"wachhelm": return "+%d health" % int(Config.watch_helm_hp)
		"schild": return "−%d %% damage" % roundi(Config.watch_shield_block * 100)
		"lederwams": return "+%d health" % int(Config.watch_vest_hp)
	return ""


static func watch_cost_text(g: String) -> String:
	var parts := []
	var d: Dictionary = WATCH[g]["in"]
	for k in d:
		parts.append("%d %s" % [d[k], Goods.name_of(k)])
	return " + ".join(parts)


static func effect_text() -> String:
	return "+%d %% damage" % roundi(Config.gear_sword_damage * 100)


## „3 Eisen + 1 Holzkohle“
static func cost_text(slot: String) -> String:
	var parts := []
	var d: Dictionary = DEFS[slot]["in"]
	for g in d:
		parts.append("%d %s" % [d[g], Goods.name_of(g)])
	return " + ".join(parts)
