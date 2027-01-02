## Endgame-Builds des Helden (Texte und Teile: build_data.gd). Kind des Helden („player.builds“). Hier: welche Teile da sind, das
## Ziel, geschmiedete Klingen, gehobene Grenzen und Vertiefungen. Was die Teile tun, steht je Build in einem BuildPower.
## Das Ziel ist freiwillig und jederzeit änderbar: Es lenkt eine von drei Karten, die Runen der Runenträger und den Talisman
## des Rottenführers.
class_name Builds
extends Node

const SaveGameScript := preload("res://scripts/save_game.gd")
const POWERS := {"pyre": preload("res://scripts/builds/pyre.gd"), "harvest": preload("res://scripts/builds/harvest.gd"),
		"cuts": preload("res://scripts/builds/cuts.gd")}

var goal := ""
var blades: Array = []            # umgeschmiedete Klingen (Build-Namen) …
var blade := ""                   # … und welche das Schwert gerade ist
var lifted: Array = []            # gefallene Grenzen: "pyre:charm", "pyre:blade", … und "bar"
var deep := {}                    # Vertiefungen: "pyre:charm" -> Stufe
var grace := 0                    # so viele Grenzen darf er noch heben (Avatar)
var lent := ""                    # Vision: dieses Gebäude und diese Feuerrunen gelten als vorhanden
var powers := {}
var _t := 0.0
var _clad := {}
var _whole := {}

@onready var hero: Node3D = get_parent()


func _ready() -> void:
	for b in POWERS:
		powers[b] = POWERS[b].new()
		powers[b].id = b
		powers[b].builds = self
		powers[b].hero = hero
		add_child(powers[b])
	hero.dashed.connect(func() -> void: powers["cuts"].dashed())


# --- Was ist da? ------------------------------------------------------------------------------------

func fort() -> Fortress:
	return get_tree().get_first_node_in_group("fortress")


func house(b: String) -> bool:
	return lent == b or hero.way(BuildData.DEFS[b]["way"]) != null


func charm(b: String) -> bool:
	return hero.has_talisman(BuildData.DEFS[b]["charm"])


func sword(b: String) -> bool:
	return blade == b and hero.gear.has("waffe")


func clad(b: String) -> bool:
	return _clad.get(b, false)


func whole(b: String) -> bool:
	return _whole.get(b, false)


func open(b: String, part: String) -> bool:
	return lifted.has(b + ":" + part)


func depth(b: String) -> int:
	return (deep.get(b + ":charm", 0) if charm(b) else 0) + (deep.get(b + ":blade", 0) if sword(b) else 0)


func done(b: String, part: String) -> bool:
	var d: Dictionary = BuildData.DEFS[b]
	var bar: Node = hero.skill_bar
	match part:
		"core": return d["core"].any(func(s): return bar.slots.has(s))
		"combo": return range(bar.slots.size()).any(func(i): return bar.combo_at(i).slice(0, 1).any(func(k): return k in d["combo"]))
		"way": return house(b)
		"staff": return hero.runes._said() == d["staff"]
		"hearth": return lent == b or fort().hearth._said() == d["hearth"]
		"charm": return charm(b)
		"blade": return sword(b)
		"armor":
			return ArmorData.ZONES.keys().all(func(z):
				var p: Dictionary = hero.armor.get(z, {})
				return not p.is_empty() and p["sh"] == d["armor"][0] and p["lin"] == d["armor"][1] and p["q"] >= 1)
	return open(b, "charm") and open(b, "blade")


func count(b: String) -> int:
	return BuildData.PARTS.keys().filter(func(p): return done(b, p)).size()


## Alle halben Sekunden nachsehen, ob Rüstung und ganzer Build noch stimmen.
func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	for b in BuildData.DEFS:
		_clad[b] = done(b, "armor")
		var all: bool = _clad[b] and count(b) == BuildData.PARTS.size()
		if all and not _whole.get(b, false) and lent == "":
			_complete(b)
		_whole[b] = all


func _complete(b: String) -> void:
	var e: Dictionary = SaveGameScript.erbe()
	var seals: Array = e.get("builds", [])
	if seals.has(b):
		return
	e["builds"] = seals + [b]
	SaveGameScript.erbe_write(e)
	get_tree().call_group("hud", "found", BuildData.DEFS[b]["name"], "All nine parts are yours. The crypt will remember", AshFx.EMBER)
	Sfx.play("choir", -2.0, 0.0)
	Sfx.play("toll", -4.0, 0.0)


