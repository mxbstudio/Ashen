## Handwerk fürs Dorf (aus fortress.gd ausgelagert, 20.12.): Werkzeug (Abnutzung, Stufen), Ausrüstung und Runenwörter
## für den Held bestellen, Ausrüstung für Wachen, Techniken und Karren. fort = die Festung.
class_name Crafting
extends RefCounted

const GearDropScript := preload("res://scripts/fortress/gear_drop.gd")

var tool_wear := 0.0               # angesammelte Abnutzung; bei 1,0 zerbricht ein Werkzeug
var tools := {"wood": 0, "stone": 0, "food": 0}   # Werkzeug-Stufen: Axt, Spitzhacke, Sammelkorb
var gear_orders: Array = []        # bestellte Ausrüstung für den Held (noch nicht angelegt), siehe gear_next()
var watch_orders := {}             # 15. Chat: bestellte Ausrüstung für Patrouillen/Wachen (Ware -> Anzahl)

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


## Ausrüstung für den Held (Wunsch Max, achter Chat): bestellte Teile in der Reihenfolge der Bestellung.
## Jede Bestellung: {"slot": "torso", "made": false}. Die Werkstatt fertigt das erste offene Teil, das sie kann;
## ist es fertig, wird es ins Lager getragen (Ware „Ausrüstung“) und der Held legt es an.
func gear_next(shop: String) -> String:
	var o := _gear_next_order(shop)
	return o["slot"] if not o.is_empty() else ""


## Werkstatt einer Bestellung: Runenwörter schmiedet immer der Schmied.
func _order_shop(o: Dictionary) -> String:
	return "smithy" if o.has("word") else GearData.DEFS[o["slot"]]["shop"]


func _gear_next_order(shop: String) -> Dictionary:
	for o in gear_orders:
		if not o["made"] and _order_shop(o) == shop:
			return o
	return {}


## Zutaten der nächsten Bestellung dieser Werkstatt (Teil oder Runenwort).
func gear_next_in(shop: String) -> Dictionary:
	var o := _gear_next_order(shop)
	if o.is_empty():
		return {}
	return RuneData.WORD_COST if o.has("word") else GearData.DEFS[o["slot"]]["in"]


## Eine Werkstatt hat ein Teil fertig.
func gear_crafted(shop: String) -> void:
	var o := _gear_next_order(shop)
	if not o.is_empty():
		o["made"] = true


## Runenwort beim Schmied bestellen (Wunsch Max, zehnter Chat). Die Runen werden gleich aus dem Beutel genommen.
func word_blocker(wid: String) -> String:
	var p := fort.get_tree().get_first_node_in_group("player")
	var slot: String = RuneData.WORDS[wid]["slot"]
	if p == null:
		return "no hero"
	if p.words.get(slot, "") == wid:
		return "forged in"
	for o in gear_orders:
		if o.get("word", "") == wid:
			return "ordered"
	if not p.gear.has(slot):
		return "equip %s first" % GearData.DEFS[slot]["name"]
	if p.words.has(slot):
		return "%s already bears a runeword" % GearData.DEFS[slot]["name"]
	for o in gear_orders:
		if o["slot"] == slot and o.has("word"):
			return "another runeword ordered"
	if not p.can_make_word(wid):
		return "runes missing"
	if not fort._has_built("smithy"):
		return "upgrade the workshop to a smithy first"
	return ""


func order_word(wid: String) -> bool:
	if word_blocker(wid) != "":
		return false
	var p := fort.get_tree().get_first_node_in_group("player")
	if not p.reserve_word(wid):
		return false
	gear_orders.append({"slot": RuneData.WORDS[wid]["slot"], "made": false, "word": wid})
	fort.message.emit("Ordered from the smith: runeword “%s” (%s + 2 iron + 1 charcoal)." % [RuneData.WORDS[wid]["name"],
			RuneData.word_runes_text(wid)])
	return true


func cancel_word(wid: String) -> void:
	for o in gear_orders:
		if o.get("word", "") == wid and not o["made"]:
			gear_orders.erase(o)
			var p := fort.get_tree().get_first_node_in_group("player")
			if p:
				p.return_word_runes(wid)
			return


func gear_ordered(slot: String) -> bool:
	for o in gear_orders:
		if o["slot"] == slot and not o.has("word"):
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
	var shop: String = GearData.DEFS[slot]["shop"]
	if not fort._has_built(shop):
		return "upgrade the workshop to a smithy first"
	return ""


func order_gear(slot: String) -> bool:
	if gear_blocker(slot) != "":
		return false
	gear_orders.append({"slot": slot, "made": false})
	fort.message.emit("Ordered from the %s: %s (%s)." % [GearData.SHOP_NAMES[GearData.DEFS[slot]["shop"]],
			GearData.DEFS[slot]["name"], GearData.cost_text(slot)])
	return true


## Bestellung zurücknehmen (nur solange das Teil noch nicht gefertigt ist).
func cancel_gear(slot: String) -> void:
	for o in gear_orders:
		if o["slot"] == slot and not o["made"] and not o.has("word"):
			gear_orders.erase(o)
			return


# --- Ausrüstung für Patrouillen und Wachen (Wunsch Max, 15. Chat) ------------------------------------
## Nächstes bestelltes Teil dieser Werkstatt ("" = keins).
func watch_next(shop: String) -> String:
	for g in GearData.WATCH:
		if GearData.WATCH[g]["shop"] == shop and int(watch_orders.get(g, 0)) > 0:
			return g
	return ""


func watch_crafted(g: String) -> void:
	watch_orders[g] = maxi(int(watch_orders.get(g, 0)) - 1, 0)


## Bestellung ändern (+1 / −1). Gibt false zurück, wenn es nicht geht.
func order_watch(g: String, delta: int) -> bool:
	var n := int(watch_orders.get(g, 0)) + delta
	if n < 0 or n > 20:
		return false
	if delta > 0 and not fort._has_built(GearData.WATCH[g]["shop"]):
		return false
	watch_orders[g] = n
	return true


## So viele Teile dieser Art tragen Bewohner gerade.
func watch_worn(g: String) -> int:
	return fort.residents.filter(func(r): return r.wgear.has(g)).size()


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
