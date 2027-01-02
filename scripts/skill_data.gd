## Beschreibung aller Skills: Name, Kurzname, Typ (Angriff/Modifikator), Element, Farbe, Abzweigungen.
## Cast-Zeiten und Schaden stehen in config.gd.
##
## v0.3 – mehr Tiefe:
## - Zustände & Kombos: Glut setzt in Brand, Glocke erschüttert, Bogen kann markieren.
##   Sichel × erschüttert = Zerschmettern, Glocke × brennend = Entfachen, Lichtpfeil × brennend = Flammenpfeil.
## - Lage zählt: Spiegel kopiert das Feld links davon, Schwur wirkt im letzten Feld auf die ganze Runde.
## - Abzweigungen: beim Aufstieg auf Stufe 3 wählt man für jeden Skill eine von zwei Regeln.
## - Dunkle Skills (nur bei Wahnsinn): nähren den Wahnsinn. Licht-Skills senken ihn.
##   Licht-Skills sind stärker, je wahnsinniger man ist („Stärker, je wahnsinniger du bist“),
##   dunkle Skills stärker, je klarer der Geist ist („Stärker, je klarer dein Geist ist“).
class_name SkillData
extends RefCounted

const ATTACK := "attack"
const MODIFIER := "modifier"
const AURA := "aura"         # belegt ein Feld, wird nie gecastet, wirkt ständig (zwölfter Chat)
const SUPPORT := "support"   # Segen: Cast wie ein Angriff, wirkt auf Verbündete (zwölfter Chat)