# --- Ziel -------------------------------------------------------------------------------------------

func set_goal(b: String) -> void:
	goal = b
	if b != "":
		for id in BuildData.DEFS[b]["staff"] + BuildData.DEFS[b]["hearth"]:
			if not hero.runes.pool.has(id):
				hero.runes.pool.append(id)


## Runen des Ziels, die in Stab, Feuer und Beutel zusammen noch fehlen
func missing_runes() -> Array:
	if goal == "":
		return []
	var have: Array = hero.runes.slots + fort().hearth.slots
	for id in hero.runes.bag:
		for i in hero.runes.bag[id]:
			have.append(id)
	var out := []
	for id in BuildData.DEFS[goal]["staff"] + BuildData.DEFS[goal]["hearth"]:
		if have.has(id):
			have.erase(id)
		else:
			out.append(id)
	return out


## Skills, die zum Ziel passen: erst die der Leiste, dann was seine Combos brauchen
func goal_skills() -> Array:
	return BuildData.DEFS[goal]["bar"] if goal != "" else []


## Talisman des Ziels, den der Rottenführer an diesem Tag sicher trägt ("" = keiner)
func goal_charm(day: int) -> String:
	if goal == "" or day < Config.build_charm_night:
		return ""
	var id: String = BuildData.DEFS[goal]["charm"]
	return "" if hero.talismans.has(id) else id


# --- Klinge, Grenzen, Vertiefungen --------------------------------------------------------------------

func reforge(b: String) -> void:
	for g in Config.blade_cost:
		fort().add_good(g, -float(Config.blade_cost[g]))
	blades.append(b)
	blade = b
	Sfx.play("ignite", 0.0, 0.0)
	Sfx.play("slam", -6.0, 0.0)


## Teile mit einer Grenze, die er gerade trägt (dazu immer die Leiste)
func worn() -> Array:
	var out := []
	for b in BuildData.DEFS:
		if charm(b):
			out.append(b + ":charm")
		if sword(b):
			out.append(b + ":blade")
	return out


func liftable() -> Array:
	return (worn() + ["bar"]).filter(func(k): return not lifted.has(k))


func lift(key: String) -> void:
	fort().add_good("asche", -Config.limit_ash)
	grace -= 1
	lifted.append(key)
	Sfx.play("toll", 0.0, 0.0)


static func title(key: String) -> String:
	return "Your bar" if key == "bar" else BuildData.part_name(key.get_slice(":", 0), key.get_slice(":", 1))


static func lift_text(key: String) -> String:
	return "All attacks +%d %% damage" % roundi(Config.bar_lift * 100) if key == "bar" else BuildData.DEFS[key.get_slice(":", 0)]["lift"][key.get_slice(":", 1)]


## Karten „tiefer“, sobald die Leiste ausgelernt ist
func deepenable() -> Array:
	var bar: Node = hero.skill_bar
	if bar.slots.any(func(s): return s != "" and bar.level_of(s) < Config.max_skill_level):
		return []
	return worn().filter(func(k): return deep.get(k, 0) < Config.deep_max)


# --- Was geschieht (von combat, player, fortress …) -----------------------------------------------------

## Ein Schlag des Helden hat getroffen.
func struck(e: Node3D) -> void:
	for p in powers.values():
		p.struck(e)


func on_kill(e: Node3D, burning: bool) -> void:
	for p in powers.values():
		p.on_kill(e, burning)


## Ein Treffer gegen den Helden; gibt zurück, was davon bleibt.
func guard(amount: float) -> float:
	return powers["harvest"].guard(amount)


# --- Spielstand -------------------------------------------------------------------------------------

func save_data() -> Dictionary:
	return {"goal": goal, "blades": blades, "blade": blade, "lifted": lifted, "deep": deep, "grace": grace, "risen": powers["harvest"].staying()}


func load_data(d: Dictionary) -> void:
	goal = d.get("goal", "")
	blades = d.get("blades", [])
	blade = d.get("blade", "")
	lifted = d.get("lifted", [])
	deep = {}
	for k in d.get("deep", {}):
		deep[k] = int(d["deep"][k])
	grace = int(d.get("grace", 0))
	powers["harvest"].wake(int(d.get("risen", 0)))
