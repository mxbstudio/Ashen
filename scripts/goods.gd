## Die Güter der Mauer (Etappe 2): nur Daten, keine Logik.
## Jedes Gut hat eine Kennung (für Code und Speicherstand), einen Anzeigenamen, eine Gruppe,
## eine Farbe (für Kisten, die Träger später tragen) und die Ausbaustufe, ab der es eine Rolle spielt.
## Nahrung: "satt" = so viel zählt eine Einheit beim Essen (Getreide sättigt, Vielfalt gibt später einen Bonus).
## Das Lager selbst steht in fortress.gd (stock).
class_name Goods
extends RefCounted

## Reihenfolge = Reihenfolge in der Lager-Anzeige.
const GROUPS := ["Bau", "Nahrung", "Landwirtschaft", "Handwerk", "Waffen & Versorgung"]

const DEFS := {
	# Bau
	"holz": {"name": "Holz", "group": "Bau", "stage": 1, "color": Color(0.5, 0.32, 0.18)},
	"bretter": {"name": "Bretter", "group": "Bau", "stage": 1, "color": Color(0.7, 0.52, 0.3)},
	"stein": {"name": "Stein", "group": "Bau", "stage": 1, "color": Color(0.6, 0.6, 0.65)},
	"lehm": {"name": "Lehm", "group": "Bau", "stage": 3, "color": Color(0.55, 0.38, 0.25)},
	# Nahrung
	"getreide": {"name": "Getreide", "group": "Nahrung", "stage": 1, "color": Color(0.85, 0.75, 0.4)},   # roh nicht essbar (Max): Kochstelle macht Brei
	"pilze": {"name": "Pilze", "group": "Nahrung", "stage": 1, "color": Color(0.45, 0.85, 0.75), "food": true},
	"fisch": {"name": "Fisch", "group": "Nahrung", "stage": 1, "color": Color(0.55, 0.65, 0.75), "food": true},
	"eier": {"name": "Eier", "group": "Nahrung", "stage": 2, "color": Color(0.95, 0.92, 0.85), "food": true},
	"gemuese": {"name": "Gemüse", "group": "Nahrung", "stage": 2, "color": Color(0.45, 0.7, 0.3), "food": true},
	"brei": {"name": "Brei", "group": "Nahrung", "stage": 1, "color": Color(0.9, 0.85, 0.7), "food": true},
	"milch": {"name": "Milch", "group": "Nahrung", "stage": 3, "color": Color(0.95, 0.95, 0.95), "food": true},
	"brot": {"name": "Brot", "group": "Nahrung", "stage": 4, "color": Color(0.75, 0.5, 0.25), "food": true},
	"bier": {"name": "Bier", "group": "Nahrung", "stage": 4, "color": Color(0.8, 0.6, 0.2), "food": true},
	"fleisch": {"name": "Fleisch", "group": "Nahrung", "stage": 3, "color": Color(0.75, 0.3, 0.3), "food": true},
	"raeucherfleisch": {"name": "Räucherfleisch", "group": "Nahrung", "stage": 6, "color": Color(0.55, 0.25, 0.18), "food": true},
	"kaese": {"name": "Käse", "group": "Nahrung", "stage": 6, "color": Color(0.95, 0.8, 0.35), "food": true},
	"honig": {"name": "Honig", "group": "Nahrung", "stage": 7, "color": Color(0.95, 0.7, 0.15), "food": true},
	"obst": {"name": "Obst", "group": "Nahrung", "stage": 8, "color": Color(0.85, 0.3, 0.25), "food": true},   # Obstgarten
	"mehl": {"name": "Mehl", "group": "Nahrung", "stage": 7, "color": Color(0.97, 0.95, 0.9)},   # aus der Wassermühle, fürs Backhaus
	# Landwirtschaft
	"saatgut": {"name": "Saatgut", "group": "Landwirtschaft", "stage": 2, "color": Color(0.7, 0.6, 0.3)},
	"garben": {"name": "Garben", "group": "Landwirtschaft", "stage": 2, "color": Color(0.88, 0.72, 0.3)},   # Ernte vom Feld, die Scheune drischt sie
	"heu": {"name": "Heu", "group": "Landwirtschaft", "stage": 3, "color": Color(0.8, 0.75, 0.35)},
	"mist": {"name": "Mist", "group": "Landwirtschaft", "stage": 3, "color": Color(0.35, 0.28, 0.2)},   # aus den Ställen, düngt die Felder
	"pflug": {"name": "Pflug", "group": "Landwirtschaft", "stage": 3, "color": Color(0.5, 0.45, 0.4)},   # mit Ochsen: Felder schneller
	# Handwerk
	"werkzeug": {"name": "Werkzeug", "group": "Handwerk", "stage": 1, "color": Color(0.55, 0.55, 0.6)},
	"holzkohle": {"name": "Holzkohle", "group": "Handwerk", "stage": 5, "color": Color(0.15, 0.15, 0.15)},
	"eisenerz": {"name": "Eisenerz", "group": "Handwerk", "stage": 5, "color": Color(0.5, 0.35, 0.3)},
	"eisen": {"name": "Eisen", "group": "Handwerk", "stage": 5, "color": Color(0.45, 0.47, 0.52)},
	"salz": {"name": "Salz", "group": "Handwerk", "stage": 6, "color": Color(0.95, 0.95, 1.0)},
	"flachs": {"name": "Flachs", "group": "Handwerk", "stage": 6, "color": Color(0.6, 0.7, 0.45)},
	"wolle": {"name": "Wolle", "group": "Handwerk", "stage": 6, "color": Color(0.9, 0.88, 0.8)},
	"stoff": {"name": "Stoff", "group": "Handwerk", "stage": 6, "color": Color(0.6, 0.5, 0.7)},
	"haeute": {"name": "Häute", "group": "Handwerk", "stage": 6, "color": Color(0.6, 0.45, 0.35)},
	"leder": {"name": "Leder", "group": "Handwerk", "stage": 6, "color": Color(0.5, 0.3, 0.18)},
	"muehlstein": {"name": "Mühlsteine", "group": "Handwerk", "stage": 7, "color": Color(0.5, 0.5, 0.5)},
	"toepfe": {"name": "Töpfe", "group": "Handwerk", "stage": 8, "color": Color(0.72, 0.42, 0.28)},   # Töpferei: Vorräte verderben langsamer
	# Waffen & Versorgung
	"boegen": {"name": "Bögen", "group": "Waffen & Versorgung", "stage": 1, "color": Color(0.55, 0.35, 0.18)},
	"ruestung": {"name": "Ausrüstung", "group": "Waffen & Versorgung", "stage": 5, "color": Color(0.5, 0.52, 0.58)},   # für den Held
	"wachhelm": {"name": "Wachhelme", "group": "Waffen & Versorgung", "stage": 5, "color": Color(0.55, 0.57, 0.62)},   # 15. Chat: für Patrouillen/Wachen
	"schild": {"name": "Schilde", "group": "Waffen & Versorgung", "stage": 5, "color": Color(0.6, 0.45, 0.28)},
	"lederwams": {"name": "Lederwämser", "group": "Waffen & Versorgung", "stage": 6, "color": Color(0.45, 0.3, 0.2)},
	"speere": {"name": "Speere", "group": "Waffen & Versorgung", "stage": 2, "color": Color(0.6, 0.55, 0.45)},
	"laterne": {"name": "Laternen", "group": "Waffen & Versorgung", "stage": 5, "color": Color(0.35, 0.33, 0.25)},   # Schmiede, für die Fackeln
	"pfeile": {"name": "Pfeile", "group": "Waffen & Versorgung", "stage": 1, "color": Color(0.7, 0.6, 0.45)},
	"heilkraeuter": {"name": "Heilkräuter", "group": "Waffen & Versorgung", "stage": 1, "color": Color(0.4, 0.75, 0.4)},
	"traenke": {"name": "Heiltränke", "group": "Waffen & Versorgung", "stage": 3, "color": Color(0.85, 0.25, 0.3)},   # Alchemist, für den Held
	# 22. Chat: weitere Tränke vom Alchemisten für den Held
	"honigtrank": {"name": "Honigtränke", "group": "Waffen & Versorgung", "stage": 7, "color": Color(0.95, 0.7, 0.2)},
	"lichttrank": {"name": "Lichttränke", "group": "Waffen & Versorgung", "stage": 5, "color": Color(0.95, 0.95, 0.6)},
	"kampftrank": {"name": "Kampftränke", "group": "Waffen & Versorgung", "stage": 4, "color": Color(0.75, 0.3, 0.9)},
}

