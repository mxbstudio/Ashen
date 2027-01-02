## Die Ruine des besten Laufs (31.12., Max: „Der beste letzte Lauf soll immer der Feind sein“). Entwurf: unmaking.gd.
## - Am Morgen nach dem ersten verlorenen Ort liegt am Rand der Welt ein eingestürztes Dorf in der Asche: das des besten Laufs
##   (Run.rival, aus save_game._keeper), Haus für Haus. In der Mitte brennt sein Feuer kalt weiter, daran kniet er (enemies/keeper.gd).
## - Nach Nacht Config.ruin_until holt das Nichts auch sie.
## - Wer ihn besiegt, bekommt seine Laterne (die dritte), einen Ort zurück und wählt eine seiner Kräfte. Die fehlt ihm im nächsten Lauf;
##   die Lücke füllt der Skill, der ihn am härtesten traf.
class_name Ruin
extends Node3D

enum Ground { NONE, HERE, GONE }

const COLD := Color(0.55, 0.68, 1.0)
const PLAZA := 8.5                 # Halbmesser des Platzes um sein Feuer (m): dort wird gekämpft
const REACH := 27.0                # weiter draußen steht kein Haus mehr
const LAND := 36.0                 # so weit um das Feuer bleibt Boden
const WALK := 2.6                  # halbe Breite des Weges zu ihr
const NEAR := 120.0                # ab hier wird sie gebaut
const RANK_FIRST := "He held the crypt before you"

## Solange es keinen eigenen Lauf gibt: der Hüter, aus dessen Gruft der Held in der ersten Nacht kommt.
const FIRST := {"score": 0.0, "first": true, "gate": 1,
	"mask": {"id": 7.0, "name": "", "won": false, "night": 7, "boon": "saved", "burden": "dead", "skill": "bell", "foe": "lost", "origin": "moenche",
			"lage": "bach", "glut": 0, "curses": [], "p": 0.8, "bp": 1.0, "killer": "lost"},
	"hero": {"level": 5, "slots": ["bell", "ember", "sickle", "echo"], "levels": {"bell": 3.0, "ember": 2.0, "sickle": 3.0, "echo": 1.0},
			"branches": {"bell": "b", "sickle": "a"}, "forms": {}, "run_forms": {}, "armor": {}, "gear": {}, "talismans": [], "runes": {"slots": ["hall", "docht", ""]}},
	"buildings": [["house", -5.5, -0.9, 2, "", false], ["house", -9.0, 5.6, 1, "", true], ["sawmill", 4.5, -2.4, 2, "", false], ["kitchen", 9.5, 3.6, 2, "", true],
			["house", -0.5, -7.4, 2, "", false], ["altar", -4.0, 12.6, 2, "", true], ["workshop", 11.0, -2.9, 2, "", false], ["house", 9.5, 10.6, 1, "", true],
			["storehouse", -11.0, -1.9, 2, "", false], ["cemetery", 1.5, 14.5, 1, "", true]]}

static var it: Ruin
static var _site := Vector2.ZERO
static var _way := PackedVector2Array()
static var _seed := -1

var ground := Ground.NONE
var beaten := false
var taken := false
var stage := 0                     # so stark war er, als er fiel (1–3): so viel gibt er her
var hits := {}                     # Skill -> Schaden, den er ihm zugefügt hat
var keeper: Keeper
var _root: Node3D                  # alles, was gebaut ist
var _todo := []
var _flames: Array[MeshInstance3D] = []
var _glow: Node3D
var _titled := false
var _fort: Fortress
var _hero: Node3D
var _mat: ShaderMaterial


func _enter_tree() -> void:
	it = self


# --- Wer dort wartet ----------------------------------------------------------------------------------------------

## Der beste Lauf aus dem Erbe. Läufe von vor #637 haben kein Dorf gespeichert: Für ihre beste Maske wird eins gewürfelt.
static func best() -> Dictionary:
	var e: Dictionary = load("res://scripts/save_game.gd").erbe()
	if e.has("keeper"):
		return e["keeper"]
	var worth := func(m: Dictionary) -> float: return m.get("night", 0) * (1.0 + Config.glut_bonus * m.get("glut", 0))
	var top := {}
	for m in e.get("crypt", []):
		if worth.call(m) >= worth.call(top):
			top = m
	return FIRST.duplicate(true) if top.is_empty() else _rolled(top, worth.call(top))


