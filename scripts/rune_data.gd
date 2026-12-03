## Runen und Runenwörter (Wunsch Max, zehnter Chat). Keine magischen Gegenstände – nur Runen, die der Held in die
## Fassungen seiner Ausrüstung setzt, und Runenwörter (feste Runen in fester Reihenfolge), die der Schmied einschmiedet.
## - Wirkung je nach Platz: in Schwert/Handschuhen („Angriff“) anders als in Helm/Torso/Beinen/Stiefeln („Schutz“).
## - Normale Runen (Stufe 1–3) sind dauerhaft und lassen sich kostenlos herausnehmen.
## - Verborgene Runen (Stufe 4) sieht man nur unter einer Bedingung (Wahn 25/50/75, Laterne voll/leer) an ihrem
##   Runenstein draußen. Sie sind stark, halten aber nur ein paar Belagerungen und zerfallen dann; herausnehmen = zerstören.
## - Verschmelzen (beim Alchemisten): 3 gleiche normale Runen → 1 Rune der nächsten in der Reihe (ORDER).
## Wirkungs-Schlüssel (alle Werte addieren sich, siehe player.rune_stat()):
##   dmg Schaden-Anteil · haste kürzere Angriffszeit · speed Laufen · hp Leben · armor weniger erlittener Schaden
##   regen Leben/s · kill_heal Leben je Kill · kill_lantern s Laterne je Kill · kill_calm Wahn weniger je Kill
##   boss mehr Schaden gegen Bosse · gate_dmg mehr Schaden nahe am Tor · burn Brand (Schaden/s) · calm Wahn steigt langsamer
##   wick s Laterne · light/dark/klang mehr Schaden dieser Skills · mend Labung heilt mehr · potion Tränke heilen mehr
##   shine Lichtradius der Laterne · thorns Schaden an Angreifern · ally Verbündete in der Nähe greifen schneller an
##   gate_guard Tor nimmt weniger Schaden, wenn der Held nah ist · mad_dmg/mad_armor nur ab Wahn 25
##   dark_lantern_dmg/dark_lantern_armor nur bei leerer Laterne · lantern_slow Laterne brennt langsamer
##   rush nach einem Kill kurz schneller laufen
class_name RuneData
extends RefCounted

## Fassungen je Ausrüstungsteil.
const SOCKETS := {"kopf": 2, "torso": 3, "waffe": 3, "handschuhe": 2, "beine": 2, "schuhe": 2}
const ATTACK_SLOTS := ["waffe", "handschuhe"]
const TIER_NAMES := ["", "häufig", "mittel", "selten", "verborgen"]
const TIER_COLORS := [Color.WHITE, Color(0.85, 0.85, 0.8), Color(0.55, 0.85, 1.0), Color(1.0, 0.8, 0.35), Color(0.8, 0.5, 1.0)]

## Reihenfolge der normalen Runen (häufig → selten). Verschmelzen: 3× eine Rune → 1× die nächste.
const ORDER := ["asch", "flink", "docht", "stein", "dorn", "glut", "wacht", "hall", "quell", "morgen", "nacht", "mauer"]
const HIDDEN := ["fluester", "riss", "leere", "sonne", "finster"]

