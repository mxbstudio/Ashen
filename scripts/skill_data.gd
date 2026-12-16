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
	"sickle": {"name": "Sichelhieb", "short": "Sichel", "type": ATTACK, "elem": "Klinge",
			"desc": "Nahkampf-Bogen vor dem Helden. Gegen erschütterte Gegner doppelt (Zerschmettern)"},
	"bow": {"name": "Lichtpfeil", "short": "Pfeil", "type": ATTACK, "elem": "Klinge",
			"desc": "Lichtpfeil aus der Hand auf den nächsten Gegner. Trifft er Brennende: Flammenpfeil (Explosion)"},
	"ember": {"name": "Glutwurf", "short": "Glut", "type": ATTACK, "elem": "Feuer",
			"desc": "Brennendes Geschoss, setzt in Brand"},
	"bell": {"name": "Glockenschlag", "short": "Glocke", "type": ATTACK, "elem": "Klang",
			"desc": "Schockwelle rundum, stößt zurück und erschüttert. Entfacht Brennende"},
	"mend": {"name": "Labung", "short": "Labung", "type": MODIFIER, "elem": "Licht",
			"desc": "Nächster Treffer heilt"},
	"echo": {"name": "Echo", "short": "Echo", "type": MODIFIER, "elem": "Klang",
			"desc": "Nächster Angriff zweimal, Cast länger"},
	"sacrifice": {"name": "Opferlicht", "short": "Opfer", "type": MODIFIER, "elem": "Licht",
			"desc": "Nächster Angriff viel stärker, kostet Laternenlicht"},
	"kindle": {"name": "Zündschnur", "short": "Zünder", "type": MODIFIER, "elem": "Feuer",
			"desc": "Nächster Angriff setzt alle Getroffenen in Brand (macht Kombos möglich)"},
	"mirror": {"name": "Spiegel", "short": "Spiegel", "type": MODIFIER, "elem": "Licht",
			"desc": "Löst das Feld davor (links) noch einmal aus – Angriff schwächer, Modifikator ganz"},
	"oath": {"name": "Schwur", "short": "Schwur", "type": MODIFIER, "elem": "Licht",
			"desc": "Im LETZTEN Feld: ganze nächste Runde stärker. Sonst nur der nächste Angriff etwas"},
	# --- Licht-Skills: senken den Wahnsinn, stärker mit klarem Geist ---
	"purge": {"name": "Läuterung", "short": "Läutern", "type": ATTACK, "elem": "Licht", "light": true,
			"desc": "Lichtwelle rundum. Senkt den Wahnsinn. Stärker, je wahnsinniger du bist"},
	"lance": {"name": "Lichtlanze", "short": "Lanze", "type": ATTACK, "elem": "Licht", "light": true,
			"desc": "Lichtstrahl auf den nächsten Gegner. Senkt den Wahnsinn. Stärker, je wahnsinniger du bist"},
	"vigil": {"name": "Andacht", "short": "Andacht", "type": MODIFIER, "elem": "Licht", "light": true,
			"desc": "Trifft der nächste Angriff, sinkt der Wahnsinn um 1"},
	# --- dunkle Skills (nur bei Wahnsinn ab 25 im Angebot) ---
	"rift": {"name": "Schattenriss", "short": "Riss", "type": ATTACK, "elem": "Schatten", "dark": true,
			"desc": "Schattenklinge trifft alles in einer Linie. Nährt den Wahnsinn. Stärker, je klarer dein Geist ist"},
	"scream": {"name": "Leerenschrei", "short": "Schrei", "type": ATTACK, "elem": "Schatten", "dark": true,
			"desc": "Gegner rundum fliehen voller Furcht. Nährt den Wahnsinn. Stärker, je klarer dein Geist ist"},
	"pact": {"name": "Schattenpakt", "short": "Pakt", "type": MODIFIER, "elem": "Schatten", "dark": true,
			"desc": "Nächster Angriff stärker. Nährt den Wahnsinn. Stärker, je klarer dein Geist ist"},
	# --- Aura und Segen (zwölfter Chat, Inspiration League of Legends) ---
	"convert": {"name": "Bekehren", "short": "Bekehren", "type": AURA, "elem": "Seele",
			"desc": "Aura: Der erste Gegner, der dir zu nahe kommt, kämpft eine Weile für dich und zerfällt dann zu Asche. Bosse widerstehen"},
	"rally": {"name": "Weckruf", "short": "Weckruf", "type": SUPPORT, "elem": "Klang",
			"desc": "Verbündete in der Nähe schlagen kurz härter und schneller zu"},
	"lay": {"name": "Handauflegen", "short": "Hände", "type": SUPPORT, "elem": "Licht",
			"desc": "Heilt den am schwersten verletzten Verbündeten in der Nähe (nicht dich selbst)"},
	"ward": {"name": "Schutzwall", "short": "Wall", "type": SUPPORT, "elem": "Licht",
			"desc": "Schild auf den Bedrängtesten in der Nähe (auch dich): fängt Schaden ab"},
	# --- 20. Chat (Wunsch Max: „mehr Skills“, Inspiration League of Legends) ---
	"hook": {"name": "Kettenhaken", "short": "Haken", "type": ATTACK, "elem": "Klinge",
			"desc": "Kette zieht den ersten Gegner zu dir heran. Herangezogene sind kurz erschüttert (Sichel zerschmettert)"},
	"ashstorm": {"name": "Aschesturm", "short": "Sturm", "type": ATTACK, "elem": "Feuer",
			"desc": "Wirbel aus Glut und Asche, 3 s: Schaden über Zeit, verlangsamt. Brand springt im Sturm über"},
	"scythe": {"name": "Sense des Mondes", "short": "Sense", "type": ATTACK, "elem": "Schatten", "dark": true,
			"desc": "Weiter Hieb – trifft er nur einen, doppelter Schaden. Gegen Verängstigte kritisch. Nährt den Wahnsinn. Stärker, je klarer dein Geist ist"},
	"seeds": {"name": "Glutsaat", "short": "Saat", "type": ATTACK, "elem": "Feuer",
			"desc": "3 Glutsamen vor dir, explodieren bei Berührung und setzen in Brand. Glockenschlag zündet alle auf einmal"},
	"bind": {"name": "Fessellicht", "short": "Fessel", "type": ATTACK, "elem": "Licht", "light": true,
			"desc": "Lichtband fesselt den nächsten Gegner 1,5 s. Lichtpfeil trifft Gefesselte immer markiert. Senkt den Wahnsinn. Stärker, je wahnsinniger du bist"},
	"haste": {"name": "Hast", "short": "Hast", "type": MODIFIER, "elem": "Klang",
			"desc": "Nächster Angriff oder Segen kommt sofort (ohne Ausholen) – der Angriff macht nur halben Schaden"},
	"splinter": {"name": "Splitter", "short": "Splitter", "type": MODIFIER, "elem": "Klinge",
			"desc": "Nächster Angriff springt auf 2 weitere Gegner über (je 40 %)"},
	"bloodmoon": {"name": "Blutmond", "short": "Blutmond", "type": MODIFIER, "elem": "Schatten", "dark": true,
			"desc": "Nächster Angriff stiehlt Leben (30 % des Schadens). Nährt den Wahnsinn"},
	"knell": {"name": "Grabgeläut", "short": "Geläut", "type": AURA, "elem": "Klang",
			"desc": "Aura: Stirbt ein Gegner in deiner Nähe, schlägt eine Glocke – Schockwelle um ihn (kann Ketten bilden)"},
	"torchbearer": {"name": "Fackelträger", "short": "Fackel", "type": SUPPORT, "elem": "Licht",
			"desc": "Dein Laternenkreis wird 8 s größer (echtes Licht). Verbündete darin nehmen weniger Schaden"},
	"laststand": {"name": "Letzter Wall", "short": "L. Wall", "type": SUPPORT, "elem": "Licht",
			"desc": "12 s lang: Fällt ein Verbündeter in der Nähe unter 20 % Leben, ist er 2 s unverwundbar (einmal je Verbündetem)"},
}

