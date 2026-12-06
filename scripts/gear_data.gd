## Ausrüstungsplätze des Helden (Wunsch Max, achter Chat): Kopf, Torso, Waffe, Handschuhe, Beine, Schuhe.
## Je Platz ein Teil, das man im Menü „Talente“ bei der passenden Werkstatt bestellt. Die Werkstatt fertigt
## bestellte Teile vor ihrer üblichen Ware; liegt das Teil im Lager, legt der Held es an.
## Runen (später) sollen in diese Teile eingesetzt werden – siehe FORTSCHRITT „Für eine spätere Etappe gemerkt“.
class_name GearData
extends RefCounted

const SLOTS := ["kopf", "torso", "waffe", "handschuhe", "beine", "schuhe"]
const SLOT_NAMES := {"kopf": "Kopf", "torso": "Torso", "waffe": "Waffe", "handschuhe": "Handschuhe",
		"beine": "Beine", "schuhe": "Schuhe"}
## Je Platz: Name des Teils, Werkstatt, Zutaten, Wirkung (hp = Leben, dmg = Schaden-Anteil, haste = Angriffszeit-Anteil,
## speed = Laufgeschwindigkeit-Anteil). Die Zahlen stehen in config.gd (gear_…), damit sie im Werte-Menü einstellbar sind.
const DEFS := {
	"kopf": {"name": "Helm", "shop": "smithy", "in": {"eisen": 3, "holzkohle": 1}, "effect": "hp"},
	"torso": {"name": "Kettenhemd", "shop": "smithy", "in": {"eisen": 4, "holzkohle": 1, "stoff": 2}, "effect": "hp"},
	"waffe": {"name": "Schwert", "shop": "smithy", "in": {"eisen": 3, "holzkohle": 2, "leder": 1}, "effect": "dmg"},
	"handschuhe": {"name": "Lederhandschuhe", "shop": "smithy", "in": {"leder": 2, "stoff": 1}, "effect": "haste"},
	"beine": {"name": "Beinschienen", "shop": "smithy", "in": {"eisen": 3, "holzkohle": 1, "leder": 1}, "effect": "hp"},
	"schuhe": {"name": "Lederstiefel", "shop": "smithy", "in": {"leder": 3}, "effect": "speed"},
}
const SHOP_NAMES := {"smithy": "Schmiede", "tannery": "Gerberei"}   # 23. Chat: alles kommt aus der Schmiede (Werkstatt ab Stufe 2)
## Ausrüstung für Patrouillen und Wachen (Wunsch Max, 15. Chat): Ware im Lager, bestellt im Menü „Talente →
## Ausrüstung & Runen“. Patrouillen nehmen sich, was da ist; Wachen am Tor, was übrig ist.
const WATCH := {
	"wachhelm": {"name": "Wachhelm", "shop": "smithy", "in": {"eisen": 2, "holzkohle": 1}},
	"schild": {"name": "Schild", "shop": "smithy", "in": {"bretter": 3, "eisen": 1}},
	"lederwams": {"name": "Lederwams", "shop": "smithy", "in": {"leder": 2}},
}


static func watch_effect_text(g: String) -> String:
	match g:
		"wachhelm": return "+%d Leben" % int(Config.watch_helm_hp)
		"schild": return "−%d %% Schaden" % roundi(Config.watch_shield_block * 100)
		"lederwams": return "+%d Leben" % int(Config.watch_vest_hp)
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
		"kopf": return Config.gear_helm_hp
		"torso": return Config.gear_chest_hp
		"beine": return Config.gear_legs_hp
		"waffe": return Config.gear_sword_damage
		"handschuhe": return Config.gear_gloves_haste
		"schuhe": return Config.gear_boots_speed
	return 0.0


## „+25 Leben“, „+20 % Schaden“ …
static func effect_text(slot: String) -> String:
	var v := value(slot)
	match DEFS[slot]["effect"]:
		"hp": return "+%d Leben" % int(v)
		"dmg": return "+%d %% Schaden" % roundi(v * 100)
		"haste": return "−%d %% Angriffszeit" % roundi(v * 100)
		"speed": return "+%d %% Laufgeschwindigkeit" % roundi(v * 100)
	return ""


## „3 Eisen + 1 Holzkohle“
static func cost_text(slot: String) -> String:
	var parts := []
	var d: Dictionary = DEFS[slot]["in"]
	for g in d:
		parts.append("%d %s" % [d[g], Goods.name_of(g)])
	return " + ".join(parts)
