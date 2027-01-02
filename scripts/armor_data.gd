## Rüstung des Helden (Max, 30.12.): vier Teile, jedes aus Futter und Schale, selbst gemacht an der Werkbank in der
## Schmiede (ui/armor_bench.gd). Ein Teil: {"lin": Futter, "sh": Schale, "q": Güte 0–2}. Tausch, Kosten und das Können
## des Schmieds: fortress/crafting.gd. Angelegt: player.armor (Zone → Teil), Netze: assets/look/ruestung/<zone>_<schale>.
class_name ArmorData
extends RefCounted

## w = Anteil am Körper (zusammen 1), k = Materialmenge
const ZONES := {
	"chest": {"name": "Chest", "w": 0.4, "k": 2},
	"shoulders": {"name": "Shoulders", "w": 0.25, "k": 1},
	"bracer": {"name": "Bracer", "w": 0.15, "k": 1},
	"boots": {"name": "Boots", "w": 0.2, "k": 1},
}
## Das Futter ist zugleich die Ware, die es kostet (je Teil eine).
const LININGS := {
	"stoff": {"name": "Quilted cloth", "short": "embers heal more", "heal": 0.2, "hp": 0.0,
			"text": "Eight layers of cloth, sewn into channels. It breathes, so embers heal you more."},
	"haeute": {"name": "Hide", "short": "more health", "heal": 0.0, "hp": 20.0,
			"text": "Raw hide under the shell. Stiff and warm: more health."},
}
## hp = Leben, wt = Gewicht (bremst), c = Kosten je Materialmenge k, c1 = einmalig je Teil,
## trait = Eigenheit, sobald mindestens der halbe Körper diese Schale trägt
const SHELLS := {
	"leather": {"name": "Leather", "short": "light", "hp": 45.0, "wt": 0, "c": {"leder": 1}, "c1": {}, "step": "leather",
			"text": "Soaked, heated and pulled over a form until it sets like wood. Without leather, raw hide will do.", "trait": "Dash returns 15 % faster"},
	"mail": {"name": "Mail", "short": "supple", "hp": 65.0, "wt": 1, "c": {"eisen": 1}, "c1": {"leder": 1}, "step": "mail",
			"text": "Every ring holds four others, each one riveted shut. Claws slide off.", "trait": "15 % less damage from small enemies"},
	"lamellar": {"name": "Lamellar", "short": "layered", "hp": 75.0, "wt": 1, "c": {"eisen": 1}, "c1": {"leder": 1}, "step": "lamellar",
			"text": "Small plates laced row over row. They shift and share the blow.", "trait": "First hit after 8 s is 40 % weaker"},
	"plate": {"name": "Plate", "short": "heavy", "hp": 100.0, "wt": 2, "c": {"eisen": 1, "holzkohle": 1}, "c1": {"eisen": 1}, "step": "plate",
			"text": "One sheet, hammered hollow at orange heat, then quenched. Strong, but it slows you.", "trait": "25 % less damage from heavy blows"},
}
const QUALITY := ["Rough", "Clean", "Masterwork"]
const QUALITY_FACTOR := [1.0, 1.1, 1.2]
const BOOTS_SPEED := 0.1          # Stiefel an: schneller laufen
const WEIGHT_SPEED := 0.04        # je Gewicht (ganzer Körper): langsamer
const SMALL := ["crawler", "crow"]       # Kette (Run.foe_kind)
const HEAVY := ["breaker", "boss"]       # Platte


## Werte einer ganzen Rüstung: hp, heal und speed (Anteile), traits (Schalen, deren Eigenheit gilt).
static func sum(armor: Dictionary) -> Dictionary:
	var out := {"hp": 0.0, "heal": 0.0, "speed": BOOTS_SPEED if armor.has("boots") else 0.0, "traits": []}
	var share := {}
	for z in armor:
		var p: Dictionary = armor[z]
		var w: float = ZONES[z]["w"]
		var f: float = w * QUALITY_FACTOR[p["q"]]
		out["hp"] += (SHELLS[p["sh"]]["hp"] + LININGS[p["lin"]]["hp"]) * f
		out["heal"] += LININGS[p["lin"]]["heal"] * f
		out["speed"] -= SHELLS[p["sh"]]["wt"] * w * WEIGHT_SPEED
		share[p["sh"]] = share.get(p["sh"], 0.0) + w
	for s in share:
		if share[s] >= 0.499:
			out["traits"].append(s)
	return out


## Material, das in einem Teil steckt.
static func parts(zone: String, p: Dictionary) -> Dictionary:
	if p.is_empty():
		return {}
	var out := {p["lin"]: 1}
	var s: Dictionary = SHELLS[p["sh"]]
	for g in s["c"]:
		out[g] = out.get(g, 0) + s["c"][g] * ZONES[zone]["k"]
	for g in s["c1"]:
		out[g] = out.get(g, 0) + s["c1"][g]
	return out


## Gespeicherte Rüstung prüfen. gear: Teile bis 30.12. („torso“ = Mail Armor, „schuhe“ = Leather Boots).
static func load_data(d: Dictionary, gear := []) -> Dictionary:
	var out := {}
	if "torso" in gear:
		for z in ["chest", "shoulders", "bracer"]:
			out[z] = {"lin": "haeute", "sh": "mail", "q": 1}
	if "schuhe" in gear:
		out["boots"] = {"lin": "stoff", "sh": "leather", "q": 1}
	for z in d:
		if ZONES.has(z) and LININGS.has(d[z].get("lin")) and SHELLS.has(d[z].get("sh")):
			out[z] = {"lin": d[z]["lin"], "sh": d[z]["sh"], "q": clampi(int(d[z].get("q", 0)), 0, 2)}
	return out