const DEFS := {
	"sickle": {"name": "Reaping Strike", "short": "Reap", "type": ATTACK, "elem": "Blade",
			"desc": "Blade strike in front of the hero. Double damage vs. staggered enemies (Shatter)"},
	"bow": {"name": "Light Arrow", "short": "Arrow", "type": ATTACK, "elem": "Blade",
			"desc": "Shot of light through everything in its path. Hits burning targets: Flame Arrow (explosion)"},
	"ember": {"name": "Ember Hurl", "short": "Ember", "type": ATTACK, "elem": "Fire",
			"desc": "Ember strike on the densest group, sets on fire"},
	"bell": {"name": "Bell Toll", "short": "Bell", "type": ATTACK, "elem": "Resonance",
			"desc": "Shockwave, knocks back and staggers. Kindles burning targets"},
	"mend": {"name": "Mending", "short": "Mending", "type": MODIFIER, "elem": "Light",
			"desc": "Next hit heals"},
	"echo": {"name": "Echo", "short": "Echo", "type": MODIFIER, "elem": "Resonance",
			"desc": "Next attack strikes twice, longer cast"},
	"sacrifice": {"name": "Sacrificial Light", "short": "Offering", "type": MODIFIER, "elem": "Light",
			"desc": "Next attack much stronger, costs lantern light"},
	"kindle": {"name": "Fuse", "short": "Fuse", "type": MODIFIER, "elem": "Fire",
			"desc": "Next attack sets everything it hits on fire (enables combos)"},
	"mirror": {"name": "Mirror", "short": "Mirror", "type": MODIFIER, "elem": "Light",
			"desc": "Triggers the slot before it (left) again – attack weaker, modifier in full"},
	"oath": {"name": "Oath", "short": "Oath", "type": MODIFIER, "elem": "Light",
			"desc": "In the LAST slot: the whole next round is stronger. Otherwise only the next attack, a little"},
	# --- Licht-Skills: senken den Wahnsinn, stärker mit klarem Geist ---
	"purge": {"name": "Purge", "short": "Purge", "type": ATTACK, "elem": "Light", "light": true,
			"desc": "Rays of light. Lowers madness. Stronger the madder you are"},
	"lance": {"name": "Lance of Light", "short": "Lance", "type": ATTACK, "elem": "Light", "light": true,
			"desc": "Beam of light. Lowers madness. Stronger the madder you are"},
	"vigil": {"name": "Devotion", "short": "Devotion", "type": MODIFIER, "elem": "Light", "light": true,
			"desc": "If the next attack hits, madness drops by 1"},
	# --- dunkle Skills (nur bei Wahnsinn ab 25 im Angebot) ---
	"rift": {"name": "Shadowrend", "short": "Rift", "type": ATTACK, "elem": "Shadow", "dark": true,
			"desc": "Shadow blade. Feeds madness. Stronger the clearer your mind"},
	"scream": {"name": "Void Scream", "short": "Scream", "type": ATTACK, "elem": "Shadow", "dark": true,
			"desc": "Enemies hit flee in terror. Feeds madness. Stronger the clearer your mind"},
	"pact": {"name": "Shadow Pact", "short": "Pact", "type": MODIFIER, "elem": "Shadow", "dark": true,
			"desc": "Next attack stronger. Feeds madness. Stronger the clearer your mind"},
	# --- Aura und Segen (zwölfter Chat, Inspiration League of Legends) ---
	"convert": {"name": "Convert", "short": "Convert", "type": AURA, "elem": "Soul",
			"desc": "Aura: the first enemy that gets too close fights for you for a while, then crumbles to ash. Bosses resist"},
	"rally": {"name": "Rally", "short": "Rally", "type": SUPPORT, "elem": "Resonance",
			"desc": "Nearby allies strike harder and faster for a short time"},
	"lay": {"name": "Laying of Hands", "short": "Hands", "type": SUPPORT, "elem": "Light",
			"desc": "Heals the most wounded ally nearby (not yourself)"},
	"ward": {"name": "Bulwark", "short": "Wall", "type": SUPPORT, "elem": "Light",
			"desc": "Shield on the most beset ally nearby (you too): absorbs damage"},
	# --- 20. Chat (Wunsch Max: „mehr Skills“, Inspiration League of Legends) ---
	"hook": {"name": "Chain Hook", "short": "Hook", "type": ATTACK, "elem": "Blade",
			"desc": "Chains pull enemies to you. Pulled enemies are briefly staggered (Reap shatters)"},
	"ashstorm": {"name": "Ash Storm", "short": "Storm", "type": ATTACK, "elem": "Fire",
			"desc": "Whirl of embers and ash as large as its shape, 3 s: damage over time, slows. Burning spreads within the storm"},
	"scythe": {"name": "Scythe of the Moon", "short": "Scythe", "type": ATTACK, "elem": "Shadow", "dark": true,
			"desc": "Wide swing – if it hits only one, double damage. Critical vs. terrified enemies. Feeds madness. Stronger the clearer your mind"},
	"seeds": {"name": "Ember Seeds", "short": "Seeds", "type": ATTACK, "elem": "Fire",
			"desc": "Ember seeds on the hexes, explode on contact and set on fire. Bell Toll detonates them all at once"},
	"bind": {"name": "Binding Light", "short": "Bind", "type": ATTACK, "elem": "Light", "light": true,
			"desc": "Light binds the enemies hit. Light Arrow always marks bound targets. Lowers madness. Stronger the madder you are"},
	"haste": {"name": "Haste", "short": "Haste", "type": MODIFIER, "elem": "Resonance",
			"desc": "Next attack or blessing is instant (no wind-up) – the attack deals only half damage"},
	"splinter": {"name": "Splinter", "short": "Splinter", "type": MODIFIER, "elem": "Blade",
			"desc": "Next attack jumps to 2 more enemies (40 % each)"},
	"bloodmoon": {"name": "Blood Moon", "short": "Blood Moon", "type": MODIFIER, "elem": "Shadow", "dark": true,
			"desc": "Next attack steals life (30 % of damage). Feeds madness"},
	"knell": {"name": "Death Knell", "short": "Knell", "type": AURA, "elem": "Resonance",
			"desc": "Aura: when an enemy dies near you, a bell tolls – shockwave around it (can chain)"},
	"torchbearer": {"name": "Torchbearer", "short": "Torch", "type": SUPPORT, "elem": "Light",
			"desc": "Your lantern circle grows for 8 s (real light). Allies inside take less damage"},
	"dome": {"name": "Dome of Light", "short": "Dome", "type": SUPPORT, "elem": "Light",
			"desc": "A white dome of light around you for 6 s: absorbs damage, enemy shots shatter on it"},
	"laststand": {"name": "Last Stand", "short": "L. Stand", "type": SUPPORT, "elem": "Light",
			"desc": "For 12 s: when a nearby ally drops below 20 % health, they are invulnerable for 2 s (once per ally)"},
}

## Ultimate (20. Chat): kein Feld in der Leiste, eigener runder Knopf (Taste U), ab Heldenstufe Config.ult_level.
const ULTIMATE := {"name": "Daybreak",
		"desc": "For 5 s it becomes bright as day around you: all enemies inside are revealed and flee in terror"}