## Ultimate (20. Chat): kein Feld in der Leiste, eigener runder Knopf (Taste U), ab Heldenstufe Config.ult_level.
const ULTIMATE := {"name": "Morgengrauen",
		"desc": "5 s lang wird es rund um dich taghell: alle Gegner darin sind sichtbar und fliehen voller Furcht"}

## Abzweigungen ab Stufe 3: [Name, Regel]
const BRANCHES := {
	"sickle": {"a": ["Langer Schnitt", "Eine Wabe mehr Reichweite (jede Form), −15 % Schaden"],
			"b": ["Ernte", "Gegner unter 25 % Leben sterben sofort"]},
	"bow": {"a": ["Weitschuss", "Zwei Waben mehr Reichweite (jede Form)"],
			"b": ["Markieren", "Getroffene sind 4 s markiert: +35 % Schaden von allem"]},
	"ember": {"a": ["Flächenbrand", "Aufprall setzt alle in 2,5 m in Brand"],
			"b": ["Funkentod", "Brennende Gegner explodieren beim Tod"]},
	"bell": {"a": ["Sog", "Zieht Gegner heran statt wegzustoßen"],
			"b": ["Lichtglocke", "Jeder getroffene Gegner gibt 1 s Laternenlicht"]},
	"mend": {"a": ["Lebensband", "Jeder Treffer heilt, aber nur 25 %"],
			"b": ["Überfluss", "Heilung über das Maximum füllt die Laterne"]},
	"echo": {"a": ["Nachhall", "Kein längerer Cast, Wiederholung nur 60 %"],
			"b": ["Dreiklang", "Dreimal statt zweimal, Cast ×2,2"]},
	"sacrifice": {"a": ["Blutopfer", "Kostet 6 Leben statt Laternenlicht"],
			"b": ["Wahnopfer", "Kostet nichts – nährt aber den Wahn (+5)"]},
	"kindle": {"a": ["Ölbrand", "Brand doppelt so stark"],
			"b": ["Schwelbrand", "Brand dauert dreimal so lange"]},
	"mirror": {"a": ["Klarer Spiegel", "Kopierter Angriff mit vollem Schaden"],
			"b": ["Dunkler Spiegel", "Kopiert Modifikatoren doppelt, Angriffe gar nicht"]},
	"oath": {"a": ["Ewiger Schwur", "Wirkt in jedem Feld als Runden-Bonus, aber nur +15 %"],
			"b": ["Blutschwur", "Im letzten Feld +50 %, kostet 3 Leben pro Runde"]},
	"purge": {"a": ["Heilige Flamme", "Getroffene brennen"],
			"b": ["Reinigung", "Senkt den Wahnsinn doppelt, halber Schaden"]},
	"lance": {"a": ["Durchbohren", "Trifft alle Gegner auf der Linie"],
			"b": ["Blenden", "Ziel ist 2 s erschüttert (Sichel zerschmettert)"]},
	"vigil": {"a": ["Tiefe Andacht", "Senkt den Wahnsinn doppelt"],
			"b": ["Lichtsegen", "Nächster Angriff zusätzlich +20 % Schaden"]},
	"rift": {"a": ["Schlund", "Linie doppelt so lang"],
			"b": ["Blutriss", "Heilt um 20 % des Schadens"]},
	"scream": {"a": ["Grauen", "Furcht doppelt so lange"],
			"b": ["Seelenraub", "Jeder Getroffene gibt 2 s Laternenlicht"]},
	"pact": {"a": ["Tiefer Pakt", "Doppelte Wirkung, doppelter Wahn"],
			"b": ["Stiller Pakt", "Nährt den Wahn nicht, halbe Wirkung"]},
	"convert": {"a": ["Gefolgschaft", "Bekehrte bleiben doppelt so lange"],
			"b": ["Glutseele", "Bekehrte zerbersten am Ende in Flammen"]},
	"rally": {"a": ["Sturmruf", "Verbündete laufen auch schneller"],
			"b": ["Kriegsruf", "Doppelte Dauer, halber Umkreis"]},
	"lay": {"a": ["Kette", "Heilt 3 Verbündete, je 50 %"],
			"b": ["Quell", "Heilt alle in 4 m über 4 s"]},
	"ward": {"a": ["Dornen", "Wer den Schild trifft, verletzt sich selbst"],
			"b": ["Mauerschluss", "Alle in 4 m, je halber Schild"]},
	"hook": {"a": ["Enterhaken", "Zieht dich zum Gegner hin statt ihn zu dir"],
			"b": ["Doppelkette", "Trifft die ersten 2 Gegner"]},
	"ashstorm": {"a": ["Wanderwirbel", "Der Sturm wandert mit dir mit"],
			"b": ["Feuersturm", "Bleibt liegen, aber viel größer"]},
	"scythe": {"a": ["Rückhieb", "Schlägt gleich noch einmal zurück (60 %)"],
			"b": ["Mondhunger", "Heilt dich um 2 je getroffenem Gegner"]},
	"seeds": {"a": ["Streusaat", "5 kleinere Samen"],
			"b": ["Glutkern", "Ein großer Samen mit doppeltem Schaden"]},
	"bind": {"a": ["Lichtkette", "Springt auf einen 2. Gegner über"],
			"b": ["Bannstrahl", "Fesselt 3 s, aber nur ein Ziel"]},
	"haste": {"a": ["Eile", "Die nächsten 2 Angriffe halb so lang statt einer sofort"],
			"b": ["Flinke Füße", "Dazu läufst du 3 s schneller"]},
	"splinter": {"a": ["Scherbenregen", "4 Ziele, je 25 %"],
			"b": ["Spaltsplitter", "Splitter erschüttern"]},
	"bloodmoon": {"a": ["Blutband", "Heilt auch Verbündete in der Nähe"],
			"b": ["Roter Mond", "60 % Lebensraub, kostet 5 Leben"]},
	"knell": {"a": ["Dröhnen", "Die Welle erschüttert"],
			"b": ["Totenruhe", "Jede Welle senkt den Wahnsinn um 2"]},
	"torchbearer": {"a": ["Glutbote", "Entzündet erloschene Fackeln in der Nähe neu"],
			"b": ["Brennender Kreis", "Gegner im Kreis brennen"]},
	"laststand": {"a": ["Eigener Wall", "Gilt auch für dich"],
			"b": ["Wiedergeburt", "Dazu volle Heilung, Ausholen doppelt so lang"]},
}


