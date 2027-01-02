## Die Welt verschwindet (31.12., Max: „Beides, Welt zuerst“). Entwurf: https://claude.ai/artifact/PYY3sAY2ijzDmKPEQCXih2
## - Ab Nacht Config.unmake_from fällt alle unmake_every Nächte eine Wegmarke mit ihrem ganzen Gebiet ins Nichts, die äußeren
##   zuerst (order, je Lauf gemischt). unmake_safe Meter ums Tor bleiben immer.
## - Eine Laterne an der Marke (HoldLantern) hält den Ort und gibt dem Dorf seine Gabe (GIFTS), kostet aber jeden Abend Talg (lantern_road.gd).
##   Zurück ruft man sie auf der Aschekarte im Menü am Dorffeuer (ui/unmaking_map.gd).
## - Am letzten Tag eines Ortes liegt dort alles neu und doppelt (harvest_at).
## - Übersteht das Tor eine Nacht des Avatars, gibt das Dunkel Config.unmake_back Orte zurück (owed).
## Das Feld: je Gitterpunkt (CELL m) die Meter hinter dem Rand der Welt (< 0: noch da), einmal wie es ist (_now), einmal wie es
## nach dem nächsten Fall sein wird (_then). In der Nacht wandert der Rand vom einen zum anderen (_t). Der Boden-Shader
## (aschewelt.gdshader, lost_at) liest dieselben Zahlen aus field. Im Intro liegt ein eigenes, feineres Feld darüber (lay).
class_name Unmaking
extends Node3D

const CELL := 6.0
const FROM := Vector2(-420, -432)
const SIZE := Vector2i(141, 73)
const FAR := 120.0                 # weiter vom Rand weg zählt nicht
const PATH_HALF := 11.0            # so breit (halb) bleibt der Weg zu einem Ort stehen, wenn ringsum alles fehlt
const RIDGE_HALF := 6.0            # … und der Grat zu einem verschlungenen Ort, unter dem noch ein Portal brennt
const FALL := 4.0                  # so weit hinter dem Rand gibt es keinen Boden mehr
const OUTER := ["ribs", "chimneys", "crowtree", "ore", "stelae", "pyre"]
const INNER := ["oak", "watch", "sisters", "stones"]
## Gabe eines gehaltenen Ortes; bei Waren [Ware, Menge je Morgen]
const GIFTS := {
	"oak": ["The first of yours to die each night does not.", []],
	"watch": ["Your archers see and shoot a fifth further.", []],
	"sisters": ["Beyond the wall, madness grows a third slower.", []],
	"stones": ["Six healing herbs wash ashore each morning.", ["heilkraeuter", 6]],
	"ribs": ["Two hides hang ready each morning.", ["haeute", 2]],
	"chimneys": ["The kilns give six charcoal each morning.", ["holzkohle", 6]],
	"crowtree": ["No crows come over the wall.", []],
	"ore": ["Five stone break loose each morning.", ["stein", 5]],
	"stelae": ["An ancestor walks beside you every night.", []],
	"pyre": ["Whatever leads the horde has a fifth less life.", []],
}

static var it: Unmaking

var order: Array = []              # wer zuerst fällt, steht vorn
var lost: Array = []
var lamps: Array = []              # hier brennt eine Laterne
var owed := 0                      # so viele Orte darf der Held noch zurückrufen
var falling := ""                  # fällt gerade
var field: ImageTexture            # R = _now, G = _then
var _start := 0                    # frühestens in dieser Nacht (alte Spielstände: ab der nächsten)
var _spared := 0                   # Nacht, in der die Galgeneiche schon einen verschonte
var _now := PackedFloat32Array()
var _then := PackedFloat32Array()
var _t := 0.0
var _grid := [FROM, CELL, SIZE]    # Ecke, Maschenweite und Punkte des Feldes, das gerade gilt
var _noise := PackedFloat32Array()
var _ways := {}                    # Marke -> je Gitterpunkt der Abstand zu ihrem Weg (höchstens 99)
var _fort: Fortress
var _hero: Node3D
var _ash: CPUParticles3D
var _ruin := Ruin.new()
var _look := 0.0


