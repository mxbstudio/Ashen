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
			"desc": "Melee arc in front of the hero. Double damage vs. staggered enemies (Shatter)"},
	"bow": {"name": "Light Arrow", "short": "Arrow", "type": ATTACK, "elem": "Blade",
			"desc": "Arrow of light from the hand at the nearest enemy. Hits burning targets: Flame Arrow (explosion)"},
	"ember": {"name": "Ember Hurl", "short": "Ember", "type": ATTACK, "elem": "Fire",
			"desc": "Burning projectile, sets on fire"},
	"bell": {"name": "Bell Toll", "short": "Bell", "type": ATTACK, "elem": "Resonance",
			"desc": "Shockwave all around, knocks back and staggers. Kindles burning targets"},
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
			"desc": "Wave of light all around. Lowers madness. Stronger the madder you are"},
	"lance": {"name": "Lance of Light", "short": "Lance", "type": ATTACK, "elem": "Light", "light": true,
			"desc": "Beam of light at the nearest enemy. Lowers madness. Stronger the madder you are"},
	"vigil": {"name": "Devotion", "short": "Devotion", "type": MODIFIER, "elem": "Light", "light": true,
			"desc": "If the next attack hits, madness drops by 1"},
	# --- dunkle Skills (nur bei Wahnsinn ab 25 im Angebot) ---
	"rift": {"name": "Shadowrend", "short": "Rift", "type": ATTACK, "elem": "Shadow", "dark": true,
			"desc": "Shadow blade hits everything in a line. Feeds madness. Stronger the clearer your mind"},
	"scream": {"name": "Void Scream", "short": "Scream", "type": ATTACK, "elem": "Shadow", "dark": true,
			"desc": "Nearby enemies flee in terror. Feeds madness. Stronger the clearer your mind"},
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
			"desc": "A chain pulls the first enemy to you. Pulled enemies are briefly staggered (Reap shatters)"},
	"ashstorm": {"name": "Ash Storm", "short": "Storm", "type": ATTACK, "elem": "Fire",
			"desc": "Whirl of embers and ash, 3 s: damage over time, slows. Burning spreads within the storm"},
	"scythe": {"name": "Scythe of the Moon", "short": "Scythe", "type": ATTACK, "elem": "Shadow", "dark": true,
			"desc": "Wide swing – if it hits only one, double damage. Critical vs. terrified enemies. Feeds madness. Stronger the clearer your mind"},
	"seeds": {"name": "Ember Seeds", "short": "Seeds", "type": ATTACK, "elem": "Fire",
			"desc": "3 ember seeds in front of you, explode on contact and set on fire. Bell Toll detonates them all at once"},
	"bind": {"name": "Binding Light", "short": "Bind", "type": ATTACK, "elem": "Light", "light": true,
			"desc": "A band of light binds the nearest enemy for 1.5 s. Light Arrow always marks bound targets. Lowers madness. Stronger the madder you are"},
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
			"desc": "A white dome of light around you for 6 s: absorbs damage, enemy shots shatter on it, enemies are pushed out"},
	"laststand": {"name": "Last Stand", "short": "L. Stand", "type": SUPPORT, "elem": "Light",
			"desc": "For 12 s: when a nearby ally drops below 20 % health, they are invulnerable for 2 s (once per ally)"},
}

## Ultimate (20. Chat): kein Feld in der Leiste, eigener runder Knopf (Taste U), ab Heldenstufe Config.ult_level.
const ULTIMATE := {"name": "Daybreak",
		"desc": "For 5 s it becomes bright as day around you: all enemies inside are revealed and flee in terror"}