## 42. Chat (Max): Kette – der vorige Skill verändert den nächsten. Art: N Nahkampf, F Fernkampf, R Rundum, S Segen.
const KIND := {"sickle": "N", "scythe": "N", "rift": "N", "bow": "F", "ember": "F", "lance": "F", "hook": "F",
		"bind": "F", "seeds": "F", "bell": "R", "purge": "R", "scream": "R", "ashstorm": "R"}
## Übergang (vorige Art + nächste Art) → Name. Wirkung in combat.gd (perform/support) und skill_bar.current_cast_time.
const TRANSITIONS := {"NN": "Nachsetzen", "NF": "Absprung", "NR": "Weiter Schwung", "NS": "Atemzug",
		"FN": "Vorstoß", "FF": "Doppelschuss", "FR": "Fernwelle", "FS": "Weitruf",
		"RN": "Sog", "RF": "Fächer", "RR": "Nachhall", "RS": "Segenskreis",
		"SN": "Lichtklinge", "SF": "Gesegneter Schuss", "SR": "Schildwelle", "SS": "Doppelsegen"}


## Art für die Ketten-Übergänge. Eine andere Form als die Grundform bringt ihre eigene Art mit (56. Chat).
static func kind(id: String, form := "") -> String:
	if is_support(id):
		return "S"
	return FORMS[form][1] if form != "" and form != base_form(id) else KIND.get(id, "")


