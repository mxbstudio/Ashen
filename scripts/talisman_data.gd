## Talismane (Ausrüstung): biegen die Regeln der Skill-Leiste um.
## Fundorte (28. Chat): nur noch selten von Bossen (rune_drops.gd).
## Der Hüter trägt höchstens Config.talisman_slots gleichzeitig; anlegen im Menü „Leiste“ (überall).
class_name TalismanData
extends RefCounted

const DEFS := {
	"pendulum": {"name": "Pendulum",
			"desc": "The bar swings: left → right → back"},
	"chalice": {"name": "Empty Chalice",
			"desc": "Empty slots aren't skipped: short pause, +3 s lantern light"},
	"bellrope": {"name": "Bell Rope",
			"desc": "Every 3rd attack triggers twice"},
	"ashheart": {"name": "Ash Heart",
			"desc": "+40 % damage while the lantern is below 30 %"},
	"crown": {"name": "Ember Crown",
			"desc": "All attacks set lightly on fire (2/s)"},
	"palehand": {"name": "Pale Hand",
			"desc": "Modifiers apply to the next TWO attacks"},
	"wick": {"name": "Silent Wick",
			"desc": "Lantern burns 30 % slower, but the bar runs 15 % slower"},
	"haste": {"name": "Haste Amulet",
			"desc": "Casts 25 % faster, but you take 20 % more damage"},
	"lens": {"name": "Splinter Lens",
			"desc": "Light Arrow, Ember and Rift hit one more enemy"},
	"deathbell": {"name": "Death Bell",
			"desc": "Every enemy killed charges the current cast by 30 %"},
	"hearthstone": {"name": "Hearthstone",
			"desc": "At the fortress fire, madness drops three times as fast"},
	"embercharm": {"name": "Ember Amulet",
			"desc": "Madness also drops at the gate fires"},
	"madstone": {"name": "Madstone",
			"desc": "Dark skills +50 % damage, but madness rises twice as fast"},
	# Endgame-Builds (builds/build_data.gd): liegen erst ab Config.build_charm_night irgendwo
	"sootlung": {"name": "Soot Lung", "late": true,
			"desc": "Whatever dies burning sets the four nearest enemies alight"},
	"gravedirt": {"name": "Grave Dirt", "late": true,
			"desc": "Two slain enemies may rise and serve you. At dawn your risen haul wood and stone, and two of them stay"},
	"ashthread": {"name": "Ash Thread", "late": true,
			"desc": "Your dashes leave up to three lines. Stand still for a breath and they all cut at once. A dash through three enemies, or a cut that hits, readies your dash"},
}


static func name_of(id: String) -> String:
	return DEFS[id]["name"] if DEFS.has(id) else id


static func desc_of(id: String) -> String:
	return DEFS[id]["desc"] if DEFS.has(id) else ""
