## Glutrunen (24.12., Max: „ähnlich wie Diablo 2, aber mehr unique“): Drei Runen im Stab ergeben einen Satz.
## Platz 1 WHEN (Auslöser), Platz 2 THEN (Wirkung), Platz 3 AND (Steigerung, darf fehlen). Verhalten: runes.gd,
## Bilder: skills/rune_fx.gd. Dieselbe Rune doppelt = weißglühend (stärker). WORDS sind geheim, bis man sie findet.
## 31.12.: sechs neue Runen; je Lauf liegen nur zehn der fünfzehn in der Welt (roll). Am Dorffeuer sprechen dieselben Runen einen zweiten Satz mit anderer Bedeutung (fortress/hearth_runes.gd).
class_name RuneData

const PARTS := ["WHEN", "THEN", "AND"]
const ORDER := ["glut", "flink", "stein", "hall", "dorn", "docht", "wacht", "nacht", "morgen",
		"knochen", "schlund", "kette", "stille", "hort", "schwur"]
const ALWAYS := ["glut", "flink", "stein", "hall", "dorn"]   # liegen in jedem Lauf, dazu EXTRA ausgeloste (roll)
const EXTRA := 5

## say: Text je Platz im Stab · cd: s Pause nach diesem Auslöser · hearth, rest: dasselbe am Dorffeuer · might: so stark
## spricht das Dorffeuer bei diesem Auslöser (seltene stark, häufige schwach)
const DEFS := {
	"glut": {"name": "Ember", "cd": 1.0, "say": ["an enemy dies", "fire bursts", "the ground keeps burning"],
		"rest": 40.0, "might": 2.0, "hearth": ["the hearth is fed with ash", "the hearth flares and burns without wood", "its glow lasts until morning"]},
	"flink": {"name": "Swift", "cd": 0.5, "say": ["you dash", "ember blades fly out", "it leaps to two more enemies"],
		"rest": 45.0, "might": 0.5, "hearth": ["a hauler empties a load", "everyone nearby works faster", "it leaps to two more houses"]},
	"stein": {"name": "Stone", "cd": 2.0, "say": ["you are struck", "basalt spikes erupt", "enemies are rooted"],
		"rest": 15.0, "might": 0.9, "hearth": ["the gate is struck", "basalt grows over the gate", "it holds twice as long"]},
	"hall": {"name": "Echo", "cd": 0.5, "say": ["your fourth strike lands", "a bell wave rolls out", "it tolls a second time"],
		"rest": 180.0, "might": 2.2, "hearth": ["the alarm bell tolls", "the nearest workshop finishes its work at once", "it tolls again a minute later"]},
	"dorn": {"name": "Thorn", "cd": 2.5, "say": ["you hit a wounded enemy", "enemies bleed", "its kills set it off again"],
		"rest": 15.0, "might": 1.4, "hearth": ["one of your people is wounded", "thorns rise before the gate", "thorns rise again while enemies stand there"]},
	"docht": {"name": "Wick", "cd": 4.0, "say": ["your lantern flares", "a pillar of light falls", "it feeds your lantern"],
		"rest": 20.0, "might": 1.0, "hearth": ["someone new finds the light", "every window blazes and crawlers shy away", "it feeds your lantern"]},
	"wacht": {"name": "Watch", "cd": 3.0, "say": ["an ally strikes near you", "a fallen guard rises", "it shields you and your allies"],
		"rest": 12.0, "might": 1.3, "hearth": ["a guard slays an enemy", "a fallen guard rises on the wall", "it shields everyone out of doors"]},
	"nacht": {"name": "Night", "cd": 0.5, "say": ["the madness whispers", "your shadow strikes", "it hits twice as hard, for madness"],
		"rest": 60.0, "might": 1.8, "hearth": ["someone breaks down", "a shadow takes over an empty workbench", "it is twice as strong, for dread"]},
	"morgen": {"name": "Dawn", "cd": 0.5, "say": ["a combo lands", "a sunburst stuns", "it heals you"],
		"rest": 60.0, "might": 2.5, "hearth": ["a new day breaks", "the wounded and the sick are mended", "it comforts all who see it"]},
	"knochen": {"name": "Bone", "cd": 1.5, "say": ["you cross the ashes of the slain", "the dead around you burst", "it strikes where the last three fell"],
		"rest": 30.0, "might": 1.6, "hearth": ["thirty more enemies lie slain", "the slain rise and haul until dawn", "it grows with every enemy slain since nightfall"]},
	"schlund": {"name": "Maw", "cd": 5.0, "say": ["four enemies crowd you", "the ground drags enemies together", "it grows with every enemy near it"],
		"rest": 60.0, "might": 0.8, "hearth": ["your people sit down to eat", "hunger falls silent for a while", "it devours your food to strike twice as hard"]},
	"kette": {"name": "Chain", "cd": 3.0, "say": ["you strike an unhurt enemy", "chains bind five enemies: one suffers, all suffer", "every wounded enemy nearby feels half of it"],
		"rest": 10.0, "might": 2.0, "hearth": ["a building is finished", "two neighbouring houses are bound and help each other", "every house built wall to wall shares it"]},
	"stille": {"name": "Hush", "cd": 3.0, "say": ["you stand still for a breath", "ash hides you and your next strike lands twice as hard", "it lies in wait for the next enemy"],
		"rest": 60.0, "might": 2.2, "hearth": ["the village falls asleep", "fog hides the gate and attackers lose their way", "it returns with the next siege"]},
	"hort": {"name": "Hoard", "cd": 2.5, "say": ["you gather something", "embers hunt the weakest enemies", "what it slays leaves ash"],
		"rest": 40.0, "might": 0.8, "hearth": ["you empty your pack", "your scarcest good appears in the stores", "it leaves ash in the stores"]},
	"schwur": {"name": "Oath", "cd": 6.0, "say": ["the gate is struck", "burning arrows rain from the wall", "it strikes at the gate as well"],
		"rest": 30.0, "might": 1.6, "hearth": ["you fall below half health", "the guards fight with your strength", "it heals you, wherever you are"]},
}