static func _rolled(m: Dictionary, score: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(m["id"])
	var night := int(m["night"])
	var slots := [m.get("skill", "sickle")]
	for id in ["sickle", "bow", "bell", "ember", "echo", "ward", "scythe", "oath"]:
		if not id in slots and slots.size() < clampi(2 + night / 4, 2, 6):
			slots.insert(rng.randi_range(0, slots.size()), id)
	var levels := {}
	for id in slots:
		levels[id] = clampi(1 + night / 5 + rng.randi_range(-1, 0) + int(id == slots[0]), 1, Config.max_skill_level)
	var list := []
	var kinds := ["house", "kitchen", "house", "storehouse", "house", "woodcutter", "sawmill", "house", "workshop", "altar", "house", "bakery",
			"infirmary", "house", "cemetery", "house", "gatherer", "house", "charcoal", "house"]
	for i in clampi(6 + night, 7, kinds.size()):
		var a := i * 2.4 + rng.randf_range(-0.25, 0.25)     # goldener Winkel: gleichmäßig verteilt, nie in Reihen
		var d := 4.5 + 4.1 * sqrt(i) + rng.randf_range(-0.8, 0.8)
		list.append([kinds[i], cos(a) * d + Fortress.FIRE_POS.x, sin(a) * d + Fortress.FIRE_POS.z, clampi(1 + night / 6, 1, 3) if i % 3 else 1, "", rng.randf() < 0.5])
	return {"score": score, "mask": m, "gate": clampi(1 + night / 6, 1, 4), "buildings": list,
			"hero": {"level": 3 + night / 2, "slots": slots, "levels": levels, "branches": {}, "forms": {}, "run_forms": {}, "armor": {}, "gear": {},
					"talismans": [], "runes": {"slots": [["glut", "stein", "hall", "dorn"][rng.randi() % 4], ["glut", "stein", "hall"][rng.randi() % 3], ""] if night > 4 else []}}}


static func title(k := Run.rival) -> String:
	if k.get("first", false):
		return "The First Keeper"
	var n := int(k["mask"]["night"])
	return "%s, Keeper of %s" % [k["mask"]["name"], "One Night" if n == 1 else "%d Nights" % n]


## Wie stark ist er in dieser Nacht? 1 … 3
static func strength(day: int) -> int:
	return 1 if day < 10 else 2 if day < 15 else 3


## Diese Skills benutzt er, in der Reihenfolge seiner Leiste: Angriffe zuerst, dann nach Stufe.
static func kit(st: int) -> Array:
	var h: Dictionary = Run.rival["hero"]
	var have := Array(h["slots"]).filter(func(id): return SkillData.DEFS.has(id))
	var worth := func(id: String) -> float: return float(h["levels"].get(id, 1)) + (10.0 if SkillData.is_attack(id) else 0.0)
	var rank := have.duplicate()
	rank.sort_custom(func(a, b): return worth.call(a) > worth.call(b))
	rank = rank.slice(0, [2, 4, 99][st - 1])
	have = have.filter(func(id): return id in rank)
	if not have.any(SkillData.is_attack):
		have.append("sickle")
	return have


static func runes() -> Array:
	return Array(Run.rival["hero"].get("runes", {}).get("slots", [])).filter(func(id): return RuneData.DEFS.has(id))


# --- Wo sie liegt ---------------------------------------------------------------------------------------------------

## Je Lauf woanders: gut 40 s vom Tor, neben dem Gebiet, das zuerst fällt, mit Abstand zu Wegmarken und Pfaden.
static func site() -> Vector2:
	if _seed != Run.world_seed:
		_seed = Run.world_seed
		var rng := RandomNumberGenerator.new()
		rng.seed = Run.world_seed + 5150
		var first := Outland._mark_at(Unmaking.roll()[0])
		var low := INF
		for i in 90:
			var q := Outland.CENTER + Vector2.from_angle(-rng.randf_range(0.3, PI - 0.3)) * rng.randf_range(238.0, 275.0)
			var cost := q.distance_to(first)
			for m in Wegmarken.MARKS:
				cost += maxf(64.0 - q.distance_to(Vector2(m[2].x, m[2].z)), 0.0) * 12.0
			for t in Outland.trails():
				for p in t:
					cost += maxf(REACH + 5.0 - q.distance_to(p), 0.0) * 6.0
			if cost < low:
				low = cost
				_site = q.snapped(Vector2.ONE)
		var a := Outland.FORK
		var b := _site + Vector2(0, REACH)
		var side := (b - a).normalized().orthogonal()
		var pts := [a]
		var n := roundi(a.distance_to(b) / 24.0)
		for i in range(1, n):
			pts.append(a.lerp(b, float(i) / n) + side * rng.randf_range(-7.0, 7.0))
		_way = PackedVector2Array(Outland.World._smooth(pts + [b, _site], 3))
	return _site


## Der alte Weg zu ihr, vom Tor her durch sein Tor
static func way() -> PackedVector2Array:
	site()
	return _way


static func at() -> Vector3:
	var s := site()
	return Vector3(s.x, 0, s.y)


static func standing() -> bool:
	return is_instance_valid(it) and it.ground == Ground.HERE


## Liegt p in der Ruine oder auf ihrem Weg? Dort wächst nichts und nichts anderes liegt herum.
static func covers(p: Vector3) -> bool:
	if not standing():
		return false
	var q := Vector2(p.x, p.z)
	if q.distance_to(site()) < REACH + 2.0:
		return true
	for i in _way.size() - 1:
		if absf(q.x - _way[i].x) < 30.0 and absf(q.y - _way[i].y) < 30.0 \
				and q.distance_to(Geometry2D.get_closest_point_to_segment(q, _way[i], _way[i + 1])) < WALK:
			return true
	return false


## Für den Randschein (wegmarken.gd), solange dort noch etwas zu holen ist
static func mark() -> Array:
	return [[title(), "", at(), "", COLD]] if standing() and not it.taken else []


# --- Tage --------------------------------------------------------------------------------------------------------------

func last() -> int:
	return maxi(Config.ruin_until, Unmaking.it.first() + 8)


func falls(day: int) -> bool:
	return ground == Ground.HERE and day == last()


## true: der Boden hat sich geändert
func morning(day: int) -> bool:
	if ground == Ground.NONE and not Unmaking.it.lost.is_empty() and day < last():
		ground = Ground.HERE
		_clear()
		Sfx.play("choir", -6.0, 0.0, 0.7)
		get_tree().call_group("hud", "toast", "A village has come up out of the ash where the world breaks off. It is not yours. %s keeps its fire." % title(), 9.0)
		return true
	if ground == Ground.HERE and day == last():
		get_tree().call_group("hud", "toast", "Tonight the dark takes the ruin of %s." % _who(), 7.0)
	if ground == Ground.HERE and day > last():
		ground = Ground.GONE
		_tear_down()
		get_tree().call_group("hud", "toast", "The ruin is gone, its fire with it." if beaten else "The ruin is gone. %s went with it, still kneeling." % title(), 7.0)
		return true
	return false


static func _who() -> String:
	return "the First Keeper" if Run.rival.get("first", false) else str(Run.rival["mask"]["name"])


func _clear() -> void:
	get_tree().call_group("forest", "clear", covers)
	get_tree().call_group("outland", "renew", covers)
	get_tree().call_group("forest", "refresh")


# --- Aufbau ----------------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _hero == null:
		_fort = get_tree().get_first_node_in_group("fortress")
		_hero = get_tree().get_first_node_in_group("player")
		return
	if ground != Ground.HERE or Lights.below:
		return
	var d := _hero.global_position.distance_to(at())
	if _root == null:
		if d < NEAR:
			_build()
		return
	if d > NEAR + 40.0:
		_tear_down()
		return
	if not _todo.is_empty():      # ein Haus je Bild, sonst ruckelt es am Handy
		var next: Callable = _todo.pop_front()
		next.call()
	_root.visible = Unmaking.lost_at(at()) < 0.0
	for f in _flames:
		f.scale = Vector3.ONE * (0.94 + 0.06 * sin(Time.get_ticks_msec() * 0.004 + f.position.x * 9.0))
	if d < REACH and not _titled:
		_titled = true
		get_tree().call_group("hud", "found", "The Fallen Village", title(), COLD)
	elif d > REACH * 2.0:
		_titled = false
	if taken or beaten or is_instance_valid(keeper) or not _todo.is_empty():
		return
	keeper = Keeper.new()
	keeper.player = _hero
	keeper.stage = strength(_fort.day)
	keeper.day = _fort.day
	keeper.home = at()
	keeper.defeated.connect(_fallen)
	keeper.position = at() + Vector3(1.5, 0, 1.5)
	_root.add_child(keeper)


func _tear_down() -> void:
	if _root:
		_root.queue_free()
	_root = null
	keeper = null
	_flames = []
	_todo = []


func _build() -> void:
	_root = Node3D.new()
	add_child(_root)
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://shaders/ruine.gdshader")
		_mat.set_shader_parameter("ash_tex", preload("res://assets/look/asche.png"))
		_mat.set_shader_parameter("noise_tex", preload("res://assets/look/rausch.png"))
	_house("feuerstelle", Vector3.ZERO, false, 1.0)
	for h in houses():
		_todo.append(_house.bind(h[0], h[1], h[2], 1.7))
	var gate := int(Run.rival["gate"])
	_todo.append(_house.bind("tor_offen" + ("_%d" % gate if gate > 1 else ""), Vector3(0, 0, REACH - 3.0), false, 0.0))
	var ash := Unmaking.rising_ash()
	ash.emission_box_extents = Vector3(PLAZA * 1.6, 0.2, PLAZA * 1.6)
	ash.amount = Config.eco(90, 36)
	ash.position = at()
	_root.add_child(ash)
	ash.emitting = true
	if beaten:
		if not taken:
			_lay_mask()
		return
	for f in [[Vector2(1.5, 2.3), Vector3(0, 0.25, 0)], [Vector2(0.9, 1.5), Vector3(0.35, 0.2, 0.25)], [Vector2(0.8, 1.3), Vector3(-0.35, 0.2, 0.1)]]:
		var fl := LookProp.flame(f[0], at() + f[1], f[0].x)
		fl.material_override.set_shader_parameter("cold", 1.0)
		fl.material_override.render_priority = LookProp.OVER_DARK
		_root.add_child(fl)
		_flames.append(fl)
	_glow = Wegmarken.glow(at() + Vector3(0, 0.9, 0), COLD, 5.0, 0.55)
	_glow.add_to_group("wegmarke")
	_glow.set_meta("r", 13.0)
	_glow.set_meta("col", COLD)
	_glow.set_meta("k", 0.95)
	_root.add_child(_glow)


## Seine Häuser am alten Platz [Modell, Stelle, gespiegelt], nur vom Feuer weggerückt, damit in der Mitte Platz zum Kämpfen ist.
static func houses() -> Array:
	var out := []
	var all: Array = Run.rival["buildings"].duplicate()
	for b in Run.rival["buildings"]:
		for w in b[7] if b.size() > 7 else []:   # Flügel großer Betriebe
			all.append([b[0], w[0], w[1], 2, "", w[2]])
	for b in all:
		var p := Vector3(b[1], 0, b[2]) - Fortress.FIRE_POS
		p = p.normalized() * sqrt(p.length_squared() + PLAZA * PLAZA)
		if not BuildingData.LOOK_3D.has(b[0]) or p.length() > REACH - 2.0 or absf(p.x) < 3.4 and p.z > 0.0:   # vorn führt der Weg hinein
			continue
		if out.any(func(o): return o[1].distance_to(p) < 3.6):
			continue
		out.append([BuildingData.look_file(b[0], clampi(int(b[3]), 1, Building.MAX_LEVEL + int(b[4] != "")), b[4], true, posmod(int(b[1] * 7.0 + b[2] * 13.0), 3),
				int(b[6]) if b.size() > 6 else 0), p, b[5]])
	return out


func _house(file: String, p: Vector3, turned: bool, r: float) -> void:
	var h := House.new()
	h.r = r
	h.position = at() + p
	var mi := MeshInstance3D.new()
	mi.mesh = load("res://assets/look/3d/%s.res" % file)
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if turned:
		mi.basis = Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0))
	h.add_child(mi)
	if r > 0.0:
		var box := BoxShape3D.new()
		box.size = Vector3(r * 2.0 - 0.2, 3.0, r * 2.0 - 0.4)
		var cs := CollisionShape3D.new()
		cs.shape = box
		cs.position.y = 1.5
		var body := StaticBody3D.new()
		body.add_child(cs)
		h.add_child(body)
	_root.add_child(h)