func _enter_tree() -> void:
	it = self


func _ready() -> void:
	order = roll()
	_ash = rising_ash()
	add_child(_ash)
	add_child(_ruin)
	_survey()
	_redraw()


## Reihenfolge dieses Laufs
static func roll() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = Run.world_seed + 3112
	var out := _shuffled(OUTER, rng)
	if out.find("pyre") < 3:       # der Captain bleibt erst einmal erreichbar
		out.erase("pyre")
		out.insert(rng.randi_range(3, 5), "pyre")
	return out + _shuffled(INNER, rng)


static func _shuffled(list: Array, rng: RandomNumberGenerator) -> Array:
	var out := []
	for k in list:
		out.insert(rng.randi_range(0, out.size()), k)
	return out


# --- Abfragen ---------------------------------------------------------------------------------------------------

static func title(key: String) -> String:
	for m in Wegmarken.MARKS:
		if m[3] == key:
			return m[0]
	return ""


## Brennt dort eine Laterne (dann wirkt die Gabe)?
static func holds(key: String) -> bool:
	return is_instance_valid(it) and (key in it.lamps or it.freed(key))


## Das Portal unter diesem Ort ist zu: Er steht für immer, samt Gabe, und braucht keine Laterne.
func freed(key: String) -> bool:
	return not key in order


## Meter hinter dem Rand der Welt, < 0: hier ist noch Boden.
static func lost_at(p: Vector3) -> float:
	return lerpf(it._read(it._now, p), it._read(it._then, p), it._t) if is_instance_valid(it) else -FAR


## Letzte Ernte: Gebiet, das heute Nacht fällt.
static func harvest_at(p: Vector3) -> bool:
	return is_instance_valid(it) and it._fort != null and it.falls(it._fort.day) and it._read(it._then, p) > 0.0 and it._read(it._now, p) <= 0.0


## Fällt in dieser Nacht ein Ort?
func falls(day: int) -> bool:
	var a := first()
	return a > 0 and day >= a and (day - a) % Config.unmake_every == 0 and next() != ""


func first() -> int:
	return maxi(Config.unmake_from, _start) if Config.unmake_from > 0 else 0


## Weiß das Dorf schon davon (Aschekarte am Feuer)?
func known() -> bool:
	return first() > 0 and _fort != null and _fort.day >= first() - 1


## Der nächste Ort, den es trifft ("" = keiner mehr).
func next() -> String:
	for k in order:
		if not k in lost and not k in lamps:
			return k
	return ""


func lamp_count() -> int:
	return 1 + int(get_tree().current_scene.boss_defeated) + int(_ruin.beaten)


func can_hold(key: String) -> bool:
	return key in order and lamps.size() < lamp_count() and key != falling and not key in lost and not key in lamps


# --- Verändern --------------------------------------------------------------------------------------------------

func hold(key: String) -> void:
	lamps.append(key)
	_redraw()
	Sfx.play("ignite", -2.0)
	get_tree().call_group("hud", "toast", "%s is held. %s" % [title(key), GIFTS[key][0]], 6.0)


## Das Portal unter diesem Ort ging zu (Gruft): Er ist frei. Ist er fort, kommt er zurück.
func portal_shut(key: String) -> void:
	if not key in order:
		return
	order.erase(key)
	lost.erase(key)
	lamps.erase(key)
	if falling == key:
		falling = ""
	_redraw()


## Die Flamme kommt heim ans Dorffeuer; der Ort ist wieder an der Reihe, wo er vorher stand.
func let_go(key: String) -> void:
	lamps.erase(key)
	_redraw()
	Sfx.play("ignite", -6.0)


## Das Dunkel gibt einen Ort zurück. Er stellt sich hinten an.
func call_back(key: String) -> void:
	owed -= 1
	lost.erase(key)
	order.erase(key)
	order.append(key)
	_redraw()
	Sfx.play("bell", -4.0)
	if key == "pyre" and not get_tree().current_scene.boss_defeated:
		get_tree().current_scene._spawn_boss()