## In dieser Reihenfolge wird gegessen: zuerst, was verdirbt oder wenig wert ist, Getreide (Grundnahrung) zuletzt.
## Getreide ist roh keine Nahrung (Max, Etappe 5): erst die Kochstelle macht Brei daraus (später Brot, Bier).
## Etappe 9: Was verdirbt (Fleisch, Milch, Fisch), wird zuerst gegessen – Haltbares (Käse, Räucherfleisch) zuletzt.
const EAT_ORDER := ["pilze", "fisch", "obst", "eier", "milch", "gemuese", "fleisch", "honig", "brei", "brot", "kaese",
		"raeucherfleisch", "bier"]

## Wirkung der Sorten (Wunsch Max, neunter Chat): [Sättigung als Vielfaches von Config.meal_satiety, Energie sofort].
## Besonderheiten (Gemüse heilt, Milch lässt Kinder wachsen, Honig hebt die Stimmung) stehen in resident._eat().
const FOOD_EFFECT := {
	"pilze": [0.8, 0.0], "brei": [1.0, 5.0], "gemuese": [0.9, 5.0], "obst": [0.7, 15.0], "eier": [0.9, 10.0],
	"fisch": [1.0, 10.0], "milch": [0.8, 5.0], "fleisch": [1.4, 15.0], "brot": [1.3, 10.0], "kaese": [1.3, 10.0],
	"raeucherfleisch": [1.6, 20.0], "honig": [0.6, 25.0], "bier": [0.5, 0.0],
}


static func satiety_of(id: String) -> float:
	return FOOD_EFFECT.get(id, [1.0, 0.0])[0]


static func energy_of(id: String) -> float:
	return FOOD_EFFECT.get(id, [1.0, 0.0])[1]


## Etappe 9: Diese Güter verderben langsam im Lager (Config.spoil_per_day) – Salz macht sie haltbar.
const SPOILS := ["fleisch", "milch", "fisch", "obst"]   # Stufe 8: Obst auch; Töpfe bremsen das Verderben

## Alte Namen aus Aschen (wood/food/stone) -> Gut. "food" landet als Pilze im Lager (Pilzkeller, Sammler).
const LEGACY := {"wood": "holz", "food": "pilze", "stone": "stein"}


static func name_of(id: String) -> String:
	return DEFS.get(id, {}).get("name", id)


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
