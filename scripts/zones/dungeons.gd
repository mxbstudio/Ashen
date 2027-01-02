## Die Dungeons (1.1., Max: je Art Angriffswelle ein Dungeon, unten das Portal, aus dem sie kommt). Schlüssel = Nachtart (NightData).
## Entwurf: https://claude.ai/artifact/6MJPpoJYAn7yfBoAjPkrfw. Was darin geschieht: zones/gruft.gd, Räume: look/gruft_raum.gd.
## - mark = Wegmarke, neben der der Eingang liegt ("" = vor dem Tor), floors = Etagen bis zum Portal, dahinter die Monsterwelt
## - rooms/packs je Etage: Räume, die vorkommen, und Gruppen, eine davon je Raum
## - flood: schwarzes Wasser (zones/flut.gd), thieves: so viele Krähen je Etage stehlen das Licht (enemies/rook.gd)
## - guard = Wächter vor dem Portal ("" = die letzte Gruppe), boss/rank = Endboss der Monsterwelt, chosen = wer dort in der Armee aufragt
## - pays = was das geschlossene Portal hergibt (soviel wie die nächsten zwei Belagerungen), air = Farbe der Finsternis und des Dunstes
class_name Dungeons

const DEFS := {
	"march": {"name": "The Ossuary", "mark": "", "floors": 3,
		"rooms": [["vigil", "nave", "ashfall", "gibbets", "guard"], ["vigil", "nave", "ashfall", "gibbets", "guard", "well", "span"],
				["nave", "gibbets", "guard", "well", "span"]],
		"packs": [[["crawler", "crawler", "crawler"], ["lost"], ["crawler", "crawler", "lost"]],
				[["crawler", "crawler", "crawler", "slinger"], ["lost", "lost"], ["shieldbearer", "crawler", "crawler"], ["lighteater", "crawler", "crawler"]],
				[["shieldbearer", "slinger", "crawler"], ["lost", "lost", "crawler"], ["shieldbearer", "lost"], ["lighteater", "lost"]]],
		"guard": true, "boss": preload("res://scripts/enemies/grabwaechter.gd"), "rank": "He would not stay dead", "chosen": "schild",
		"wave": "The March", "rule": "The warden is stone from the front. Strike him from behind.",
		"pays": {"eisen": 12, "haeute": 8}, "air": [Color(0.011, 0.013, 0.014), Color(0.078, 0.088, 0.086)]},
	"lost": {"name": "The Drowned Nave", "mark": "stones", "floors": 3, "flood": true,
		"rooms": [["choir", "nave", "vigil", "gibbets", "guard"], ["choir", "nave", "vigil", "gibbets", "guard"], ["choir", "nave", "gibbets", "guard", "vigil"]],
		"packs": [[["drowned", "drowned", "drowned"], ["drowned", "drowned"]],
				[["drowned", "drowned", "drowned"], ["lost", "drowned", "drowned"]],
				[["drowned", "drowned", "drowned", "drowned"], ["lost", "lost", "drowned"]]],
		"boss": preload("res://scripts/enemies/choirmaster.gd"), "rank": "He conducts the drowned", "chosen": "koloss",
		"wave": "The Lost", "rule": "Every step makes rings. Whom they reach, he rises. Stand still, and nobody hears you.",
		"pays": {"eisen": 12, "stoff": 12}, "air": [Color(0.006, 0.012, 0.017), Color(0.052, 0.082, 0.094)]},
	"crows": {"name": "The Rookery", "mark": "crowtree", "floors": 3, "thieves": [2, 3, 3],
		"rooms": [["roost", "gibbets", "guard", "ashfall", "span"], ["roost", "gibbets", "guard", "well", "span"], ["roost", "gibbets", "guard", "well", "span"]],
		"packs": [[["crawler", "crawler", "crawler"], ["slinger", "crawler"]],
				[["slinger", "slinger", "crawler"], ["crawler", "crawler", "crawler", "crawler"]],
				[["slinger", "slinger", "crawler", "crawler"], ["lost", "slinger", "crawler"]]],
		"boss": preload("res://scripts/enemies/rook_mother.gd"), "rank": "She is all of them", "chosen": "",
		"wave": "The Crows", "rule": "The crows carry your light away. Kill them, and you see again.",
		"pays": {"haeute": 12, "holzkohle": 16}, "air": [Color(0.012, 0.012, 0.013), Color(0.090, 0.090, 0.092)]},
}


## Der Eingang: neben der Wegmarke, im Bild rechts davon.
static func mouth(id: String) -> Vector3:
	for m in Wegmarken.MARKS:
		if m[3] == DEFS[id]["mark"]:
			return m[2] + Vector3(8.5, 0, -8.5)
	return Vector3(0, 0, -76)


## Welcher Dungeon liegt an dieser Wegmarke ("" = keiner)?
static func at_mark(mark: String) -> String:
	for id in DEFS:
		if DEFS[id]["mark"] == mark:
			return id
	return ""


## Hält ein offenes Portal diesen Ort im Nichts fest (der Eingang bleibt auf einem Grat erreichbar)?
static func anchored(mark: String) -> bool:
	return at_mark(mark) != "" and not Gruft.is_shut(at_mark(mark))


## Verschlungener Ort mit offenem Portal: Seine Welle wird stärker.
static func adrift(id: String) -> bool:
	return DEFS.has(id) and DEFS[id]["mark"] in Unmaking.it.lost and not Gruft.is_shut(id)


## Die Lichtung vor einem Eingang: keine Bäume, Felsen und Funde.
static func clearing(p: Vector3) -> bool:
	for id in DEFS:
		if DEFS[id]["mark"] != "":
			var d := p - mouth(id)
			var along := clampf((d.x + d.z) * 0.5, 0.0, 10.0)   # auch zur Kamera hin, sonst verdecken Bäume ihn
			if Vector2(d.x - along, d.z - along).length() < 8.0:
				return true
	return false