func avatar_broken() -> void:
	var n := mini(Config.unmake_back, lost.size() - owed)
	if n > 0:
		owed += n
		get_tree().call_group("hud", "toast", "The dark gives back what it took. At the hearth, call %s home." % (
				"one place" if n == 1 else Run.number(n) + " places"), 8.0)


## Galgeneiche: der erste Tod der Nacht gilt nicht.
static func spare(who: Resident) -> bool:
	if not holds("oak") or it._spared == it._fort.day:
		return false
	it._spared = it._fort.day
	it.get_tree().call_group("hud", "toast", "%s should have died. The Gallows Oak would not have it." % who.res_name, 5.0)
	return true


## Jeden Morgen (fortress._clock_step): was in der Nacht fiel, ist fort; Gaben; Ansage.
func morning(day: int) -> void:
	var key := falling if falling != "" else next() if falls(day - 1) else ""
	falling = ""
	if key != "":
		lost.append(key)
	if _ruin.morning(day) or key != "" or _ruin.falls(day):
		_redraw()
	if key != "":
		Sfx.play("toll", -4.0)
		get_tree().call_group("hud", "toast", "%s is gone." % title(key), 5.0)
	var got := []
	for k in GIFTS.keys().filter(holds):
		var g: Array = GIFTS[k][1]
		if not g.is_empty():
			_fort.add_good(g[0], g[1])
			got.append("+%d %s" % [g[1], Goods.name_of(g[0])])
	if not got.is_empty():
		get_tree().call_group("hud", "toast", "From the places you hold: " + ", ".join(got), 4.0)
	if falls(day):
		(get_parent() as Outland).renew(harvest_at)
		get_tree().call_group("hud", "toast", "Tonight %s will be unmade. Until then, all it has lies open, twice over." % title(next()), 8.0)
	elif day == first() - 1:
		get_tree().call_group("hud", "toast", "Far out, the edge of the world is crumbling. The ashes by the fire show where.", 8.0)


func _process(delta: float) -> void:
	if _fort == null:
		_fort = get_tree().get_first_node_in_group("fortress")
		_hero = get_tree().get_first_node_in_group("player")
		return
	if laid():                     # das Intro führt den Rand selbst
		_look -= delta
		if _look <= 0.0:
			_look = 0.4
			_edge_ash()
		return
	if _start < 0:                 # Spielstand von vorher: das Dorf bekommt einen Tag Vorwarnung
		_start = _fort.day + 2
	if _fort.phase() == "night" and falling == "" and falls(_fort.day):
		falling = next()
		Sfx.play("omen", -4.0)
	if falling != "" or _ruin.falls(_fort.day):
		_t = clampf(1.0 - _fort.phase_left() / (Config.day_length * (1.0 - Config.work_share - Config.free_share)), 0.0, 1.0) \
				if _fort.phase() == "night" else 0.0
	_look -= delta
	if _look > 0.0 or Lights.below:
		return
	_look = 0.4
	_edge_ash()
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.get("siege_gate") == null and lost_at(e.global_position) > FALL:
			e.queue_free()
	if _hero.is_alive() and lost_at(_hero.global_position) > FALL:
		_swallow()


## Der Held ist über den Rand getreten: Das Feuer holt ihn zurück, aber nicht unversehrt.
func _swallow() -> void:
	_look = 2.0
	Sfx.play("omen")
	get_tree().get_first_node_in_group("gruft")._dark(func() -> void:
		_hero.health = maxf(_hero.health - _hero.max_hp() * Config.unmake_hurt, 1.0)
		_hero.madness.add(Config.unmake_madness)
		_hero.go_home("There was no ground. The fire remembered you, but not all of you."))


# --- Das Feld ---------------------------------------------------------------------------------------------------

func _at(x: int, z: int) -> Vector2:
	return FROM + Vector2(x, z) * CELL


