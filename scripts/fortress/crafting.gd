## Handwerk fürs Dorf (aus fortress.gd ausgelagert, 20.12.): Werkzeug (Abnutzung, Stufen), Ausrüstung und Runenwörter
## für den Held bestellen, Ausrüstung für Wachen, Techniken und Karren. fort = die Festung.
class_name Crafting
extends RefCounted

const SaveGameScript := preload("res://scripts/save_game.gd")
const GearDropScript := preload("res://scripts/fortress/gear_drop.gd")

var tool_wear := 0.0               # angesammelte Abnutzung; bei 1,0 zerbricht ein Werkzeug
var tools := {"wood": 0, "stone": 0, "food": 0}   # Werkzeug-Stufen: Axt, Spitzhacke, Sammelkorb
var gear_orders: Array = []        # bestellte Ausrüstung für den Held (noch nicht angelegt), siehe gear_next()

var fort: Fortress   # die Festung


func _init(host: Fortress) -> void:
	fort = host


## Werkzeug nutzt sich ab: units = so viel wurde gerade mit Werkzeug gearbeitet (gesammelt, gefällt, hergestellt).
## Je Config.tool_units_per_tool Einheiten zerbricht eins.
func wear_tools(units: float) -> void:
	if fort.amount("werkzeug") <= 0.0 or Config.tool_units_per_tool <= 0:
		return
	tool_wear += units / float(Config.tool_units_per_tool)
	while tool_wear >= 1.0 and fort.amount("werkzeug") > 0.0:
		tool_wear -= 1.0
		fort.add_good("werkzeug", -1.0)
		var left := int(fort.amount("werkzeug"))
		if left == 0:
			tool_wear = 0.0
			fort.message.emit("The last tool has broken – work is slow now.")
		else:
			fort.message.emit("A tool has broken (%d left)." % left)


## Arbeitstempo durch Werkzeug: mit Werkzeug 1, ohne Config.no_tool_speed (langsamer).
func tool_speed() -> float:
	return 1.0 if fort.amount("werkzeug") > 0.0 else Config.no_tool_speed


## Ausrüstung für den Held (Wunsch Max, achter Chat): das erste bestellte Teil, das Schmiede b fertigen kann ("" = keins).
## Jede Bestellung: {"slot": "waffe", "made": false}; ist sie fertig, kommt sie ins Lager und der Held legt sie an.
func gear_next(b: Node3D) -> String:
	for o in gear_orders:
		if not o["made"] and lacks(GearData.DEFS[o["slot"]]["in"], b).is_empty():
			return o["slot"]
	return ""


## Was hält eine Bestellung in Schmiede b auf? Auf Eisen und Kohle wartet sie. Fehlt etwas anderes (Leder, Stoff, Bretter),
## kommt erst die nächste dran – sonst hielt sie das ganze Eisen fest und die Schmiede stand still (26.12.).
## spare: nur was die Bestellungen des Helden übrig lassen.
func lacks(need: Dictionary, b: Node3D, spare := false) -> Array:
	return need.keys().filter(func(g): return not g in ["eisen", "holzkohle"] \
			and fort.amount(g) - (on_order(g) if spare else 0) + b.input.get(g, 0.0) + b.incoming.get(g, 0.0) < need[g])


## So viel von Ware g steckt in offenen Bestellungen des Helden und im vorgemerkten Rüstungsteil.
func on_order(g: String) -> int:
	var n: int = armor_missing(wish).get(g, 0) if not wish.is_empty() else 0
	for o in gear_orders:
		if not o["made"]:
			n += GearData.DEFS[o["slot"]]["in"].get(g, 0)
	return n


## Eine Werkstatt hat dieses Teil fertig.
func gear_crafted(slot: String) -> void:
	for o in gear_orders:
		if o["slot"] == slot:
			o["made"] = true


func gear_ordered(slot: String) -> bool:
	for o in gear_orders:
		if o["slot"] == slot:
			return true
	return false


## Warum kann dieses Teil gerade nicht bestellt werden? "" = es geht.
func gear_blocker(slot: String) -> String:
	var p := fort.get_tree().get_first_node_in_group("player")
	if p == null:
		return "no hero"
	if p.gear.has(slot):
		return "equipped"
	if gear_ordered(slot):
		return "ordered"
	if not fort._has_built("smithy"):
		return "upgrade the workshop to a smithy first"
	return ""


func order_gear(slot: String) -> bool:
	if gear_blocker(slot) != "":
		return false
	gear_orders.append({"slot": slot, "made": false})
	fort.message.emit("Ordered from the Smithy: %s (%s)." % [GearData.DEFS[slot]["name"], GearData.cost_text(slot)])
	return true


## Bestellung zurücknehmen (nur solange das Teil noch nicht gefertigt ist).
func cancel_gear(slot: String) -> void:
	for o in gear_orders:
		if o["slot"] == slot and not o["made"]:
			gear_orders.erase(o)
			return