## Combos (24.12.): liegt „to“ in der Leiste direkt hinter „from“ (Modifikatoren und Auren dazwischen stören nicht), wird
## sein Schlag zur Combo (skills/combo.gd). shape: ring (um den Helden), lane (Bahn, drei breit), fan (nach vorn), group (auf
## die dichteste Gruppe), marks (unter bis zu acht Gegnern). tiers: Schadensfarbe je Ring ab der Mitte, bei lane [Mitte, Seiten],
## power: × Config.combo_damage. minor: kleine Combo – kürzere Stille, weniger Wucht, dafür Schutz, Heilung oder Kontrolle.
const COMBOS := {
	"crescent": {"name": "Ash Crescent", "from": "sickle", "to": "bow", "power": 0.9, "shape": "lane", "reach": 6, "tiers": [3, 2],
			"text": "The sickle of ash tears loose and mows down the lane"},
	"silent": {"name": "Silent Cut", "from": "bell", "to": "sickle", "power": 0.65, "shape": "ring", "reach": 2, "tiers": [3, 3],
			"text": "Holds everyone around you, then one cut fells them all"},
	"pyre": {"name": "Pyre Bell", "from": "ember", "to": "bell", "power": 1.0, "shape": "ring", "reach": 3, "tiers": [3, 2, 2],
			"text": "Drinks the flames and bursts out as a ring of fire"},
	"wheel": {"name": "Butcher's Wheel", "from": "hook", "to": "sickle", "power": 1.0, "shape": "ring", "reach": 2, "tiers": [3, 3],
			"text": "Chains drag them in, the blade spins through them"},
	"judgement": {"name": "Judgement", "from": "bind", "to": "bow", "power": 0.5, "shape": "marks", "reach": 6, "tiers": [4],
			"text": "Blades of light hang over up to 8 enemies and fall as one"},
	"harvest": {"name": "Harvest Moon", "from": "scream", "to": "scythe", "power": 0.55, "shape": "ring", "reach": 3, "tiers": [2, 3, 3],
			"text": "One vast pale swing. Every enemy hit gives you life"},
	"rosary": {"name": "Ember Rosary", "from": "seeds", "to": "bell", "power": 1.0, "shape": "ring", "reach": 2, "tiers": [2, 3],
			"text": "Beads of ember circle you and burst one after another"},
	"firestorm": {"name": "Firestorm", "from": "ashstorm", "to": "ember", "power": 1.5, "shape": "group", "reach": 2, "tiers": [4, 3, 2],
			"text": "The sky breaks open above the densest group"},
	"gravetoll": {"name": "Grave Toll", "from": "hook", "to": "bell", "power": 0.35, "shape": "ring", "reach": 4, "tiers": [1, 1, 1, 1],
			"minor": true, "text": "Chains pull in everyone near. They stay staggered"},
	"bastion": {"name": "Bastion", "from": "ward", "to": "bell", "power": 0.2, "shape": "ring", "reach": 2, "tiers": [2, 2],
			"minor": true, "text": "Shields you and all allies near, throws enemies back"},
	"mercy": {"name": "Pale Mercy", "from": "lay", "to": "purge", "power": 0.25, "shape": "ring", "reach": 3, "tiers": [2, 2, 1],
			"minor": true, "text": "A pale dawn heals you and all allies near"},
	"dread": {"name": "Dread Cry", "from": "sickle", "to": "rally", "power": 0.0, "shape": "ring", "reach": 3, "tiers": [1, 1, 1],
			"minor": true, "text": "Enemies around you flee in terror while your allies rally"},
	"beacon": {"name": "Beacon", "from": "torchbearer", "to": "lance", "power": 0.3, "shape": "lane", "reach": 6, "tiers": [3, 2],
			"minor": true, "text": "Fills your lantern and marks everyone in the light"},
	"parting": {"name": "Parting Cut", "from": "bow", "to": "sickle", "power": 0.5, "shape": "fan", "reach": 2, "tiers": [2, 2],
			"minor": true, "text": "Throws enemies back, you run faster for 3 s"},
	"thorns": {"name": "Grave Thorns", "from": "sickle", "to": "bell", "power": 0.5, "shape": "ring", "reach": 2, "tiers": [2, 2],
			"minor": true, "text": "Thorns break from the ground and hold everyone fast"},
	"cauterize": {"name": "Cauterize", "from": "ember", "to": "sickle", "power": 0.6, "shape": "fan", "reach": 2, "tiers": [3, 2],
			"minor": true, "text": "Every burning enemy you cut closes your wounds"},
	"flare": {"name": "Falling Star", "from": "bow", "to": "ember", "power": 0.5, "shape": "group", "reach": 1, "tiers": [3, 2],
			"minor": true, "text": "A star falls on the group. Those hit take more damage for a while"},
}

