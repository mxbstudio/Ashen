## Arten von Belagerungsnächten (26.12., Max: „immer das Gleiche“; zufällig, ohne Auswahl). Welche kommt: siege.night_type.
## from = ab dieser Nacht, size = Zahl der Angreifer ×, mix = wer kommt (Anteile; ohne mix die gewohnte Mischung),
## hp/speed/power/xp = Leben, Tempo, Schaden, Erfahrung ×, crows = Krähenschwärme, leader = ein Rottenführer führt sie an,
## spoils = Beute, wenn das Tor hält [Ware, Menge; dazu 1 je vier Tage], text = was kommt und was es bringt.
class_name NightData
extends RefCounted

const Crawler := preload("res://scripts/enemies/crawler.gd")
const LightEater := preload("res://scripts/enemies/lighteater.gd")
const Lost := preload("res://scripts/enemies/lost.gd")
const Slinger := preload("res://scripts/enemies/slinger.gd")
const Breaker := preload("res://scripts/enemies/breaker.gd")
const Shield := preload("res://scripts/enemies/shieldbearer.gd")

const DEFS := {
	"march": {"name": "The Long March", "from": 2, "size": 1.0, "spoils": ["bretter", 5],
			"text": "All of them, in one long column."},
	"swarm": {"name": "The Swarm", "from": 3, "size": 1.7, "hp": 0.55, "speed": 1.15, "mix": {Crawler: 1.0},
			"text": "Countless and frail. Every kill makes you wiser."},
	"lost": {"name": "Return of the Lost", "from": 3, "size": 0.75, "mix": {Lost: 0.45, Crawler: 0.45, LightEater: 0.1},
			"spoils": ["asche", 6], "text": "Those who froze out there walk again. They leave ash."},
	"crows": {"name": "Night of Crows", "from": 4, "size": 0.6, "crows": 4, "spoils": ["pfeile", 30],
			"text": "The sky is black with wings. Their quills make arrows."},
	"shields": {"name": "Night of Shields", "from": 5, "size": 0.75, "mix": {Shield: 0.45, Crawler: 0.55},
			"spoils": ["eisen", 4], "text": "Iron in rows. Strike them from behind and take the iron."},
	"hunt": {"name": "The Hunt", "from": 5, "size": 0.45, "leader": true, "mix": {Lost: 0.5, Crawler: 0.5},
			"text": "Only a few, but their leader walks with them. It carries a rune."},
	"dark": {"name": "The Devouring", "from": 5, "size": 1.0, "mix": {LightEater: 0.65, Crawler: 0.35}, "spoils": ["schwarzglas", 2],
			"text": "They come for your light. Black glass stays where they burn."},
	"stones": {"name": "The Stoning", "from": 6, "size": 0.8, "mix": {Slinger: 0.45, Crawler: 0.55}, "spoils": ["stein", 15],
			"text": "Slingers aim at your people. Go out and hunt them down."},
	"blood": {"name": "Blood Hour", "from": 6, "size": 0.9, "speed": 1.35, "power": 1.2, "xp": 2, "spoils": ["leder", 3],
			"text": "They are fast and mad with hunger. They teach you twice as much."},
	"rams": {"name": "The Breaking", "from": 8, "size": 1.0, "mix": {Breaker: 0.25, Crawler: 0.75}, "spoils": ["bretter", 12],
			"text": "Rams against the gate. Fell the breakers first."},
}


## Wer in dieser Nacht kommt: Gegner-Skript → Anteil. Ohne eigene Mischung die gewohnte, mit den neuen Gegnern ab ihrer Nacht.
static func mix(id: String, day: int) -> Dictionary:
	if DEFS[id].has("mix"):
		return DEFS[id]["mix"]
	var m := {Crawler: 0.6, LightEater: 0.2, Lost: 0.2}
	for late in [[Slinger, Config.slinger_night, 0.1], [Breaker, Config.breaker_night, 0.05], [Shield, Config.shield_night, 0.08]]:
		if day >= late[1]:
			m[late[0]] = late[2]
	return m


## „+6 Iron“ – die Beute dieser Nacht ("" = keine).
static func spoils_text(id: String, day: int) -> String:
	var s: Array = DEFS[id].get("spoils", [])
	return "" if s.is_empty() else "+%d %s" % [spoils(id, day), Goods.name_of(s[0])]


static func spoils(id: String, day: int) -> int:
	return DEFS[id]["spoils"][1] + day / 4