## Reichweiten-Formen (56. Chat, Wunsch Max): die Form sagt, WO ein Angriff trifft, der Skill, WAS passiert.
## Angezeigt in den 2-m-Waben am Boden. [Name, Art für die Kette, nötige Stufe der Kampfschule (0 = Grundformen)]
## 16.12. (Max): jede Wabe hat eine Schadensfarbe, jede Form drei Stufen (Waben in FormPatterns, Kampfschule hebt sie).
const FORMS := {"line": ["Linie", "F", 0], "cone": ["Fächer", "N", 0], "ring": ["Nova", "R", 0], "far": ["Ferner Kreis", "F", 0],
		"star": ["Stern", "R", 1], "outer": ["Außenring", "R", 1], "trident": ["Dreizack", "F", 1],
		"wall": ["Querriegel", "N", 2], "trail": ["Spur", "N", 2], "crescent": ["Halbmond", "N", 2], "ripple": ["Wellen", "R", 2],
		"chain": ["Sprungkette", "F", 3], "roll": ["Wandernder Kreis", "F", 3], "rain": ["Streuregen", "F", 3],
		"charge": ["Ansturm", "N", 3]}
const FORM_DESC := {"line": "gerade nach vorn", "cone": "Bogen vor dir", "ring": "alle Waben um dich",
		"far": "Einschlag auf die dichteste Gruppe", "star": "6 Strahlen um dich", "outer": "nur auf Abstand",
		"trident": "drei Linien nach vorn", "wall": "Wand quer vor dir, stößt zurück",
		"trail": "die Waben, über die du gelaufen bist", "crescent": "Sichelbogen, der Platz vor dir bleibt frei",
		"ripple": "Nova, die nachhallt", "chain": "springt von Gegner zu Gegner", "roll": "ein Kreis rollt nach vorn",
		"rain": "Einschläge verstreut vor dir", "charge": "vorstürmen, am Ende Aufprall"}