## Abzweigungen ab Stufe 3: [Name, Regel]
const BRANCHES := {
	"sickle": {"a": ["Long Cut", "Shape one level larger (beyond III: +25 % damage), −15 % damage"],
			"b": ["Harvest", "Enemies below 25 % health die instantly"]},
	"bow": {"a": ["Far Shot", "Shape one level larger (beyond III: +25 % damage)"],
			"b": ["Mark", "Hit targets are marked for 4 s: +35 % damage from everything"]},
	"ember": {"a": ["Wildfire", "Everything within 2.5 m of a target hit catches fire"],
			"b": ["Spark Death", "Burning enemies explode on death"]},
	"bell": {"a": ["Pull", "Pulls enemies in instead of pushing them away"],
			"b": ["Light Bell", "Every enemy hit gives 1 s of lantern light"]},
	"mend": {"a": ["Lifebond", "Every hit heals, but only 25 %"],
			"b": ["Overflow", "Overhealing fills the lantern"]},
	"echo": {"a": ["Reverb", "No longer cast, repeat only 60 %"],
			"b": ["Triad", "Three times instead of two, cast ×2.2"]},
	"sacrifice": {"a": ["Blood Offering", "Costs 6 health instead of lantern light"],
			"b": ["Mad Offering", "Costs nothing – but feeds madness (+5)"]},
	"kindle": {"a": ["Oil Fire", "Burning twice as strong"],
			"b": ["Smoulder", "Burning lasts three times as long"]},
	"mirror": {"a": ["Clear Mirror", "Copied attack at full damage"],
			"b": ["Dark Mirror", "Copies modifiers twice, attacks not at all"]},
	"oath": {"a": ["Eternal Oath", "Works as a round bonus in every slot, but only +15 %"],
			"b": ["Blood Oath", "In the last slot +50 %, costs 3 health per round"]},
	"purge": {"a": ["Holy Flame", "Hit targets burn"],
			"b": ["Cleansing", "Lowers madness twice as much, half damage"]},
	"lance": {"a": ["Dawn Ray", "Every enemy hit gives 1 s of lantern light"],
			"b": ["Blind", "Target is staggered for 2 s (Reap shatters)"]},
	"vigil": {"a": ["Deep Devotion", "Lowers madness twice as much"],
			"b": ["Light Blessing", "Next attack also +20 % damage"]},
	"rift": {"a": ["Maw", "Shape one level larger (beyond III: +25 % damage)"],
			"b": ["Blood Rift", "Heals for 20 % of damage"]},
	"scream": {"a": ["Dread", "Fear lasts twice as long"],
			"b": ["Soul Theft", "Every target hit gives 2 s of lantern light"]},
	"pact": {"a": ["Deep Pact", "Double effect, double madness"],
			"b": ["Silent Pact", "Doesn't feed madness, half effect"]},
	"convert": {"a": ["Following", "Converts stay twice as long"],
			"b": ["Ember Soul", "Converts burst into flames at the end"]},
	"rally": {"a": ["Storm Call", "Allies also move faster"],
			"b": ["War Cry", "Double duration, half radius"]},
	"lay": {"a": ["Chain", "Heals 3 allies, 50 % each"],
			"b": ["Spring", "Heals everyone within 4 m over 4 s"]},
	"ward": {"a": ["Thorns", "Whoever strikes the shield hurts themselves"],
			"b": ["Closed Ranks", "Everyone within 4 m, half a shield each"]},
	"hook": {"a": ["Grappling Hook", "Pulls you to the nearest enemy instead of the enemies to you"],
			"b": ["Heavy Chain", "Staggers twice as long"]},
	"ashstorm": {"a": ["Wandering Whirl", "The storm moves with you"],
			"b": ["Firestorm", "Stays in place, but much larger"]},
	"scythe": {"a": ["Backswing", "Strikes back once more right away (60 %)"],
			"b": ["Moon Hunger", "Heals you for 2 per enemy hit"]},
	"seeds": {"a": ["Scatter Seeds", "2 more, smaller seeds"],
			"b": ["Ember Core", "One large seed with double damage"]},
	"bind": {"a": ["Searing Light", "Bound enemies also burn"],
			"b": ["Banishing Ray", "Binds twice as long"]},
	"haste": {"a": ["Hurry", "The next 2 attacks take half as long instead of one being instant"],
			"b": ["Quick Feet", "You also move faster for 3 s"]},
	"splinter": {"a": ["Shard Rain", "4 targets, 25 % each"],
			"b": ["Cleaving Splinters", "Splinters stagger"]},
	"bloodmoon": {"a": ["Bloodbond", "Also heals nearby allies"],
			"b": ["Red Moon", "60 % life steal, costs 5 health"]},
	"knell": {"a": ["Boom", "The wave staggers"],
			"b": ["Rest of the Dead", "Each wave lowers madness by 2"]},
	"torchbearer": {"a": ["Ember Herald", "Refills your lantern completely"],
			"b": ["Burning Circle", "Enemies in the circle burn"]},
	"dome": {"a": ["Mirror Dome", "Shattered shots strike back at their thrower"],
			"b": ["Wide Dome", "Radius +50 %, absorbs 30 % less"]},
	"laststand": {"a": ["Own Wall", "Also applies to you"],
			"b": ["Rebirth", "Plus a full heal, wind-up twice as long"]},
}