const WORDS := {
	"pyre": {"name": "Pyre Choir", "runes": ["glut", "hall", "dorn"], "text": "every kill rings a wide bell"},
	"steps": {"name": "Thousand Steps", "runes": ["flink", "nacht", "flink"], "text": "your shadow strikes five, a kill readies your dash"},
	"grave": {"name": "Basalt Grave", "runes": ["stein", "stein", "stein"], "text": "a whole field of spikes holds them fast"},
	"candle": {"name": "Last Candle", "runes": ["docht", "morgen", "docht"], "text": "the sunburst calms your mind"},
	"fallen": {"name": "Fallen Watch", "runes": ["hall", "wacht", "hall"], "text": "three guards rise instead of one"},
	"king": {"name": "Hollow King", "runes": ["nacht", "nacht", "nacht"], "text": "the wounded fall at once"},
	"open": {"name": "Open Grave", "runes": ["schlund", "knochen", "schlund"], "text": "the maw heaps them up, then the dead burst in their midst"},
	"choir": {"name": "Iron Choir", "runes": ["kette", "hall", "kette"], "text": "the bell tolls in every chained enemy"},
	"breath": {"name": "Held Breath", "runes": ["stille", "nacht", "stille"], "text": "your shadow strikes five, and no one sees you"},
	"fires": {"name": "Two Fires", "runes": ["schwur", "docht", "schwur"], "text": "one pillar falls where you stand, one at the gate"},
	"eternal": {"name": "Eternal Hearth", "at": "hearth", "runes": ["glut", "glut", "glut"], "text": "the fire needs no wood for a whole day, and embers rain on whoever stands before the gate"},
	"crown": {"name": "Basalt Crown", "at": "hearth", "runes": ["stein", "stein", "hall"], "text": "the basalt bursts and hurls attackers back"},
	"shift": {"name": "The Dead Shift", "at": "hearth", "runes": ["knochen", "nacht", "knochen"], "text": "the shadow keeps to its bench for three days"},
	"table": {"name": "The Long Table", "at": "hearth", "runes": ["schlund", "morgen", "schlund"], "text": "one meal mends and comforts the whole village"},
	"roof": {"name": "One Roof", "at": "hearth", "runes": ["kette", "kette", "flink"], "text": "a whole block of houses works as one, all day long"},
	"lost": {"name": "Lost in the Ash", "at": "hearth", "runes": ["stille", "stille", "stille"], "text": "the fog stays, and few find the gate"},
	"covenant": {"name": "The Covenant", "at": "both", "runes": ["", "", "schwur"], "text": "Oath in staff and hearth: each sentence wakes the other"},
}


## Die Runen eines Laufs, in der Reihenfolge von ORDER
static func roll() -> Array:
	var rest := ORDER.filter(func(id): return id not in ALWAYS)
	rest.shuffle()
	return ORDER.filter(func(id): return id in ALWAYS or id in rest.slice(0, EXTRA))


static func name_of(id: String) -> String:
	return DEFS[id]["name"]


## Runenwörter dieses Orts (at: "say" = Stab, "hearth" = Dorffeuer; so heißen auch die Texte in DEFS). „both“ (The Covenant)
## braucht beide Orte und erwacht in rune_sockets.gd.
static func words(at: String) -> Array:
	return WORDS.keys().filter(func(w): return WORDS[w].get("at", "say") == at)


## „When an enemy dies, fire bursts and the ground keeps burning.“ (fehlende Plätze als …)
static func sentence(slots: Array, at: String) -> String:
	var t := []
	for i in 3:
		t.append(DEFS[slots[i]][at][i] if slots[i] != "" else "…")
	return "When %s, %s%s." % [t[0], t[1], " and " + t[2] if slots[2] != "" else ""]


static func word_of(slots: Array, at: String) -> String:
	for w in words(at):
		if WORDS[w]["runes"] == slots:
			return w
	return ""


## Wort, dem nur noch eine Rune an ihrem Platz fehlt
static func almost(slots: Array, at: String) -> String:
	for w in words(at):
		var n := 0
		for i in 3:
			n += int(WORDS[w]["runes"][i] == slots[i])
		if n == 2:
			return w
	return ""