## glyph: Striche im Feld 0..1 (x nach rechts, y nach unten) – eigene Zeichen, im Code gezeichnet.
const DEFS := {
	"asch": {"name": "Asch", "tier": 1, "a": {"dmg": 0.05}, "s": {"hp": 10.0},
			"glyph": [[0.5, 0.0, 0.5, 1.0], [0.5, 0.3, 0.15, 0.05], [0.5, 0.3, 0.85, 0.05]]},
	"flink": {"name": "Flink", "tier": 1, "a": {"haste": 0.04}, "s": {"speed": 0.04},
			"glyph": [[0.2, 1.0, 0.5, 0.0], [0.5, 0.0, 0.8, 1.0], [0.35, 0.5, 0.8, 0.5]]},
	"docht": {"name": "Docht", "tier": 1, "a": {"kill_heal": 1.0}, "s": {"wick": 10.0},
			"glyph": [[0.5, 0.25, 0.5, 1.0], [0.5, 0.25, 0.3, 0.0], [0.5, 0.25, 0.7, 0.0], [0.3, 1.0, 0.7, 1.0]]},
	"stein": {"name": "Stein", "tier": 1, "a": {"boss": 0.1}, "s": {"armor": 0.04},
			"glyph": [[0.2, 0.0, 0.2, 1.0], [0.8, 0.0, 0.8, 1.0], [0.2, 0.5, 0.8, 0.5]]},
	"dorn": {"name": "Dorn", "tier": 2, "a": {"kill_lantern": 1.0}, "s": {"thorns": 4.0},
			"glyph": [[0.3, 0.0, 0.3, 1.0], [0.3, 0.2, 0.75, 0.45], [0.75, 0.45, 0.3, 0.7]]},
	"glut": {"name": "Glut", "tier": 2, "a": {"burn": 3.0}, "s": {"calm": 0.08},
			"glyph": [[0.5, 0.0, 0.15, 0.5], [0.15, 0.5, 0.5, 1.0], [0.5, 1.0, 0.85, 0.5], [0.85, 0.5, 0.5, 0.0]]},
	"wacht": {"name": "Wacht", "tier": 2, "a": {"gate_dmg": 0.12}, "s": {"regen": 0.3},
			"glyph": [[0.2, 0.0, 0.2, 1.0], [0.8, 0.0, 0.8, 1.0], [0.2, 0.0, 0.8, 0.0], [0.5, 0.35, 0.5, 1.0]]},
	"hall": {"name": "Hall", "tier": 2, "a": {"klang": 0.15}, "s": {"ally": 0.1},
			"glyph": [[0.15, 0.0, 0.15, 1.0], [0.15, 0.2, 0.55, 0.0], [0.15, 0.55, 0.55, 0.35], [0.85, 0.0, 0.85, 1.0]]},
	"quell": {"name": "Quell", "tier": 2, "a": {"mend": 0.3}, "s": {"potion": 0.2},
			"glyph": [[0.5, 0.0, 0.5, 1.0], [0.15, 0.6, 0.5, 1.0], [0.85, 0.6, 0.5, 1.0]]},
	"morgen": {"name": "Morgen", "tier": 3, "a": {"light": 0.2}, "s": {"shine": 0.15},
			"glyph": [[0.15, 0.0, 0.85, 1.0], [0.85, 0.0, 0.15, 1.0], [0.15, 0.0, 0.15, 1.0], [0.85, 0.0, 0.85, 1.0]]},
	"nacht": {"name": "Nacht", "tier": 3, "a": {"dark": 0.2}, "s": {"kill_calm": 1.0},
			"glyph": [[0.2, 0.0, 0.2, 1.0], [0.8, 0.0, 0.8, 1.0], [0.2, 0.25, 0.8, 0.75]]},
	"mauer": {"name": "Mauer", "tier": 3, "a": {"dmg": 0.15}, "s": {"gate_guard": 0.1},
			"glyph": [[0.15, 0.2, 0.85, 0.2], [0.15, 0.6, 0.85, 0.6], [0.35, 0.2, 0.35, 1.0], [0.65, 0.2, 0.65, 1.0], [0.5, 0.0, 0.5, 0.2]]},
	# --- verborgene Runen: nur unter einer Bedingung am Runenstein zu sehen, halten `wear` Belagerungen ---
	"fluester": {"name": "Flüster", "tier": 4, "a": {"mad_dmg": 0.2}, "s": {"mad_armor": 0.1},
			"see": "mad25", "wear": 5,
			"glyph": [[0.2, 0.1, 0.8, 0.3], [0.2, 0.4, 0.8, 0.6], [0.2, 0.7, 0.8, 0.9]]},
	"riss": {"name": "Riss", "tier": 4, "a": {"dark": 0.35}, "s": {"kill_heal": 3.0},
			"see": "mad50", "wear": 3,
			"glyph": [[0.5, 0.0, 0.35, 0.35], [0.35, 0.35, 0.65, 0.6], [0.65, 0.6, 0.5, 1.0]]},
	"leere": {"name": "Leere", "tier": 4, "a": {"dmg": 0.4}, "s": {"armor": 0.25},
			"see": "mad75", "wear": 1,
			"glyph": [[0.2, 0.2, 0.8, 0.2], [0.8, 0.2, 0.8, 0.8], [0.8, 0.8, 0.2, 0.8], [0.2, 0.8, 0.2, 0.2]]},
	"sonne": {"name": "Sonne", "tier": 4, "a": {"light": 0.35}, "s": {"lantern_slow": 0.3},
			"see": "lantern_full", "wear": 5,
			"glyph": [[0.5, 0.0, 0.5, 1.0], [0.0, 0.5, 1.0, 0.5], [0.15, 0.15, 0.85, 0.85], [0.85, 0.15, 0.15, 0.85]]},
	"finster": {"name": "Finster", "tier": 4, "a": {"dark_lantern_dmg": 0.3}, "s": {"dark_lantern_armor": 0.2},
			"see": "lantern_empty", "wear": 3,
			"glyph": [[0.5, 0.0, 0.5, 1.0], [0.5, 1.0, 0.15, 0.7], [0.5, 1.0, 0.85, 0.7]]},
}