## Eingestürztes Haus: wirft Schatten im Laternenlicht, an seinen Wänden liegt hochgewehte Asche.
class House extends Node3D:
	var r := 0.0

	func _enter_tree() -> void:
		if r > 0.0:
			Lights.register_occluder(self)

	func _exit_tree() -> void:
		Lights.unregister_occluder(self)

	func shadow_radius() -> float:
		return r


# --- Danach --------------------------------------------------------------------------------------------------------------------

## Er ist gefallen: Ein letztes Mal brennt sein Feuer warm, dann geht es aus. In der Asche bleiben Maske und Laterne.
func _fallen() -> void:
	beaten = true
	stage = keeper.stage
	hits = keeper.hits
	var m: Dictionary = Run.rival["mask"]
	if not Run.rival.get("first", false):
		var e: Dictionary = load("res://scripts/save_game.gd").erbe()
		for c in e.get("crypt", []):
			if c["id"] == m["id"]:
				c.erase("held")
		load("res://scripts/save_game.gd").erbe_write(e)
	Chronicle.moment("keeper", 2.6, {"n": _fort.day, "who": title()})
	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_callback(func() -> void:
		Sfx.play_at("ignite", at(), 2.0)
		Lights.cold_flash(at(), 14.0, Color(1.0, 0.5, 0.18), 3.6)
		_glow.remove_from_group("wegmarke"))
	tw.tween_method(func(k: float) -> void:
		for f in _flames:
			if is_instance_valid(f):
				f.material_override.set_shader_parameter("cold", k), 1.0, 0.0, 0.5)
	tw.tween_interval(1.8)
	tw.tween_callback(func() -> void:
		for n in _flames + [_glow]:
			if is_instance_valid(n):
				n.queue_free()
		_flames = []
		Sfx.play_at("dust", at(), 2.0)
		ImpactFx.ash(self, at() + Vector3(0, 0.8, 0), 2.0)
		_lay_mask()
		var u := Unmaking.it
		var home := u.lost.size() > u.owed
		u.owed += int(home)
		get_tree().call_group("hud", "toast", "His lantern was only waiting for a flame. You can hold one more place." +
				(" At the hearth, call one lost place home." if home else ""), 8.0))