## Art der Angriffe: N Nahkampf, F Fernkampf, R Rundum (Fernkampf-Skills zielen bei der Form Nova auf den Gegner).
const KIND := {"sickle": "N", "scythe": "N", "rift": "N", "bow": "F", "ember": "F", "lance": "F", "hook": "F",
		"bind": "F", "seeds": "F", "bell": "R", "purge": "R", "scream": "R", "ashstorm": "R"}

## Reichweiten-Formen (56. Chat, Wunsch Max): die Form sagt, WO ein Angriff trifft, der Skill, WAS passiert.
## Angezeigt in den 2-m-Waben am Boden. [Name, nötige Stufe der Kampfschule]
## 16.12. (Max): jede Wabe hat eine Schadensfarbe, jede Form drei Stufen (Waben in FormPatterns, Kampfschule hebt sie).
const FORMS := {"line": ["Line", 1], "cone": ["Fan", 1], "ring": ["Nova", 1], "far": ["Far Circle", 1],
		"star": ["Star", 1], "outer": ["Outer Ring", 1], "trident": ["Trident", 1],
		"wall": ["Crossbar", 2], "trail": ["Trail", 2], "crescent": ["Crescent", 2], "ripple": ["Waves", 2],
		"chain": ["Leaping Chain", 3], "roll": ["Rolling Circle", 3], "rain": ["Scatter Rain", 3],
		"charge": ["Charge", 3]}
const FORM_DESC := {"line": "straight ahead", "cone": "arc in front of you", "ring": "all hexes around you",
		"far": "impact on the densest group", "star": "6 rays around you", "outer": "only at a distance",
		"trident": "three lines ahead", "wall": "wall across in front of you, knocks back",
		"trail": "the hexes you walked over", "crescent": "sickle arc, the space in front of you stays clear",
		"ripple": "a nova that echoes", "chain": "jumps from enemy to enemy", "roll": "a circle rolls forward",
		"rain": "impacts scattered in front of you", "charge": "charge forward, impact at the end"}
## Schadensfarben der Waben (Max: Gelb, Orange, Rot, Lila) und ihr Anteil am Schaden des Skills.
const TIER_COLORS := [Color(0, 0, 0, 0), Color(0.91, 0.71, 0.09), Color(0.88, 0.34, 0.04), Color(0.7, 0.12, 0.09), Color(0.54, 0.23, 0.77)]
const TIER_DAMAGE := [0.0, 0.25, 0.5, 0.75, 1.0]
## Formen je Angriff (17.12., Max): die erste ist die Grundform, die hat jeder Skill von Anfang an (20.12.: jede Grundform
## ist eine Karte wie die übrigen, ohne eigene Reichweite). Die übrigen
## passen zu diesem Skill, müssen aber erst im Lauf mit Asche gekauft werden (gekauft gilt für alle passenden Skills).
const SKILL_FORMS := {"sickle": ["cone", "ring", "line", "crescent", "wall", "charge", "star"],
		"scythe": ["crescent", "cone", "ring", "outer", "trail"], "rift": ["line", "far", "ring", "wall", "trail", "charge"],
		"bow": ["line", "cone", "ring", "far", "trident", "rain", "chain"],
		"ember": ["far", "line", "cone", "rain", "roll", "trident"], "lance": ["line", "ring", "far", "trident", "charge", "chain"],
		"hook": ["line", "cone", "ring", "chain", "wall"], "bind": ["far", "line", "chain", "outer"],
		"seeds": ["rain", "line", "ring", "far", "trail", "roll"], "bell": ["ring", "cone", "far", "ripple", "outer", "star"],
		"purge": ["star", "ring", "line", "far", "roll", "ripple"], "scream": ["cone", "ring", "ripple", "outer", "crescent"],
		"ashstorm": ["ring", "far", "ripple", "rain", "star", "trail"]}


