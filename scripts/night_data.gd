## Arten von Belagerungsnächten (26.12., Max: „immer das Gleiche“; zufällig, ohne Auswahl). Welche kommt: siege.night_type.
## from = ab dieser Nacht, often = so oft zieht der Zufall sie (4 leichter, 2 mittlerer, 1 schwerer Dungeon, zones/dungeons.gd), size = Zahl der Angreifer ×, mix = wer kommt (Anteile; ohne mix die gewohnte Mischung),
## hp/speed/power/xp = Leben, Tempo, Schaden, Erfahrung ×, crows = Krähenschwärme, horde = Hunderte zugleich (horde.gd), leader = ein Rottenführer führt sie an.
## Sie werden nicht angekündigt, Beute kommt nur von den Gegnern selbst (Max, 27.12.; rune_drops.gd).
class_name NightData
extends RefCounted

const Crawler := preload("res://scripts/enemies/crawler.gd")
const LightEater := preload("res://scripts/enemies/lighteater.gd")
const Lost := preload("res://scripts/enemies/lost.gd")
const Slinger := preload("res://scripts/enemies/slinger.gd")
const Breaker := preload("res://scripts/enemies/breaker.gd")
const Shield := preload("res://scripts/enemies/shieldbearer.gd")

const DEFS := {
	"march": {"from": 2, "often": 4, "size": 1.0},
	"swarm": {"from": 3, "often": 1, "size": 6.0, "hp": 0.35, "horde": true, "mix": {Crawler: 1.0}},
	"lost": {"from": 3, "often": 4, "size": 0.75, "mix": {Lost: 0.45, Crawler: 0.45, LightEater: 0.1}},
	"crows": {"from": 4, "often": 4, "size": 0.6, "crows": 4},
	"shields": {"from": 5, "often": 2, "size": 0.75, "mix": {Shield: 0.45, Crawler: 0.55}},
	"hunt": {"from": 5, "often": 2, "size": 0.45, "leader": true, "mix": {Lost: 0.5, Crawler: 0.5}},
	"dark": {"from": 5, "often": 2, "size": 1.0, "mix": {LightEater: 0.65, Crawler: 0.35}},
	"stones": {"from": 6, "often": 2, "size": 0.8, "mix": {Slinger: 0.45, Crawler: 0.55}},
	"blood": {"from": 6, "often": 1, "size": 0.9, "speed": 1.35, "power": 1.2, "xp": 2},
	"rams": {"from": 8, "often": 1, "size": 1.0, "mix": {Breaker: 0.25, Crawler: 0.75}},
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
