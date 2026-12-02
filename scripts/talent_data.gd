## Talentbaum des Helden (Wunsch Max, 2.12.): jede Heldenstufe gibt 1 Talentpunkt.
## Drei Äste mit je drei Talenten. Reihe 2 eines Astes ist ab 3 Punkten im Ast frei, Reihe 3 ab 6.
## Die Werte je Rang stehen in config.gd (talent_…), die Wirkung steckt in player.gd, combat.gd, skill_bar.gd, madness.gd.
class_name TalentData
extends RefCounted

const BRANCHES := ["Zähigkeit", "Kampf", "Licht"]
const TIER_POINTS := [0, 3, 6]   # so viele Punkte im Ast braucht Reihe 1/2/3

const DEFS := {
	"leben": {"name": "Lebenskraft", "branch": "Zähigkeit", "tier": 0, "max": 5},
	"haut": {"name": "Dicke Haut", "branch": "Zähigkeit", "tier": 1, "max": 3},
	"regen": {"name": "Zähes Fleisch", "branch": "Zähigkeit", "tier": 2, "max": 3},
	"kraft": {"name": "Wucht", "branch": "Kampf", "tier": 0, "max": 5},
	"tempo": {"name": "Flinke Hände", "branch": "Kampf", "tier": 1, "max": 3},
	"blut": {"name": "Blutdurst", "branch": "Kampf", "tier": 2, "max": 3},
	"docht": {"name": "Langer Docht", "branch": "Licht", "tier": 0, "max": 3},
	"trank": {"name": "Heilkunde", "branch": "Licht", "tier": 1, "max": 3},
	"schein": {"name": "Heller Schein", "branch": "Licht", "tier": 1, "max": 3},
	"klar": {"name": "Klarer Geist", "branch": "Licht", "tier": 2, "max": 3},
}


## „+15 maximales Leben je Rang“ – Text mit den aktuellen Werten.
static func desc(id: String) -> String:
	match id:
		"leben": return "+%d maximales Leben je Rang" % int(Config.talent_hp)
		"haut": return "−%d %% Schaden je Rang" % roundi(Config.talent_armor * 100)
		"regen": return ("+%.1f Leben pro Sekunde je Rang" % Config.talent_regen).replace(".", ",")
		"kraft": return "+%d %% Schaden je Rang" % roundi(Config.talent_damage * 100)
		"tempo": return "−%d %% Angriffszeit je Rang" % roundi(Config.talent_haste * 100)
		"blut": return "+%d Leben je besiegtem Gegner je Rang" % int(Config.talent_lifesteal)
		"docht": return "+%d s Laterne je Rang" % int(Config.talent_wick)
		"trank": return "Tränke heilen +%d %% je Rang" % roundi(Config.talent_potion * 100)
		"schein": return "Laterne leuchtet %d %% weiter je Rang" % roundi(Config.talent_shine * 100)
		"klar": return "Wahnsinn steigt %d %% langsamer je Rang" % roundi(Config.talent_calm * 100)
	return ""


static func in_branch(branch: String) -> Array:
	var out := []
	for id in DEFS:
		if id == "trank" and not Config.potions_enabled or id == "schein" and Config.potions_enabled:
			continue   # Tränke vorerst aus: statt „Heilkunde“ gibt es „Heller Schein“
		if DEFS[id]["branch"] == branch:
			out.append(id)
	return out