## Runenwörter: Teil, Runen in Reihenfolge, Wirkung. Kosten beim Schmied: WORD_COST (+ doppelte Schmiedezeit).
const WORD_COST := {"eisen": 2, "holzkohle": 1}
const WORDS := {
	"morgenrot": {"name": "Morgenrot", "slot": "kopf", "runes": ["docht", "morgen"],
			"fx": {"wick": 40.0, "calm": 0.25}},
	"wachauge": {"name": "Wachauge", "slot": "kopf", "runes": ["stein", "wacht"],
			"fx": {"armor": 0.1, "regen": 0.5}},
	"torwacht": {"name": "Torwacht", "slot": "torso", "runes": ["stein", "mauer", "wacht"],
			"fx": {"armor": 0.2, "gate_guard": 0.25}},
	"aschenleib": {"name": "Aschenleib", "slot": "torso", "runes": ["asch", "asch", "dorn"],
			"fx": {"hp": 60.0, "thorns": 10.0}},
	"wachfeuer": {"name": "Wachfeuer", "slot": "waffe", "runes": ["glut", "asch", "wacht"],
			"fx": {"dmg": 0.25, "burn": 5.0}},
	"glockenklinge": {"name": "Glockenklinge", "slot": "waffe", "runes": ["hall", "flink", "hall"],
			"fx": {"klang": 0.4, "haste": 0.1}},
	"letztermorgen": {"name": "Letzter Morgen", "slot": "waffe", "runes": ["nacht", "morgen", "mauer"],
			"fx": {"dmg": 0.35, "light": 0.25, "dark": 0.25, "boss": 0.2}},
	"blutband": {"name": "Blutband", "slot": "handschuhe", "runes": ["asch", "docht"],
			"fx": {"haste": 0.1, "kill_heal": 3.0}},
	"funkenhand": {"name": "Funkenhand", "slot": "handschuhe", "runes": ["glut", "flink"],
			"fx": {"burn": 4.0, "haste": 0.08}},
	"hallruf": {"name": "Hallruf", "slot": "beine", "runes": ["hall", "wacht"],
			"fx": {"ally": 0.2, "regen": 0.3}},
	"felsfest": {"name": "Felsfest", "slot": "beine", "runes": ["stein", "stein"],
			"fx": {"armor": 0.12, "hp": 40.0}},
	"sturmschritt": {"name": "Sturmschritt", "slot": "schuhe", "runes": ["flink", "flink"],
			"fx": {"speed": 0.15, "rush": 0.3}},
	"quellgang": {"name": "Quellgang", "slot": "schuhe", "runes": ["quell", "morgen"],
			"fx": {"potion": 0.3, "regen": 0.4}},
}


static func name_of(id: String) -> String:
	return DEFS[id]["name"] if DEFS.has(id) else id


static func tier(id: String) -> int:
	return int(DEFS[id]["tier"]) if DEFS.has(id) else 1


static func is_hidden(id: String) -> bool:
	return tier(id) == 4


static func is_attack_slot(slot: String) -> bool:
	return slot in ATTACK_SLOTS


## Wirkung einer Rune in diesem Platz.
static func fx(id: String, slot: String) -> Dictionary:
	return DEFS[id]["a"] if is_attack_slot(slot) else DEFS[id]["s"]


