## Glutrunen (24.12., Max: „ähnlich wie Diablo 2, aber mehr unique“): Drei Runen im Stab ergeben einen Satz.
## Platz 1 WHEN (Auslöser), Platz 2 THEN (Wirkung), Platz 3 AND (Steigerung, darf fehlen). Verhalten: runes.gd,
## Bilder: skills/rune_fx.gd. Dieselbe Rune doppelt = weißglühend (stärker). WORDS sind geheim, bis man sie findet.
class_name RuneData

const PARTS := ["WHEN", "THEN", "AND"]
const ORDER := ["glut", "flink", "stein", "hall", "dorn", "docht", "wacht", "nacht", "morgen"]

## say: Text je Platz · cd: s Pause nach diesem Auslöser
const DEFS := {
	"glut": {"name": "Ember", "cd": 1.0, "say": ["an enemy dies", "fire bursts", "the ground keeps burning"]},
	"flink": {"name": "Swift", "cd": 0.5, "say": ["you dash", "ember blades fly out", "it leaps to two more enemies"]},
	"stein": {"name": "Stone", "cd": 2.0, "say": ["you are struck", "basalt spikes erupt", "enemies are rooted"]},
	"hall": {"name": "Echo", "cd": 0.5, "say": ["your fourth strike lands", "a bell wave rolls out", "it tolls a second time"]},
	"dorn": {"name": "Thorn", "cd": 2.5, "say": ["you hit a wounded enemy", "enemies bleed", "its kills set it off again"]},
	"docht": {"name": "Wick", "cd": 4.0, "say": ["your lantern flares", "a pillar of light falls", "it feeds your lantern"]},
	"wacht": {"name": "Watch", "cd": 3.0, "say": ["an ally strikes near you", "a fallen guard rises", "it shields you and your allies"]},
	"nacht": {"name": "Night", "cd": 0.5, "say": ["the madness whispers", "your shadow strikes", "it hits twice as hard, for madness"]},
	"morgen": {"name": "Dawn", "cd": 0.5, "say": ["a combo lands", "a sunburst stuns", "it heals you"]},
}

const WORDS := {
	"pyre": {"name": "Pyre Choir", "runes": ["glut", "hall", "dorn"], "text": "every kill rings a wide bell"},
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
