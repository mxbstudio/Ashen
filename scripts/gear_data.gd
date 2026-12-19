## Ausrüstungsplätze des Helden (Wunsch Max, achter Chat; 19.12. verschlankt auf drei): Waffe, Rüstung, Stiefel.
## Je Platz ein Teil, das man im Menü „Talente“ bei der passenden Werkstatt bestellt. Die Werkstatt fertigt
## bestellte Teile vor ihrer üblichen Ware; liegt das Teil im Lager, legt der Held es an.
## Runen (später) sollen in diese Teile eingesetzt werden – siehe FORTSCHRITT „Für eine spätere Etappe gemerkt“.
class_name GearData
extends RefCounted

const SLOTS := ["waffe", "torso", "schuhe"]
const SLOT_NAMES := {"waffe": "Weapon", "torso": "Armor", "schuhe": "Boots"}
## Je Platz: Name des Teils, Werkstatt, Zutaten, Wirkung (hp = Leben, dmg = Schaden-Anteil, speed = Laufgeschwindigkeit-Anteil). Die Zahlen stehen in config.gd (gear_…), damit sie im Werte-Menü einstellbar sind.
const DEFS := {
	"waffe": {"name": "Sword", "shop": "smithy", "in": {"eisen": 3, "holzkohle": 2, "leder": 1}, "effect": "dmg"},
	"torso": {"name": "Mail Armor", "shop": "smithy", "in": {"eisen": 6, "holzkohle": 2, "stoff": 2, "leder": 1}, "effect": "hp"},
	"schuhe": {"name": "Leather Boots", "shop": "smithy", "in": {"leder": 3}, "effect": "speed"},
}
const SHOP_NAMES := {"smithy": "Smithy"}   # 23. Chat: alles kommt aus der Schmiede (Werkstatt ab Stufe 2)
## Ausrüstung für die Wachen am Tor (Wunsch Max, 15. Chat): Ware im Lager, bestellt im Menü „Talente →
## Ausrüstung & Runen“.
const WATCH := {
	"wachhelm": {"name": "Watch Helm", "shop": "smithy", "in": {"eisen": 2, "holzkohle": 1}},
	"schild": {"name": "Shield", "shop": "smithy", "in": {"bretter": 3, "eisen": 1}},
	"lederwams": {"name": "Leather Jerkin", "shop": "smithy", "in": {"leder": 2}},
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


## Wert der Wirkung (aus dem Werte-Menü).
static func value(slot: String) -> float:
	match slot:
		"torso": return Config.gear_armor_hp
		"waffe": return Config.gear_sword_damage
		"schuhe": return Config.gear_boots_speed
	return 0.0


## „+25 Leben“, „+20 % Schaden“ …
static func effect_text(slot: String) -> String:
	var v := value(slot)
	match DEFS[slot]["effect"]:
		"hp": return "+%d health" % int(v)
		"dmg": return "+%d %% damage" % roundi(v * 100)
		"speed": return "+%d %% move speed" % roundi(v * 100)
	return ""


## „3 Eisen + 1 Holzkohle“
static func cost_text(slot: String) -> String:
	var parts := []
	var d: Dictionary = DEFS[slot]["in"]
	for g in d:
		parts.append("%d %s" % [d[g], Goods.name_of(g)])
	return " + ".join(parts)