## Nächste Rune beim Verschmelzen ("" = keine).
static func next_of(id: String) -> String:
	var i := ORDER.find(id)
	return ORDER[i + 1] if i >= 0 and i + 1 < ORDER.size() else ""


## Zufällige normale Rune einer Seltenheit (1 häufig, 2 mittel, 3 selten).
static func random_of_tier(t: int) -> String:
	var pool := []
	for id in ORDER:
		if tier(id) == t:
			pool.append(id)
	return pool[randi() % pool.size()]


## Unter welcher Bedingung ist eine verborgene Rune zu sehen?
static func see_text(id: String) -> String:
	match str(DEFS[id].get("see", "")):
		"mad25": return "nur ab Wahn 25 zu sehen"
		"mad50": return "nur ab Wahn 50 zu sehen"
		"mad75": return "nur ab Wahn 75 zu sehen"
		"lantern_full": return "nur mit voller Laterne zu sehen"
		"lantern_empty": return "nur mit leerer Laterne zu sehen"
	return ""


## Sieht der Held die verborgene Rune gerade?
static func can_see(id: String, player: Node) -> bool:
	match str(DEFS[id].get("see", "")):
		"mad25": return player.madness.value >= 25.0
		"mad50": return player.madness.value >= 50.0
		"mad75": return player.madness.value >= 75.0
		"lantern_full": return player.lantern.fraction() >= 0.95
		"lantern_empty": return player.lantern.fuel <= 0.0
	return true


## „+5 % Schaden · +10 Leben“
static func fx_text(d: Dictionary) -> String:
	var parts := []
	for k in d:
		parts.append(_one(k, float(d[k])))
	return " · ".join(parts)


static func _one(k: String, v: float) -> String:
	var p := roundi(v * 100)
	match k:
		"dmg": return "+%d %% Schaden" % p
		"haste": return "−%d %% Angriffszeit" % p
		"speed": return "+%d %% Laufen" % p
		"hp": return "+%d Leben" % int(v)
		"armor": return "−%d %% erlittener Schaden" % p
		"regen": return "+%.1f Leben/s" % v
		"kill_heal": return "+%d Leben je Kill" % int(v)
		"kill_lantern": return "+%d s Laterne je Kill" % int(v)
		"kill_calm": return "−%d Wahn je Kill" % int(v)
		"boss": return "+%d %% Schaden gegen Bosse" % p
		"gate_dmg": return "+%d %% Schaden nahe am Tor" % p
		"burn": return "Treffer setzen in Brand (%d/s)" % int(v)
		"calm": return "Wahn steigt %d %% langsamer" % p
		"wick": return "+%d s Laterne" % int(v)
		"light": return "Licht-Skills +%d %%" % p
		"dark": return "Dunkle Skills +%d %%" % p
		"klang": return "Glocke +%d %%" % p
		"mend": return "Labung heilt +%d %%" % p
		"potion": return "Tränke heilen +%d %%" % p
		"shine": return "Lichtradius +%d %%" % p
		"thorns": return "Angreifer nehmen %d Schaden je Treffer" % int(v)
		"ally": return "Verbündete in der Nähe greifen %d %% schneller an" % p
		"gate_guard": return "Tor nimmt %d %% weniger Schaden (Held nah)" % p
		"mad_dmg": return "+%d %% Schaden ab Wahn 25" % p
		"mad_armor": return "−%d %% erlittener Schaden ab Wahn 25" % p
		"dark_lantern_dmg": return "+%d %% Schaden bei leerer Laterne" % p
		"dark_lantern_armor": return "−%d %% erlittener Schaden bei leerer Laterne" % p
		"lantern_slow": return "Laterne brennt %d %% langsamer" % p
		"rush": return "nach einem Kill 2 s +%d %% Laufen" % p
	return k


## „Angriff: +5 % Schaden · Schutz: +10 Leben“
static func both_text(id: String) -> String:
	return "Angriff: %s · Schutz: %s" % [fx_text(DEFS[id]["a"]), fx_text(DEFS[id]["s"])]


## „Asch · Docht“
static func word_runes_text(wid: String) -> String:
	var names := []
	for r in WORDS[wid]["runes"]:
		names.append(name_of(r))
	return " · ".join(names)
