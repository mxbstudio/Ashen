## Die Güter der Mauer (Etappe 2): nur Daten, keine Logik.
## Jedes Gut hat eine Kennung (für Code und Speicherstand), einen Anzeigenamen, eine Gruppe,
## eine Farbe (für Kisten, die Träger später tragen) und die Ausbaustufe, ab der es eine Rolle spielt.
## Nahrung: "satt" = so viel zählt eine Einheit beim Essen (Getreide sättigt, Vielfalt gibt später einen Bonus).
## Das Lager selbst steht in fortress.gd (stock).
class_name Goods
extends RefCounted

## Reihenfolge = Reihenfolge in der Lager-Anzeige.
const GROUPS := ["Building", "Food", "Crafts", "Arms & Supplies"]

const DEFS := {
	# Bau
	"holz": {"name": "Wood", "group": "Building", "stage": 1, "color": Color(0.5, 0.32, 0.18)},
	"bretter": {"name": "Planks", "group": "Building", "stage": 1, "color": Color(0.7, 0.52, 0.3)},
	"stein": {"name": "Stone", "group": "Building", "stage": 1, "color": Color(0.6, 0.6, 0.65)},
	# Nahrung
	"getreide": {"name": "Grain", "group": "Food", "stage": 1, "color": Color(0.85, 0.75, 0.4)},   # roh nicht essbar (Max): Kochstelle macht Brei
	"pilze": {"name": "Mushrooms", "group": "Food", "stage": 1, "color": Color(0.45, 0.85, 0.75), "food": true},
	"fisch": {"name": "Fish", "group": "Food", "stage": 1, "color": Color(0.55, 0.65, 0.75), "food": true},
	"eier": {"name": "Eggs", "group": "Food", "stage": 2, "color": Color(0.95, 0.92, 0.85), "food": true},
	"gemuese": {"name": "Vegetables", "group": "Food", "stage": 2, "color": Color(0.45, 0.7, 0.3), "food": true},
	"brei": {"name": "Porridge", "group": "Food", "stage": 1, "color": Color(0.9, 0.85, 0.7), "food": true},
	"milch": {"name": "Milk", "group": "Food", "stage": 3, "color": Color(0.95, 0.95, 0.95), "food": true},
	"brot": {"name": "Bread", "group": "Food", "stage": 4, "color": Color(0.75, 0.5, 0.25), "food": true},
	"bier": {"name": "Ale", "group": "Food", "stage": 4, "color": Color(0.8, 0.6, 0.2), "food": true},
	"fleisch": {"name": "Meat", "group": "Food", "stage": 3, "color": Color(0.75, 0.3, 0.3), "food": true},
	"obst": {"name": "Fruit", "group": "Food", "stage": 8, "color": Color(0.85, 0.3, 0.25), "food": true},   # Obstgarten
	# Handwerk
	"talg": {"name": "Tallow", "group": "Crafts", "stage": 1, "color": Color(0.86, 0.8, 0.66)},   # 2.1.: tropft aus Gegnern, füllt die Laternen (lantern_road.gd)
	"werkzeug": {"name": "Tools", "group": "Crafts", "stage": 1, "color": Color(0.55, 0.55, 0.6)},
	"holzkohle": {"name": "Charcoal", "group": "Crafts", "stage": 5, "color": Color(0.15, 0.15, 0.15)},
	"eisenerz": {"name": "Iron Ore", "group": "Crafts", "stage": 5, "color": Color(0.5, 0.35, 0.3)},
	"eisen": {"name": "Iron", "group": "Crafts", "stage": 5, "color": Color(0.45, 0.47, 0.52)},
	"stoff": {"name": "Cloth", "group": "Crafts", "stage": 6, "color": Color(0.6, 0.5, 0.7)},
	"haeute": {"name": "Hides", "group": "Crafts", "stage": 6, "color": Color(0.6, 0.45, 0.35)},
	"leder": {"name": "Leather", "group": "Crafts", "stage": 6, "color": Color(0.5, 0.3, 0.18)},
	"asche": {"name": "Ash", "group": "Crafts", "stage": 1, "color": Color(0.42, 0.4, 0.38)},   # 16.12. Aschefänger: Formen kaufen oder Erbe
	"schwarzglas": {"name": "Black Glass", "group": "Crafts", "stage": 1, "color": Color(0.24, 0.2, 0.3)},   # 24.12.: nur aus der Gruft, für die Laterne
	"herz": {"name": "Ember Heart", "group": "Crafts", "stage": 1, "color": Color(1.0, 0.32, 0.08)},   # 26.12.: aus Nacht-Bossen, für die vierte Stufe
	# Waffen & Versorgung
	"boegen": {"name": "Bows", "group": "Arms & Supplies", "stage": 1, "color": Color(0.55, 0.35, 0.18)},
	"ruestung": {"name": "Gear", "group": "Arms & Supplies", "stage": 5, "color": Color(0.5, 0.52, 0.58)},   # für den Held
	"wachhelm": {"name": "Watch Helms", "group": "Arms & Supplies", "stage": 5, "color": Color(0.55, 0.57, 0.62)},   # 15. Chat: für Patrouillen/Wachen
	"schild": {"name": "Shields", "group": "Arms & Supplies", "stage": 5, "color": Color(0.6, 0.45, 0.28)},
	"lederwams": {"name": "Leather Jerkins", "group": "Arms & Supplies", "stage": 6, "color": Color(0.45, 0.3, 0.2)},
	"speere": {"name": "Spears", "group": "Arms & Supplies", "stage": 2, "color": Color(0.6, 0.55, 0.45)},
	"pfeile": {"name": "Arrows", "group": "Arms & Supplies", "stage": 1, "color": Color(0.7, 0.6, 0.45)},
	"heilkraeuter": {"name": "Healing Herbs", "group": "Arms & Supplies", "stage": 1, "color": Color(0.4, 0.75, 0.4)},
}