# --- Rüstung des Helden (30.12., armor_data.gd): selbst gemacht an der Werkbank ------------------------------------
var wish := {}                     # vorgemerktes Teil {"zone", "lin", "sh"}: die Schmiede lässt sein Material liegen
var _wish_ready := false


func _hero() -> Node3D:
	return fort.get_tree().get_first_node_in_group("player")


## Was das Umbauen kostet (> 0) oder zurückgibt (< 0): Material des alten Teils kommt ganz zurück.
## Fehlt Leder, tun es Häute, eine für eins (Leder gibt es erst mit der Gerbgrube).
func armor_missing(p: Dictionary) -> Dictionary:
	var c := ArmorData.parts(p["zone"], p)
	var old := ArmorData.parts(p["zone"], _hero().armor.get(p["zone"], {}))
	for g in old:
		c[g] = c.get(g, 0) - old[g]
	var short := ceili(c.get("leder", 0) - fort.amount("leder"))
	if short > 0 and c["leder"] > 0:
		short = mini(short, c["leder"])
		c["leder"] -= short
		c["haeute"] = c.get("haeute", 0) + short
	for g in c.keys():
		if c[g] == 0:
			c.erase(g)
	return c


func can_make(p: Dictionary) -> bool:
	var c := armor_missing(p)
	return c.keys().all(func(g): return fort.amount(g) >= c[g])


## Teil bezahlen und anlegen. Dieselben Stoffe noch einmal bearbeitet: die bessere Güte bleibt.
func make_armor(p: Dictionary, q: int) -> void:
	var zone: String = p["zone"]
	var old: Dictionary = _hero().armor.get(zone, {})
	if old.get("lin") == p["lin"] and old.get("sh") == p["sh"]:
		q = maxi(q, old["q"])
	fort.construction._pay(armor_missing(p))
	_hero().wear_armor(zone, {"lin": p["lin"], "sh": p["sh"], "q": q})
	if wish.get("zone") == zone:
		wish = {}


## Braucht das vorgemerkte Teil diese Ware?
func wish_needs(g: String) -> bool:
	return not wish.is_empty() and armor_missing(wish).get(g, 0) > 0


func set_wish(p: Dictionary) -> void:
	wish = p
	_wish_ready = false


## Solange ein Teil vorgemerkt ist, geht Eisen weder in Speere noch in Werkzeug. Sagt einmal Bescheid, wenn alles da ist.
func wish_step() -> void:
	if not wish.is_empty() and not _wish_ready and can_make(wish):
		_wish_ready = true
		fort.message.emit("Everything for your %s %s is in storage – the smithy is waiting for you." % [
				ArmorData.SHELLS[wish["sh"]]["name"].to_lower(), ArmorData.ZONES[wish["zone"]]["name"].to_lower()])


## Machweisen, die der Schmied dem Helden abgeschaut hat (bleiben im Erbe): solche Teile gelingen ihm sauber.
static func smith_knows() -> Array:
	return SaveGameScript.erbe().get("smith", [])


## Der Held hat ein Teil mindestens sauber gemacht. true = der Schmied lernt es gerade.
static func teach_smith(sh: String) -> bool:
	var e: Dictionary = SaveGameScript.erbe()
	var known: Array = e.get("smith", [])
	if sh in known:
		return false
	e["smith"] = known + [sh]
	SaveGameScript.erbe_write(e)
	return true


# --- Ausrüstung für die Wachen (Wunsch Max, 15. Chat; 26.12. von selbst statt auf Bestellung) -------------------
## Nächstes Teil, das einer Wache fehlt und das Schmiede b fertigen kann ("" = keins).
func watch_next(b: Node3D) -> String:
	for g in GearData.WATCH:
		if fort.defense.guards_need(g, b) > 0 and lacks(GearData.WATCH[g]["in"], b, true).is_empty():
			return g
	return ""


func add_gear_drop(pos: Vector3, g: String) -> Node3D:
	var d := Node3D.new()
	d.set_script(GearDropScript)
	d.output[g] = 1.0
	fort.add_child(d)
	d.global_position = Vector3(pos.x, 0.0, pos.z)
	return d


# --- Werkzeuge -------------------------------------------------------------------

const TOOL_NAMES := {"wood": "Axe", "stone": "Pickaxe", "food": "Gathering Basket"}
const TOOL_VERBS := {"wood": "Chop wood", "stone": "Stone Knapping", "food": "Gather food"}


## Faktor auf die Abbau-Zeit (1 = ohne Werkzeug, kleiner = schneller).
func tool_factor(kind: String) -> float:
	return 1.0 / (1.0 + Config.tool_speed_per_level * tools.get(kind, 0)) / (1.25 if kind == "wood" and has_tech("double_axe") else 1.0)


# --- Laterne schleifen (24.12., Gruft): Schwarzglas aus der Tiefe macht das Laternenglas stärker -------------------
var lantern_grade := 1


func lantern_blocker() -> String:
	if lantern_grade > Config.lantern_glass.size():
		return "highest grade"
	return fort.missing_text(lantern_cost())