func _lay_mask() -> void:
	if _root:
		LootDrop.place(_root, at() + Vector3(0, 0, 3.2), COLD, "What he carried", "mask", "%s\nTake one of his powers" % title(), _open, MaskArt.texture(Run.rival["mask"]))


func _open() -> String:
	get_tree().call_group("levelup", "open_spoils", title(), spoils(), take)
	return _who()


## Was er hergibt: 2, 3 oder 4 seiner Kräfte, je nachdem, wie stark er war. Ab Stufe 2 ist eine Rune dabei, ab 3 ein Talisman.
func spoils() -> Array:
	var h: Dictionary = Run.rival["hero"]
	var n := stage + 1
	var out := []
	var rune := runes().slice(0, 1) if stage > 1 else []
	var charm := Array(h.get("talismans", [])).filter(func(id): return TalismanData.DEFS.has(id) and not _hero.talismans.has(id)).slice(0, 1) if stage > 2 else []
	var all := kit(stage) + kit(3) + Array(h["levels"].keys())
	for id in all:
		if out.size() < n - rune.size() - charm.size() and SkillData.DEFS.has(id) and gain(id) > 0 and not "skill:" + id in out:
			out.append("skill:" + id)
	out += rune.map(func(id): return "rune:" + id) + charm.map(func(id): return "talisman:" + id)
	for id in ["b_health", "b_wick"]:
		if out.size() < 2:
			out.append(id)
	return out