## In dieser Reihenfolge wird gegessen: zuerst, was verdirbt, Brei und Brot zuletzt.
## Getreide ist roh keine Nahrung (Max, Etappe 5): erst die Kochstelle macht Brei daraus (später Brot, Bier).
const EAT_ORDER := ["pilze", "fisch", "obst", "eier", "milch", "gemuese", "fleisch", "brei", "brot", "bier"]

## 28. Chat (Wunsch Max, Verschlanken): alle Speisen sättigen gleich. Abwechslung gibt einen kleinen
## Energie-Bonus (resident.routine._eat, Config.diet_energy). Bier sättigt wenig, hebt aber die Stimmung.
const FOOD_EFFECT := {"bier": [0.5, 0.0]}


static func satiety_of(id: String) -> float:
	return FOOD_EFFECT.get(id, [1.0, 0.0])[0]


static func energy_of(id: String) -> float:
	return FOOD_EFFECT.get(id, [1.0, 0.0])[1]


## Etappe 9: Diese Güter verderben langsam im Lager (Config.spoil_per_day).
const SPOILS := ["fleisch", "milch", "fisch", "obst"]

## Alte Namen aus Aschen (wood/food/stone) -> Gut. "food" landet als Pilze im Lager (Pilzkeller, Sammler).
const LEGACY := {"wood": "holz", "food": "pilze", "stone": "stein"}


static func name_of(id: String) -> String:
	return "Bone" if id == "holz" and Run.treeless() else DEFS.get(id, {}).get("name", id)


static func is_food(id: String) -> bool:
	return DEFS.get(id, {}).get("food", false)


static func color_of(id: String) -> Color:
	return DEFS.get(id, {}).get("color", Color(0.6, 0.5, 0.4))


## Alle Güter einer Gruppe, in der Reihenfolge von DEFS.
static func in_group(group: String) -> Array:
	var out := []
	for id in DEFS:
		if DEFS[id]["group"] == group:
			out.append(id)
	return out