func lantern_cost() -> Dictionary:
	var c := {"schwarzglas": Config.lantern_glass[lantern_grade - 1]}
	if lantern_grade >= 3:
		c["eisen"] = 2
	return c


func grind_lantern() -> void:
	if lantern_blocker() != "":
		return
	fort.construction._pay(lantern_cost())
	lantern_grade += 1
	Sfx.play("anvil", 0.0, 0.0)
	fort.message.emit("Lantern grade %d: it reaches further into the dark below" % lantern_grade)


# --- Techniken (59. Chat, Wunsch Max, Vorbild Age of Empires 2) -------------------------------------------
## Einmal kaufen, gilt dann fürs ganze Dorf. Gekauft im Gebäude-Menü des Gebäudes (ab der Stufe).
## [Name, Gebäude, ab Stufe, Kosten, Wirkung]
const TECHS := {
	"double_axe": ["Double Axe", "woodcutter", 1, {"holz": 12, "werkzeug": 1}, "Trees are felled 25 % faster"],
	"heavy_plough": ["Heavy Plow", "farm", 2, {"holz": 15, "eisen": 2}, "+1 grain per grid field and harvest"],
	"stonecraft": ["Masonry Craft", "quarry", 2, {"holz": 10, "werkzeug": 2}, "Quarry works 30 % faster"],
	"wheelbarrow": ["Wheelbarrow", "workshop", 1, {"holz": 20, "bretter": 4}, "Residents carry 50 % more and walk 10 % faster"],
	"pack_frame": ["Pack Frame", "workshop", 1, {"holz": 10, "bretter": 8}, "You carry 12 instead of 6"],
	"fletching": ["Fletched Arrows", "workshop", 2, {"holz": 10, "eisen": 2}, "Residents and guards shoot 25 % farther"],
	"market": ["Market", "storehouse", 1, {"bretter": 10, "stoff": 4}, "The trader comes every 2 days, brings 4 offers and gives better rates"],


}
var techs := {}                    # gekaufte Techniken (Kennung -> true)


func has_tech(id: String) -> bool:
	return techs.has(id)


## Warum diese Technik gerade nicht geht ("" = kaufen geht).
func tech_blocker(id: String, b: Node3D) -> String:
	var t: Array = TECHS[id]
	if b.level < t[2]:
		return "from level %d" % t[2]
	return fort.missing_text(t[3])


func buy_tech(id: String, b: Node3D) -> void:
	if techs.has(id) or tech_blocker(id, b) != "":
		return
	fort.construction._pay(TECHS[id][3])
	techs[id] = true
	fort.message.emit("%s researched: %s" % [TECHS[id][0], TECHS[id][4]])


## Schubkarre: so viel trägt ein Bewohner auf einmal, so viel schneller geht er.
## Mit Gebäude b: hat es einen eigenen Karren (Gebäude-Menü), tragen seine Arbeiter Config.cart_factor-mal so viel.
func carry_load(b: Node3D = null) -> int:
	return roundi(Config.carrier_load * (1.5 if has_tech("wheelbarrow") else 1.0)
			* (Config.cart_factor if b != null and b.cart else 1.0))


## Karren fürs Gebäude anschaffen (Holz aus dem Lager).
func buy_cart(b: Node3D) -> void:
	if b.cart or fort.spendable("wood") < Config.cart_wood or fort.amount("eisen") < Config.cart_iron:
		return
	fort.wood -= Config.cart_wood
	fort.add_good("eisen", -Config.cart_iron)
	b.cart = true
	fort.message.emit("%s now has a cart – the workers carry %d× as much" % [b.display_name(), roundi(Config.cart_factor)])


func walk_factor() -> float:
	return 1.1 if has_tech("wheelbarrow") else 1.0


func _workshop_level() -> int:
	return fort._level_of("workshop")


## Kann das Werkzeug verbessert werden? "" = ja, sonst der Grund.
func tool_blocker(kind: String) -> String:
	var lvl: int = tools.get(kind, 0)
	if lvl >= 3:
		return "highest level"
	if _workshop_level() <= lvl:
		return "needs Workshop level %d" % (lvl + 1)
	if fort.spendable("wood") < Config.tool_cost_wood[lvl] or fort.stone < Config.tool_cost_stone[lvl]:
		return "not enough wood/stone – %d wood stays for the fire" % Config.fire_wood_reserve
	return ""


func upgrade_tool(kind: String) -> bool:
	if tool_blocker(kind) != "":
		return false
	var lvl: int = tools[kind]
	fort.wood -= Config.tool_cost_wood[lvl]
	fort.stone -= Config.tool_cost_stone[lvl]
	tools[kind] = lvl + 1
	Sfx.play("gate", 0.0, 0.0)
	fort.message.emit("%s level %d: %s goes faster" % [TOOL_NAMES[kind], lvl + 1, TOOL_VERBS[kind]])
	return true