func _read(f: PackedFloat32Array, p: Vector3) -> float:
	var size: Vector2i = _grid[2]
	var q: Vector2 = ((Vector2(p.x, p.z) - _grid[0]) / _grid[1]).clamp(Vector2.ZERO, Vector2(size) - Vector2(1.001, 1.001))
	var x := int(q.x)
	var z := int(q.y)
	var i := z * size.x + x
	return lerpf(lerpf(f[i], f[i + 1], q.x - x), lerpf(f[i + size.x], f[i + size.x + 1], q.x - x), q.y - z)


## Einmal je Spiel: Zerklüftung des Randes und Abstand zu den Wegen.
func _survey() -> void:
	var n := FastNoiseLite.new()
	n.seed = Run.world_seed
	n.frequency = 0.011
	n.fractal_octaves = 3
	_noise.resize(SIZE.x * SIZE.y)
	for z in SIZE.y:
		for x in SIZE.x:
			_noise[z * SIZE.x + x] = n.get_noise_2dv(_at(x, z)) * 30.0
	var trails := Outland.trails()
	for i in Outland.TRAILS.size():
		var t: Array = Outland.TRAILS[i]
		var d: PackedFloat32Array
		if t[0] == "":
			d.resize(_noise.size())
			d.fill(99.0)
		else:
			d = _ways[t[0]].duplicate()
		_ways[t[1]] = _along(trails[i], d)
	var none := PackedFloat32Array()
	none.resize(_noise.size())
	none.fill(99.0)
	_ways["ruin"] = _along(Ruin.way(), none)


## Abstand zu diesem Weg in d eintragen.
func _along(way: PackedVector2Array, d: PackedFloat32Array) -> PackedFloat32Array:
	for j in way.size() - 1:
		var lo := Vector2i(((way[j].min(way[j + 1]) - FROM) / CELL).floor()) - Vector2i(4, 4)
		var hi := Vector2i(((way[j].max(way[j + 1]) - FROM) / CELL).ceil()) + Vector2i(4, 4)
		for z in range(maxi(lo.y, 0), mini(hi.y, SIZE.y - 1) + 1):
			for x in range(maxi(lo.x, 0), mini(hi.x, SIZE.x - 1) + 1):
				var p := _at(x, z)
				var k := z * SIZE.x + x
				d[k] = minf(d[k], p.distance_to(Geometry2D.get_closest_point_to_segment(p, way[j], way[j + 1])))
	return d


func _bake(gone: Array, ruin: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_noise.size())
	out.fill(-FAR)
	if gone.is_empty() and ruin != Ruin.Ground.GONE:
		return out
	var here := PackedVector2Array()
	var away := PackedVector2Array()
	var ways := []
	for m in Wegmarken.MARKS:
		if m[3] in gone:
			away.append(Vector2(m[2].x, m[2].z))
		else:
			here.append(Vector2(m[2].x, m[2].z))
			ways.append(_ways[m[3]])
	var site := Ruin.site()
	if ruin == Ruin.Ground.HERE:
		here.append(site)
		ways.append(_ways["ruin"])
	elif ruin == Ruin.Ground.GONE:
		away.append(site)
	var ridges := []               # [Abstand zum Weg, Eingang] verschlungener Orte mit offenem Portal
	for k in gone:
		if Dungeons.anchored(k):
			var q := Dungeons.mouth(Dungeons.at_mark(k))
			ridges.append([_ways[k], Vector2(q.x, q.z)])
	for z in SIZE.y:
		for x in SIZE.x:
			var p := _at(x, z)
			if p.y > Outland.CENTER.y:
				return out         # hinter der Mauer bleibt alles stehen
			var i := z * SIZE.x + x
			var e := p.distance_to(Outland.CENTER) - Config.unmake_safe
			if e > -40.0:   # Abstand zur Mittellinie zwischen dem nächsten stehenden und dem nächsten verlorenen Ort
				var a := INF
				var b := INF
				var pa: Vector2
				var pb: Vector2
				for q in here:
					var d := p.distance_squared_to(q)
					if d < a:
						a = d
						pa = q
				for q in away:
					var d := p.distance_squared_to(q)
					if d < b:
						b = d
						pb = q
				if a < INF:
					e = minf(e, (a - b) / (2.0 * pa.distance_to(pb)))
			e += _noise[i]
			for w in ways:
				e = minf(e, w[i] - PATH_HALF + _noise[i] * 0.15)
			for r in ridges:
				e = minf(e, minf(r[0][i] - RIDGE_HALF, p.distance_to(r[1]) - 15.0) + _noise[i] * 0.08)
			if ruin == Ruin.Ground.HERE:
				e = minf(e, p.distance_to(site) - Ruin.LAND + _noise[i] * 0.2)
			out[i] = clampf(e, -FAR, FAR)
	return out