## Auf diese Stufe hebt seine Kraft den Skill (0 = der Held kann ihn schon so gut): höchstens eine über dem besten eigenen.
func gain(id: String) -> int:
	var bar: Node = _hero.skill_bar
	var top := 1
	for s in bar.levels:
		top = maxi(top, bar.level_of(s))
	var own: int = bar.level_of(id) if bar.owns(id) else 0
	var lv := clampi(int(Run.rival["hero"]["levels"].get(id, 1)), own + 1, maxi(top + 1, own + 1))
	return lv if lv <= Config.max_skill_level else 0


## Gewählt. Im Erbe fehlt ihm diese Kraft ab jetzt, dafür kann er den Skill, der ihn am härtesten traf.
func take(what: String) -> void:
	taken = true
	var bar: Node = _hero.skill_bar
	var h: Dictionary = Run.rival["hero"]
	var id := what.get_slice(":", 1)
	var name := id
	match what.get_slice(":", 0):
		"skill":
			var lv := gain(id)
			if not bar.owns(id):
				bar.add_skill(id)
			bar.levels[id] = lv
			if lv > 2 and SkillData.BRANCHES.has(id) and not bar.branches.has(id):
				bar.choose_branch(id, h["branches"].get(id, "a"))
			name = SkillData.DEFS[id]["name"]
			_learn(h, id)
		"rune":
			_hero.runes.add(id)
			h["runes"]["slots"][h["runes"]["slots"].find(id)] = ""
			name = "the rune " + RuneData.name_of(id)
		"talisman":
			_hero.gain_talisman(id)
			h["talismans"].erase(id)
			h.get("equipped", []).erase(id)
			name = TalismanData.name_of(id)
		_:
			return
	var save: GDScript = load("res://scripts/save_game.gd")
	var e: Dictionary = save.erbe()
	if e.get("keeper", Run.rival)["mask"]["id"] == Run.rival["mask"]["id"]:
		e["keeper"] = Run.rival
		save.erbe_write(e)
	get_tree().call_group("hud", "toast", "He will rise again in another life, without %s." % name, 6.0)