## Abzweigungen ab Stufe 3: [Name, Regel]
const BRANCHES := {
	"sickle": {"a": ["Long Cut", "One more hex of range (any shape), −15 % damage"],
			"b": ["Harvest", "Enemies below 25 % health die instantly"]},
	"bow": {"a": ["Far Shot", "Two more hexes of range (any shape)"],
			"b": ["Mark", "Hit targets are marked for 4 s: +35 % damage from everything"]},
	"ember": {"a": ["Wildfire", "Impact sets everything within 2.5 m on fire"],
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
	"lance": {"a": ["Pierce", "Hits all enemies on the line"],
			"b": ["Blind", "Target is staggered for 2 s (Reap shatters)"]},
	"vigil": {"a": ["Deep Devotion", "Lowers madness twice as much"],
			"b": ["Light Blessing", "Next attack also +20 % damage"]},
	"rift": {"a": ["Maw", "Line twice as long"],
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
	"hook": {"a": ["Grappling Hook", "Pulls you to the enemy instead of the enemy to you"],
			"b": ["Double Chain", "Hits the first 2 enemies"]},
	"ashstorm": {"a": ["Wandering Whirl", "The storm moves with you"],
			"b": ["Firestorm", "Stays in place, but much larger"]},
	"scythe": {"a": ["Backswing", "Strikes back once more right away (60 %)"],
			"b": ["Moon Hunger", "Heals you for 2 per enemy hit"]},
	"seeds": {"a": ["Scatter Seeds", "5 smaller seeds"],
			"b": ["Ember Core", "One large seed with double damage"]},
	"bind": {"a": ["Light Chain", "Jumps to a 2nd enemy"],
			"b": ["Banishing Ray", "Binds for 3 s, but only one target"]},
	"haste": {"a": ["Hurry", "The next 2 attacks take half as long instead of one being instant"],
			"b": ["Quick Feet", "You also move faster for 3 s"]},
	"splinter": {"a": ["Shard Rain", "4 targets, 25 % each"],
			"b": ["Cleaving Splinters", "Splinters stagger"]},
	"bloodmoon": {"a": ["Bloodbond", "Also heals nearby allies"],
			"b": ["Red Moon", "60 % life steal, costs 5 health"]},
	"knell": {"a": ["Boom", "The wave staggers"],
			"b": ["Rest of the Dead", "Each wave lowers madness by 2"]},
	"torchbearer": {"a": ["Ember Herald", "Relights extinguished torches nearby"],
			"b": ["Burning Circle", "Enemies in the circle burn"]},
	"dome": {"a": ["Mirror Dome", "Shattered shots strike back at their thrower"],
			"b": ["Wide Dome", "Radius +50 %, absorbs 30 % less"]},
	"laststand": {"a": ["Own Wall", "Also applies to you"],
			"b": ["Rebirth", "Plus a full heal, wind-up twice as long"]},
}


## 42. Chat (Max): Kette – der vorige Skill verändert den nächsten. Art: N Nahkampf, F Fernkampf, R Rundum, S Segen.
const KIND := {"sickle": "N", "scythe": "N", "rift": "N", "bow": "F", "ember": "F", "lance": "F", "hook": "F",
		"bind": "F", "seeds": "F", "bell": "R", "purge": "R", "scream": "R", "ashstorm": "R"}
## Übergang (vorige Art + nächste Art) → Name. Wirkung in combat.gd (perform/support) und skill_bar.current_cast_time.
const TRANSITIONS := {"NN": "Follow-up", "NF": "Leap", "NR": "Wide Swing", "NS": "Breath",
		"FN": "Thrust", "FF": "Double Shot", "FR": "Far Wave", "FS": "Far Call",
		"RN": "Pull", "RF": "Fan", "RR": "Reverb", "RS": "Circle of Blessing",
		"SN": "Light Blade", "SF": "Blessed Shot", "SR": "Shield Wave", "SS": "Double Blessing"}


## Art für die Ketten-Übergänge. Eine andere Form als die Grundform bringt ihre eigene Art mit (56. Chat).
static func kind(id: String, form := "") -> String:
	if is_support(id):
		return "S"
	return FORMS[form][1] if form != "" and form != base_form(id) else KIND.get(id, "")


## Reichweiten-Formen (56. Chat, Wunsch Max): die Form sagt, WO ein Angriff trifft, der Skill, WAS passiert.
## Angezeigt in den 2-m-Waben am Boden. [Name, Art für die Kette, nötige Stufe der Kampfschule]
## 16.12. (Max): jede Wabe hat eine Schadensfarbe, jede Form drei Stufen (Waben in FormPatterns, Kampfschule hebt sie).
const FORMS := {"line": ["Line", "F", 1], "cone": ["Fan", "N", 1], "ring": ["Nova", "R", 1], "far": ["Far Circle", "F", 1],
		"star": ["Star", "R", 1], "outer": ["Outer Ring", "R", 1], "trident": ["Trident", "F", 1],
		"wall": ["Crossbar", "N", 2], "trail": ["Trail", "N", 2], "crescent": ["Crescent", "N", 2], "ripple": ["Waves", "R", 2],
		"chain": ["Leaping Chain", "F", 3], "roll": ["Rolling Circle", "F", 3], "rain": ["Scatter Rain", "F", 3],
		"charge": ["Charge", "N", 3]}
const FORM_DESC := {"line": "straight ahead", "cone": "arc in front of you", "ring": "all hexes around you",
		"far": "impact on the densest group", "star": "6 rays around you", "outer": "only at a distance",
		"trident": "three lines ahead", "wall": "wall across in front of you, knocks back",
		"trail": "the hexes you walked over", "crescent": "sickle arc, the space in front of you stays clear",
		"ripple": "a nova that echoes", "chain": "jumps from enemy to enemy", "roll": "a circle rolls forward",
		"rain": "impacts scattered in front of you", "charge": "charge forward, impact at the end"}
## Schadensfarben der Waben (Max: Gelb, Orange, Rot, Lila) und ihr Anteil am Schaden des Skills.
const TIER_COLORS := [Color(0, 0, 0, 0), Color(0.91, 0.71, 0.09), Color(0.88, 0.34, 0.04), Color(0.7, 0.12, 0.09), Color(0.54, 0.23, 0.77)]
const TIER_DAMAGE := [0.0, 0.25, 0.5, 0.75, 1.0]
## Formen je Angriff (17.12., Max): die erste ist die Grundform, die hat jeder Skill von Anfang an. Die übrigen
## passen zu diesem Skill, müssen aber erst in der Kampfschule gekauft werden (gekauft gilt für alle passenden Skills).
const SKILL_FORMS := {"sickle": ["cone", "ring", "line", "crescent", "wall", "charge", "star"],
		"scythe": ["cone", "ring", "crescent", "outer", "trail"], "rift": ["line", "far", "ring", "wall", "trail", "charge"],
		"bow": ["line", "cone", "ring", "far", "trident", "rain", "chain"],
		"ember": ["line", "cone", "far", "rain", "roll", "trident"], "lance": ["line", "ring", "far", "trident", "charge", "chain"],
		"hook": ["line", "cone", "ring", "chain", "wall"], "bind": ["line", "far", "chain", "outer"],
		"seeds": ["line", "ring", "far", "rain", "trail", "roll"], "bell": ["ring", "cone", "far", "ripple", "outer", "star"],
		"purge": ["ring", "line", "far", "star", "roll", "ripple"], "scream": ["ring", "cone", "ripple", "outer", "crescent"],
		"ashstorm": ["ring", "far", "ripple", "rain", "star", "trail"]}


## Erlaubte Formen eines Angriffs: seine Grundform und die passenden, in der Kampfschule gekauften.
static func forms_for(id: String, bought: Array) -> Array:
	if not SKILL_FORMS.has(id):
		return []
	return SKILL_FORMS[id].filter(func(f): return f == base_form(id) or bought.has(f))


## Skills, die eine Form kaufen und nutzen können (Grundform zählt nicht – die haben sie schon).
static func users_of(form: String) -> Array:
	return SKILL_FORMS.keys().filter(func(id): return SKILL_FORMS[id].has(form) and base_form(id) != form)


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
		"sickle": return "%s, +%.1f m range" % [dmg, Config.sickle_range_per_level]
		"bow", "rift", "scream", "purge", "lance", "hook", "ashstorm", "scythe", "seeds", "bind": return dmg
		"vigil": return "lowers madness by 0.3 more"
		"ember": return "%s, +%.1f burn/s" % [dmg, Config.ember_burn_per_level]
		"bell": return "%s, +%.1f m radius" % [dmg, Config.bell_radius_per_level]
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