func _redraw() -> void:
	_grid = [FROM, CELL, SIZE]
	_t = 0.0
	_now = _bake(lost, _ruin.ground)
	var k := falling if falling != "" else next()
	var sinks := _fort != null and _ruin.falls(_fort.day)
	_then = _bake(lost + ([k] if k != "" and (falling != "" or not sinks or falls(_fort.day)) else []), Ruin.Ground.GONE if sinks else _ruin.ground) if k != "" or sinks else _now
	_paint()
	var out := get_parent() as Outland
	out.renew(func(p: Vector3) -> bool: return lost_at(p) > 0.0)


func _paint() -> void:
	var raw := PackedByteArray()
	raw.resize(_now.size() * 4)
	for i in _now.size():
		raw.encode_half(i * 4, _now[i])
		raw.encode_half(i * 4 + 2, _then[i])
	field = ImageTexture.create_from_image(Image.create_from_data(_grid[2].x, _grid[2].y, false, Image.FORMAT_RGH, raw))
	get_tree().call_group("forest", "refresh")


## Ein eigenes Feld über die Welt legen (Intro, first_road.gd): jetzt und gleich; der Rand wandert mit _t. _redraw() nimmt es wieder fort.
func lay(from: Vector2, cell: float, size: Vector2i, now: PackedFloat32Array, then: PackedFloat32Array) -> void:
	_grid = [from, cell, size]
	_now = now
	_then = then
	_t = 0.0
	_paint()


func laid() -> bool:
	return _grid[1] != CELL


## Für den Boden-Shader und die Aschekarte.
func show_in(m: ShaderMaterial) -> void:
	m.set_shader_parameter("unmake_map", field)
	m.set_shader_parameter("unmake_area", Vector4(_grid[0].x, _grid[0].y, _grid[1] * _grid[2].x, _grid[1] * _grid[2].y))
	m.set_shader_parameter("unmake_t", _t)
	m.set_shader_parameter("unmake_near", 1.0 if _fort and (falls(_fort.day) or _ruin.falls(_fort.day)) else 0.0)


# --- Asche am Rand -----------------------------------------------------------------------------------------------

## Am Rand steigt Asche nach oben: Der Strahler springt zwischen Randstellen in der Nähe des Helden umher.
func _edge_ash() -> void:
	var p := _hero.global_position
	var spots := []
	for i in 24:
		var q := p + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0) * (6.0 if i < 12 else 12.0)
		var e := lost_at(q)
		if e > -5.0 and e < 6.0:
			spots.append(q)
	_ash.emitting = not spots.is_empty()
	if _ash.emitting:
		_ash.global_position = spots.pick_random()


static func rising_ash() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = Config.eco(220, 90)
	p.lifetime = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(5, 0.2, 5)
	p.gravity = Vector3(0, 0.12, 0)
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.1
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.5
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.06)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(0.36, 0.38, 0.42, 0.75)
	m.render_priority = -100       # über der Aschewelt
	q.material = m
	p.mesh = q
	return p


# --- Speicherstand -----------------------------------------------------------------------------------------------

func save_data() -> Dictionary:
	return {"order": order, "lost": lost, "lamps": lamps, "owed": owed, "falling": falling, "start": _start, "spared": _spared, "ruin": _ruin.save_data()}


func load_data(d: Dictionary) -> void:
	_start = int(d.get("start", -1))
	if d.has("order"):
		order = d["order"]
		lost = d["lost"]
		lamps = d["lamps"]
		owed = int(d["owed"])
		falling = d["falling"]
		_spared = int(d["spared"])
		_ruin.load_data(d.get("ruin", {}))
		_redraw()
