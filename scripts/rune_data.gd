## Glutrunen (24.12., Max: „ähnlich wie Diablo 2, aber mehr unique“): Drei Runen im Stab ergeben einen Satz.
## Platz 1 WHEN (Auslöser), Platz 2 THEN (Wirkung), Platz 3 AND (Steigerung, darf fehlen). Verhalten: runes.gd,
## Bilder: skills/rune_fx.gd. Dieselbe Rune doppelt = weißglühend (stärker). WORDS sind geheim, bis man sie findet.
class_name RuneData

const PARTS := ["WHEN", "THEN", "AND"]
const ORDER := ["glut", "flink", "stein", "hall", "dorn", "docht", "wacht", "nacht", "morgen"]

## say: Text je Platz · cd: s Pause nach diesem Auslöser · glyph: Striche im Feld 0..1 (x nach rechts, y nach unten; auch
## Vorlage für tools/runen/runen_backen.py)
const DEFS := {
	"glut": {"name": "Ember", "cd": 1.0, "say": ["an enemy dies", "fire bursts", "the ground keeps burning"],
			"glyph": [[0.5, 0.0, 0.15, 0.5], [0.15, 0.5, 0.5, 1.0], [0.5, 1.0, 0.85, 0.5], [0.85, 0.5, 0.5, 0.0]]},
	"flink": {"name": "Swift", "cd": 0.5, "say": ["you dash", "ember blades fly out", "it leaps to two more enemies"],
			"glyph": [[0.2, 1.0, 0.5, 0.0], [0.5, 0.0, 0.8, 1.0], [0.35, 0.5, 0.8, 0.5]]},
	"stein": {"name": "Stone", "cd": 2.0, "say": ["you are struck", "basalt spikes erupt", "enemies are rooted"],
			"glyph": [[0.2, 0.0, 0.2, 1.0], [0.8, 0.0, 0.8, 1.0], [0.2, 0.5, 0.8, 0.5]]},
	"hall": {"name": "Echo", "cd": 0.5, "say": ["your fourth strike lands", "a bell wave rolls out", "it tolls a second time"],
			"glyph": [[0.15, 0.0, 0.15, 1.0], [0.15, 0.2, 0.55, 0.0], [0.15, 0.55, 0.55, 0.35], [0.85, 0.0, 0.85, 1.0]]},
	"dorn": {"name": "Thorn", "cd": 2.5, "say": ["you hit a wounded enemy", "enemies bleed", "its kills set it off again"],
			"glyph": [[0.3, 0.0, 0.3, 1.0], [0.3, 0.2, 0.75, 0.45], [0.75, 0.45, 0.3, 0.7]]},
	"docht": {"name": "Wick", "cd": 4.0, "say": ["your lantern flares", "a pillar of light falls", "it feeds your lantern"],
			"glyph": [[0.5, 0.25, 0.5, 1.0], [0.5, 0.25, 0.3, 0.0], [0.5, 0.25, 0.7, 0.0], [0.3, 1.0, 0.7, 1.0]]},
	"wacht": {"name": "Watch", "cd": 3.0, "say": ["an ally strikes near you", "a fallen guard rises", "it shields you and your allies"],
			"glyph": [[0.2, 0.0, 0.2, 1.0], [0.8, 0.0, 0.8, 1.0], [0.2, 0.0, 0.8, 0.0], [0.5, 0.35, 0.5, 1.0]]},
	"nacht": {"name": "Night", "cd": 0.5, "say": ["the madness whispers", "your shadow strikes", "it hits twice as hard, for madness"],
			"glyph": [[0.2, 0.0, 0.2, 1.0], [0.8, 0.0, 0.8, 1.0], [0.2, 0.25, 0.8, 0.75]]},
	"morgen": {"name": "Dawn", "cd": 0.5, "say": ["a combo lands", "a sunburst stuns", "it heals you"],
			"glyph": [[0.15, 0.0, 0.85, 1.0], [0.85, 0.0, 0.15, 1.0], [0.15, 0.0, 0.15, 1.0], [0.85, 0.0, 0.85, 1.0]]},
}

const WORDS := {
	"pyre": {"name": "Pyre Choir", "runes": ["glut", "hall", "dorn"], "text": "every kill rings a louder bell"},
	"steps": {"name": "Thousand Steps", "runes": ["flink", "nacht", "flink"], "text": "your shadow strikes five, a kill readies your dash"},
	"grave": {"name": "Basalt Grave", "runes": ["stein", "stein", "stein"], "text": "a whole field of spikes holds them fast"},
	"candle": {"name": "Last Candle", "runes": ["docht", "morgen", "docht"], "text": "the sunburst calms your mind"},
	"fallen": {"name": "Fallen Watch", "runes": ["hall", "wacht", "hall"], "text": "three guards rise instead of one"},
	"king": {"name": "Hollow King", "runes": ["nacht", "nacht", "nacht"], "text": "the wounded fall at once"},
}


static func name_of(id: String) -> String:
	return DEFS[id]["name"]


## „When an enemy dies, fire bursts and the ground keeps burning.“ (fehlende Plätze als …)
static func sentence(slots: Array) -> String:
	var t := []
	for i in 3:
		t.append(DEFS[slots[i]]["say"][i] if slots[i] != "" else "…")
	return "When %s, %s%s." % [t[0], t[1], " and " + t[2] if slots[2] != "" else ""]


static func word_of(slots: Array) -> String:
	for w in WORDS:
		if WORDS[w]["runes"] == slots:
			return w
	return ""


## Wort, dem nur noch eine Rune an ihrem Platz fehlt
static func almost(slots: Array) -> String:
	for w in WORDS:
		var n := 0
		for i in 3:
			n += int(WORDS[w]["runes"][i] == slots[i])
		if n == 2:
			return w
	return ""
