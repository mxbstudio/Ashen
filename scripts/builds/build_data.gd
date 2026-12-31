## Endgame-Builds (31.12., Max: „10 unique endgame-builds, sowohl für den Helden als auch für das Dorf“): je Build neun Teile,
## die sich über die Nächte finden (PARTS). Jedes Teil wirkt für sich und mischt sich frei mit allem anderen; einen Build
## „wählen“ setzt nur ein Ziel (builds.gd). Wirkungen: builds/<id>.gd.
class_name BuildData

const PARTS := {"core": "Skill", "combo": "Combo", "way": "Building", "staff": "Staff", "charm": "Talisman", "hearth": "Hearth",
		"blade": "Blade", "armor": "Armor", "limit": "Last limit"}

## bar: Skills, die dazu passen · core/combo: einer davon genügt · way: Gebäude + Weg · staff/hearth: drei Runen · second: zweiter
## Talisman, der gut dazu passt · armor: [Schale, Futter], vier Teile ab „Clean“ · lift: was fällt, wenn die Grenze fällt
const DEFS := {
	"pyre": {"name": "The Endless Pyre", "line": "One spark, and the whole night burns.",
		"how": "Set one enemy alight and let death carry the fire. You need not strike them all, only the first.",
		"bar": ["kindle", "ashstorm", "ember", "seeds", "bell"], "core": ["kindle"], "combo": ["firestorm", "rosary"], "way": "workshop_b",
		"staff": ["glut", "hall", "dorn"], "hearth": ["glut", "glut", "glut"], "charm": "sootlung", "second": "crown",
		"blade": ["The Unquenched", "What you strike burns until it falls. Bosses burn for a long while"],
		"armor": ["lamellar", "stoff", "Fire near you heals you"],
		"lift": {"charm": "The fire leaps to twelve instead of four, and the ground they fall on burns until dawn", "blade": "Bosses burn until they fall, too"}},
	"harvest": {"name": "The Second Harvest", "line": "What falls before your gate rises for it.",
		"how": "Kill, and let the slain fight on. Your risen shield you, and at dawn they work.",
		"bar": ["scream", "bloodmoon", "scythe", "rally", "convert"], "core": ["convert"], "combo": ["harvest"], "way": "infirmary_b",
		"staff": ["schlund", "knochen", "schlund"], "hearth": ["knochen", "nacht", "knochen"], "charm": "gravedirt", "second": "madstone",
		"blade": ["The Gleaner", "Whoever your own strikes slay rises at once. Four more may serve you, and all of them reap whatever stands around their prey"],
		"armor": ["leather", "haeute", "A risen one takes the heavy blow meant for you"],
		"lift": {"charm": "Two more may serve you, and all who live to see the dawn stay", "blade": "Two more may serve you"}},
	"cuts": {"name": "The Thousand Cuts", "line": "You are gone before they bleed.",
		"how": "Dash through them. Every dash leaves a line in the air. Stand still for a breath, and all the lines cut at once.",
		"bar": ["haste", "bow", "sickle", "splinter", "rift"], "core": ["haste"], "combo": ["parting"], "way": "storehouse_a",
		"staff": ["flink", "nacht", "flink"], "hearth": ["flink", "hall", "flink"], "charm": "ashthread", "second": "haste",
		"blade": ["The Needle", "Cuts run on far past both ends of a line. Where they cross, they cut all but bosses twice as deep. Two more lines"],
		"armor": ["leather", "stoff", "A cut that hits makes you untouchable for a second"],
		"lift": {"charm": "Three more lines. Close a ring with them, and everything inside it falls", "blade": "Three more lines, and they never fade"}},
}
const RISE := {"pyre": "10 % more fire damage", "harvest": "One more may serve you", "cuts": "One more line, and all cut 10 % deeper"}   # je Vertiefung (Karten nach der vollen Leiste)


static func part_name(b: String, part: String) -> String:
	return TalismanData.name_of(DEFS[b]["charm"]) if part == "charm" else DEFS[b]["blade"][0]


## So kommt man an ein Teil, das noch fehlt.
static func how(b: String, part: String) -> String:
	var d: Dictionary = DEFS[b]
	match part:
		"core": return "Learn %s on a level-up and put it in your bar" % SkillData.DEFS[d["core"][0]]["name"]
		"combo":
			return " or ".join(d["combo"].map(func(c): return "%s then %s" % [SkillData.DEFS[SkillData.COMBOS[c]["from"]]["name"],
					SkillData.DEFS[SkillData.COMBOS[c]["to"]]["name"]])) + ", side by side in your bar"
		"way":
			var kind: String = d["way"].get_slice("_", 0)
			return "%s: raise the %s to level 4 with an Ember Heart" % [BuildingData.PATHS[kind][d["way"].get_slice("_", 1)][0], BuildingData.NAMES[kind]]
		"staff", "hearth":
			return "%s, awake in %s. Rune bearers and bosses bring what is missing" % [", ".join(d[part].map(RuneData.name_of)),
					"your staff" if part == "staff" else "the village fire"]
		"charm": return "%s. Make this your goal, and the next boss from night %d on carries it" % [part_name(b, part), Config.build_charm_night]
		"blade": return "%s, reforged from your sword (Gear) for an Ember Heart and ash" % d["blade"][0]
		"armor": return "Four pieces of %s, lined with %s, at least Clean. %s" % [ArmorData.SHELLS[d["armor"][0]]["name"].to_lower(),
					ArmorData.LININGS[d["armor"][1]]["name"].to_lower(), d["armor"][2]]
	return "Break the Avatar on night %d, then lift the limits of %s and %s here" % [Config.avatar_every, part_name(b, "charm"), part_name(b, "blade")]