## Erlaubte Formen eines Angriffs: seine Grundform und die passenden, in diesem Lauf gekauften.
static func forms_for(id: String, bought: Array) -> Array:
	if not SKILL_FORMS.has(id):
		return []
	return SKILL_FORMS[id].filter(func(f): return f == base_form(id) or bought.has(f))


## Skills, die eine Form kaufen und nutzen können (Grundform zählt nicht – die haben sie schon).
static func users_of(form: String) -> Array:
	return SKILL_FORMS.keys().filter(func(id): return SKILL_FORMS[id].has(form) and base_form(id) != form)


## Wabenwert einer Karte: Summe der Schadensanteile ihrer Waben (Gelb 0,25 … Lila 1). 20.12. (Max): jeder Punkt über
## Config.form_windup_free kostet Config.form_windup_per_point s Ausholzeit.
static func form_windup(form: String, level: int) -> float:
	var pts := 0.0
	for c in FormPatterns.CELLS[form][level - 1]:
		pts += TIER_DAMAGE[c[2]]
	return maxf(0.0, pts - Config.form_windup_free) * Config.form_windup_per_point


static func base_form(id: String) -> String:
	return SKILL_FORMS[id][0] if SKILL_FORMS.has(id) else ""


static func form_name(form: String) -> String:
	return FORMS[form][0] if FORMS.has(form) else ""


static func is_attack(id: String) -> bool:
	return DEFS.has(id) and DEFS[id]["type"] == ATTACK


static func is_modifier(id: String) -> bool:
	return DEFS.has(id) and DEFS[id]["type"] == MODIFIER


static func is_aura(id: String) -> bool:
	return DEFS.has(id) and DEFS[id]["type"] == AURA


static func is_support(id: String) -> bool:
	return DEFS.has(id) and DEFS[id]["type"] == SUPPORT


static func type_name(id: String) -> String:
	match DEFS[id]["type"] if DEFS.has(id) else "":
		ATTACK: return "Attack"
		MODIFIER: return "Modifier"
		AURA: return "Aura"
		SUPPORT: return "Blessing"
	return ""


static func is_dark(id: String) -> bool:
	return DEFS.has(id) and DEFS[id].get("dark", false)


static func is_light(id: String) -> bool:
	return DEFS.has(id) and DEFS[id].get("light", false)


static func short_name(id: String) -> String:
	return DEFS[id]["short"] if DEFS.has(id) else ""


static func branch_name(id: String, b: String) -> String:
	if not BRANCHES.has(id) or not BRANCHES[id].has(b):
		return ""
	return BRANCHES[id][b][0]


## Grund-Cast-Zeit in Sekunden (aus config.gd).
static func cast_time(id: String) -> float:
	match id:
		"sickle": return Config.cast_sickle
		"bow": return Config.cast_bow
		"ember": return Config.cast_ember
		"bell": return Config.cast_bell
		"rift": return Config.cast_rift
		"scream": return Config.cast_scream
		"purge": return Config.cast_purge
		"lance": return Config.cast_lance
		"rally": return Config.cast_rally
		"lay": return Config.cast_lay
		"ward": return Config.cast_ward
		"hook": return Config.cast_hook
		"ashstorm": return Config.cast_ashstorm
		"scythe": return Config.cast_scythe
		"seeds": return Config.cast_seeds
		"bind": return Config.cast_bind
		"torchbearer": return Config.cast_torchbearer
		"laststand": return Config.cast_laststand
		"dome": return Config.cast_dome
	if is_modifier(id):
		return Config.cast_modifier
	return 0.0