func _learn(h: Dictionary, gone: String) -> void:
	h["levels"].erase(gone)
	h["branches"].erase(gone)
	var hard := ""
	for s in hits:
		if SkillData.is_attack(s) and s != gone and hits[s] > hits.get(hard, 0.0):
			hard = s
	var i: int = h["slots"].find(gone)
	if i >= 0:
		h["slots"][i] = ""
	if hard == "":
		return
	if not hard in h["slots"]:
		if i >= 0:
			h["slots"][i] = hard
		else:
			h["slots"].append(hard)
	h["levels"][hard] = clampi(maxi(int(h["levels"].get(hard, 0)) + 1, _hero.skill_bar.level_of(hard)), 1, Config.max_skill_level)
	get_tree().call_group("hud", "toast", "%s hurt him most. He will remember it." % SkillData.DEFS[hard]["name"], 6.0)


# --- Speicherstand ------------------------------------------------------------------------------------------------------------------

func save_data() -> Dictionary:
	return {"ground": ground, "beaten": beaten, "taken": taken, "stage": stage, "hits": hits}


func load_data(d: Dictionary) -> void:
	ground = int(d.get("ground", 0)) as Ground
	beaten = d.get("beaten", false)
	taken = d.get("taken", false)
	stage = int(d.get("stage", 1))
	hits = d.get("hits", {})
	if ground == Ground.HERE:
		_clear()