## Schadensfarben der Waben (Max: Gelb, Orange, Rot, Lila) und ihr Anteil am Schaden des Skills.
const TIER_COLORS := [Color(0, 0, 0, 0), Color(0.91, 0.71, 0.09), Color(0.88, 0.34, 0.04), Color(0.7, 0.12, 0.09), Color(0.54, 0.23, 0.77)]
const TIER_DAMAGE := [0.0, 0.25, 0.5, 0.75, 1.0]
## Formen je Angriff, die erste ist die Grundform (wirkt wie bisher). Die anderen ab Skill-Stufe 2.
const SKILL_FORMS := {"sickle": ["cone", "ring", "line"], "scythe": ["cone", "ring"], "rift": ["line", "far", "ring"],
		"bow": ["line", "cone", "ring", "far"], "ember": ["line", "cone", "far"], "lance": ["line", "ring", "far"],
		"hook": ["line", "cone", "ring"], "bind": ["line", "far"], "seeds": ["line", "ring", "far"],
		"bell": ["ring", "cone", "far"], "purge": ["ring", "line", "far"], "scream": ["ring", "cone"],
		"ashstorm": ["ring", "far"]}


## Erlaubte Formen eines Angriffs: seine eigenen und die in der Kampfschule gekauften.
static func forms_for(id: String, bought: Array) -> Array:
	if not SKILL_FORMS.has(id):
		return []
	var out: Array = SKILL_FORMS[id].duplicate()
	for f in bought:
		if not out.has(f):
			out.append(f)
	return out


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
		ATTACK: return "Angriff"
		MODIFIER: return "Modifikator"
		AURA: return "Aura"
		SUPPORT: return "Segen"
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
	var dmg := "+%d %% Schaden" % int(Config.skill_damage_per_level * 100)
	match id:
		"sickle": return "%s, +%.1f m Reichweite" % [dmg, Config.sickle_range_per_level]
		"bow", "rift", "scream", "purge", "lance", "hook", "ashstorm", "scythe", "seeds", "bind": return dmg
		"vigil": return "senkt den Wahnsinn um 0,3 mehr"
		"ember": return "%s, +%.1f Brand/s" % [dmg, Config.ember_burn_per_level]
		"bell": return "%s, +%.1f m Radius" % [dmg, Config.bell_radius_per_level]
		"mend": return "+%d Heilung" % int(Config.mend_heal_per_level)
		"echo": return "Angriff dauert weniger lang"
		"sacrifice": return "+%.1f× Schaden" % Config.sacrifice_per_level
		"kindle": return "+%.1f Brand/s" % Config.kindle_per_level
		"mirror": return "Kopie +%d %% Schaden" % int(Config.mirror_per_level * 100)
		"oath": return "Runden-Bonus +%d %%" % int(Config.oath_per_level * 100)
		"pact": return "+10 % Wirkung"
		"convert": return "1 Bekehrter mehr gleichzeitig, +%d s" % int(Config.convert_time_per_level)
		"rally": return "+%d %% Schaden" % int(Config.rally_per_level * 100)
		"lay": return "+%d Heilung" % int(Config.lay_heal_per_level)
		"ward": return "+%d Schild" % int(Config.ward_per_level)
		"haste": return "auch der Angriff danach holt 10 % schneller aus"
		"splinter": return "Splitter +10 % Schaden"
		"bloodmoon": return "+10 % Lebensraub"
		"knell": return "Welle +30 % Schaden"
		"torchbearer": return "+2 s, Kreis größer"
		"laststand": return "+3 s Wachzeit"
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