static func color(id: String) -> Color:
	if is_dark(id):
		return Color(0.7, 0.35, 0.95)
	if is_light(id):
		return Color(1.0, 0.9, 0.45)
	if is_aura(id):
		return Color(0.55, 0.95, 0.85)
	if is_support(id):
		return Color(0.5, 0.95, 0.55)
	if is_attack(id):
		return Color(0.95, 0.5, 0.25)
	if is_modifier(id):
		return Color(0.55, 0.6, 1.0)
	return Color(0.4, 0.4, 0.4)


## Combo aus zwei aufeinanderfolgenden Skills, "" = keine.
static func combo_of(from: String, to: String) -> String:
	for k in COMBOS:
		if COMBOS[k]["from"] == from and COMBOS[k]["to"] == to:
			return k
	return ""


## Für die Skillkarte: welche Combos der Skill mit denen ergibt, die man schon hat (owned), je eine Zeile, höchstens zwei.
static func combo_text(id: String, owned: Callable) -> String:
	var out := ""
	for c: Dictionary in COMBOS.values():
		if (c["from"] == id and owned.call(c["to"]) or c["to"] == id and owned.call(c["from"])) and out.count("\n") < 2:
			out += "\n%s → %s = %s" % [short_name(c["from"]), short_name(c["to"]), c["name"]]
	return out


const ROMAN := ["", "I", "II", "III", "IV", "V", "VI"]


## Kurzname mit Stufe, z. B. "Sichel II".
static func short_with_level(id: String, level: int) -> String:
	if id == "":
		return ""
	return short_name(id) + (" " + ROMAN[level] if level > 1 else "")


## Was bringt die nächste Stufe? (Text für die Level-up-Karte)
static func upgrade_text(id: String) -> String:
	var dmg := "+%d %% damage" % int(Config.skill_damage_per_level * 100)
	match id:
		"sickle", "bell", "bow", "rift", "scream", "purge", "lance", "hook", "ashstorm", "scythe", "seeds", "bind": return dmg
		"vigil": return "lowers madness by 0.3 more"
		"ember": return "%s, +%.1f burn/s" % [dmg, Config.ember_burn_per_level]
		"mend": return "+%d healing" % int(Config.mend_heal_per_level)
		"echo": return "attack takes less time"
		"sacrifice": return "+%.1f× damage" % Config.sacrifice_per_level
		"kindle": return "+%.1f burn/s" % Config.kindle_per_level
		"mirror": return "copy +%d %% damage" % int(Config.mirror_per_level * 100)
		"oath": return "round bonus +%d %%" % int(Config.oath_per_level * 100)
		"pact": return "+10 % effect"
		"convert": return "1 more convert at once, +%d s" % int(Config.convert_time_per_level)
		"rally": return "+%d %% damage" % int(Config.rally_per_level * 100)
		"lay": return "+%d healing" % int(Config.lay_heal_per_level)
		"ward": return "+%d shield" % int(Config.ward_per_level)
		"haste": return "the attack after it also winds up 10 % faster"
		"splinter": return "splinters +10 % damage"
		"bloodmoon": return "+10 % life steal"
		"knell": return "wave +30 % damage"
		"torchbearer": return "+2 s, larger circle"
		"laststand": return "+3 s watch time"
		"dome": return "+%d shield, +1 s, larger dome" % int(Config.dome_per_level)
	return ""


## Zeichen je Skill (16.12., Max' Midjourney-Bilder, ausgeschnitten mit tools/ui/skill_zeichen.py): weiße Maske,
## getönt nach Skillart wie in Max' Bildern. Mit Abzweigung („a“/„b“) deren Zeichen. null, wenn es keins gibt.
const ICON_TINT := {ATTACK: Color(1.0, 0.55, 0.15), MODIFIER: Color(0.35, 0.85, 1.0), AURA: Color(1.0, 0.85, 0.25),
		SUPPORT: Color(0.45, 0.95, 0.4)}
static var _icons := {}


static func icon(id: String, branch := "") -> Texture2D:
	var key := id + ("_" + branch if branch != "" else "")
	if not _icons.has(key):
		var path := "res://assets/ui/skills/%s.png" % key
		_icons[key] = load(path) if ResourceLoader.exists(path) else (icon(id) if branch != "" else null)
	return _icons[key]


static func icon_tint(id: String) -> Color:
	return ICON_TINT.get(DEFS[id]["type"], Color.WHITE) if DEFS.has(id) else Color.WHITE
