## Die Laternenstraße (2.1., Max: Leute füllen ständig Laternen, sonst frisst die Dunkelheit das Land). Entwurf:
## https://claude.ai/artifact/NzfZ3wBxcWCqwtFSDSb8M1
## - Vom Tor über die Gabelung zu den Steinen (way); gepflastert (road_map im Boden-Shader), frei von Bäumen. Hier beginnt das Intro.
## - Talg (Ware „talg“) kommt von selbst aus erschlagenen Gegnern (render). Jeden Abend geht jemand mit dem Kessel hinaus und zündet
##   die Laternen an, dahinter brennt es weiter bis zu den Orten, die der Held hält. Bei der Glocke läuft er heim, und hinter ihm
##   gehen sie aus (Kriecher meiden festes Licht, sonst käme keiner); nach der Belagerung brennen sie bis zum Morgen.
## - Kosten je Nacht: cost(). Bezahlt wird von nah nach fern. Reicht es für einen Ort nicht, brennt seine Laterne klein (dry), fehlt es
##   auch am nächsten Abend, geht sie aus (Unmaking.let_go). Die Straße am Tor verliert nie Land.
## - Gegenüber hängen die Laternen der Gefallenen (Ahnengruft), der längste Lauf am weitesten draußen.
class_name LanternRoad
extends Node3D

const STEP := 12.0                 # m zwischen zwei Laternen
const SIDE := 3.1                  # … und von der Mitte
const NEAR := 6                    # so viele gehören zum Tor; weiter draußen stehen sie nur an Wegen zu gehaltenen Orten
const MAP := 16.0                  # m: so weit misst road_map
const Save := preload("res://scripts/save_game.gd")
const HOLLOW := Vector3(-30, 0, -47)   # Senke abseits der Straße, in der das Intro erntet

static var it: LanternRoad
static var _way := PackedVector2Array()
static var _sums := PackedFloat32Array()   # m bis zu jedem Punkt
static var _map: ImageTexture

var dry: Array = []                # Orte, für die der Talg gestern nicht reichte
var _paid: Array = []              # hier brennt es heute Nacht ("" = Straße am Tor)
var _spots := []                   # [Stelle, Drehung, Ort, m vom Tor]
var _nodes := {}                   # Nummer -> RoadLamp, nur rund um den Helden
var _burns := 0.0                  # m: so weit brennt es vom Tor aus
var _phase := ""
var _walker: Resident              # geht mit dem Kessel …
var _out := 0.0                    # … so weit schon
var _pot: Node3D
var _tick := 0.0
var _dust := 0.0                   # angefangener Talg
var _fort: Fortress
var _hero: Node3D
var _siege: Node


func _enter_tree() -> void:
	it = self


# --- Der Weg ----------------------------------------------------------------------------------------------------

static func way() -> PackedVector2Array:
	if _way.is_empty():
		_way = PackedVector2Array([Vector2(0, -14)])
		_way.append_array(Outland.trails()[Outland.TRAILS.find(["", "stones"])])
		_sums = _measure(_way)
	return _way


static func _measure(line: PackedVector2Array) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0])
	for i in range(1, line.size()):
		out.append(out[-1] + line[i].distance_to(line[i - 1]))
	return out


static func length() -> float:
	way()
	return _sums[-1]


## Stelle s Meter vom Tor, side Meter neben der Mitte (> 0: rechts, wenn man hinausgeht).
static func at(s: float, side := 0.0) -> Vector3:
	return _along(way(), _sums, s, side)


static func _along(line: PackedVector2Array, sums: PackedFloat32Array, s: float, side: float) -> Vector3:
	var i := clampi(sums.bsearch(s) - 1, 0, line.size() - 2)
	var dir := (line[i + 1] - line[i]).normalized()
	var p := line[i] + dir * (s - sums[i]) + Vector2(-dir.y, dir.x) * side
	return Vector3(p.x, 0, p.y)


## x = m vom Tor, y = Abstand zur Mitte.
static func locate(p: Vector3) -> Vector2:
	var line := way()
	var q := Vector2(p.x, p.z)
	var best := Vector2(0, INF)
	for i in line.size() - 1:
		var c := Geometry2D.get_closest_point_to_segment(q, line[i], line[i + 1])
		if c.distance_to(q) < best.y:
			best = Vector2(_sums[i] + line[i].distance_to(c), c.distance_to(q))
	return best


## Platz der i-ten Laterne: abwechselnd links und rechts, der Haken zeigt zur Straße.
static func lamp_at(i: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI / 4.0 + (0.0 if i % 2 else PI)), at(STEP * (i + 1), -SIDE if i % 2 else SIDE))


## Hier steht kein Baum: auf der Straße, im ersten Lauf auch nicht neben ihr und in der Senke.
static func keeps_free(p: Vector3) -> bool:
	if p.x > 14.0 or p.x < -110.0 or p.z < -200.0:
		return false
	return locate(p).y < (7.0 if Run.first else 4.6) or Run.first and p.distance_to(HOLLOW) < 15.0


## Abstand zur Straße für den Boden-Shader (Pflaster).
static func show_in(m: ShaderMaterial) -> void:
	var from := Vector2(INF, INF)
	var to := -from
	for p in way():
		from = from.min(p)
		to = to.max(p)
	from = (from - Vector2.ONE * (MAP + 2.0)).floor()
	var size := Vector2i((to + Vector2.ONE * (MAP + 2.0) - from).ceil())
	if _map == null:
		var raw := PackedByteArray()
		raw.resize(size.x * size.y)
		raw.fill(255)
		for i in _way.size() - 1:
			var lo := Vector2i((_way[i].min(_way[i + 1]) - from).floor()) - Vector2i.ONE * 9
			var hi := Vector2i((_way[i].max(_way[i + 1]) - from).ceil()) + Vector2i.ONE * 9
			for z in range(maxi(lo.y, 0), mini(hi.y, size.y)):
				for x in range(maxi(lo.x, 0), mini(hi.x, size.x)):
					var p := from + Vector2(x + 0.5, z + 0.5)
					var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, _way[i], _way[i + 1])) / MAP
					raw[z * size.x + x] = mini(raw[z * size.x + x], int(d * 255.0))
		_map = ImageTexture.create_from_image(Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8, raw))
	m.set_shader_parameter("road_map", _map)
	m.set_shader_parameter("road_area", Vector4(from.x, from.y, size.x, size.y))


# --- Talg --------------------------------------------------------------------------------------------------------

## Ein Gegner ist gefallen (enemy_base._die): Was von ihm tropft, holt das Dorf von selbst.
static func render(e: EnemyBase) -> void:
	if FirstNight.on():
		FirstNight.road_render(e)
	elif is_instance_valid(it) and it._fort and not Lights.below:
		it._dust += Config.tallow_boss if e.is_in_group("boss") else Config.tallow_kill
		if it._dust >= 1.0:
			EmberStream.release(it._hero, e.global_position + Vector3(0, 0.8, 0), 0, Vector3.ZERO, it._hero, true)
			it._fort.add_good("talg", floorf(it._dust))
			it._dust = fmod(it._dust, 1.0)


## Weg vom Tor bis zu einem Ort.
static func route(key: String) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(0, -14)])
	var legs := []
	while key != "":
		var i := Outland.TRAILS.find_custom(func(t): return t[1] == key)
		legs.push_front(Outland.trails()[i])
		key = Outland.TRAILS[i][0]
	for l in legs:
		out.append_array(l)
	return out


## Talg je Nacht: die Straße am Tor, dazu jeder gehaltene Ort nach der Länge seines Wegs.
static func cost(key := "") -> int:
	return Config.tallow_road if key == "" else ceili(_measure(route(key))[-1] / Config.tallow_reach)


## Alle, die Talg brauchen, die nahen zuerst.
func needy() -> Array:
	var far := Unmaking.it.lamps.duplicate()
	far.sort_custom(func(a, b): return cost(a) < cost(b))
	return [""] + far


## So viele Nächte reicht der Talg noch.
func nights() -> int:
	return int(_fort.amount("talg")) / maxi(needy().reduce(func(sum, k): return sum + cost(k), 0), 1)


## Zeile unter der oberen Leiste ("" = alles gut).
func warning() -> String:
	if not dry.is_empty():
		return "No tallow for %s – tonight its lantern goes out" % " and ".join(dry.map(Unmaking.title))
	return "Light for one more night – the dead outside carry tallow" if not Unmaking.it.lamps.is_empty() and nights() == 1 else ""


func _dusk() -> void:
	var out := []
	_paid = []
	for k in needy():
		if _fort.amount("talg") >= cost(k):
			_fort.add_good("talg", -cost(k))
			_paid.append(k)
			dry.erase(k)
		elif k in dry:
			dry.erase(k)
			out.append(Unmaking.title(k))
			Unmaking.it.let_go(k)
		elif k != "":
			dry.append(k)
			_paid.append(k)        # eine Nacht noch, mit dem letzten Rest
	if not out.is_empty():
		get_tree().call_group("hud", "toast", "There was no tallow left. The lantern at %s has gone out." % " and ".join(out), 7.0)
	elif not dry.is_empty():
		get_tree().call_group("hud", "toast", "Not enough tallow for %s. One more night like this, and its lantern goes out." % " and ".join(dry.map(Unmaking.title)), 7.0)
	_lay_out()
	_burns = 0.0
	if "" in _paid and not is_instance_valid(_walker):
		_out = 0.0
		_send()


# --- Der mit dem Kessel ------------------------------------------------------------------------------------------

func _send() -> void:
	var free := _fort.residents.filter(func(r): return r.is_alive() and r.fig and not r.is_child() and r.sick <= 0.0 and not r._lying \
			and not r.haul.porter and r.cargo == 0 and r.state in [Resident.State.HOME, Resident.State.LIFE] and not r.is_exposed())
	if free.is_empty():
		return                     # niemand frei: Dann brennt sie eben von selbst an
	free.sort_custom(func(a, b): return a.global_position.z < b.global_position.z)
	_walker = free[0]
	_walker.set_process(false)
	_walker._path.clear()
	_walker.activity = "lights the lanterns on the road"
	_pot = RoadLamp.kettle()
	_walker.fig.attach("hand_l", _pot)


func _walk(delta: float) -> void:
	var end := STEP * NEAR - 1.0
	var bell: bool = _siege.active or _siege.warning_active() or _phase != "free"
	var s := locate(_walker.global_position).x
	if not _walker.is_alive():
		_walker = null
		return
	if _walker.global_position.z > -11.0 and (bell or _out >= end):
		if RoadFolk.stride(_walker, _walker.fig, Resident.GATE_IN, 4.5, "", Vector3.INF, delta):
			_walker.fig.work("")
			_walker.set_process(true)
			_walker = null
			_pot.queue_free()
	elif _walker.global_position.z > -11.0:
		if RoadFolk.stride(_walker, _walker.fig, Resident.GATE_IN, 3.4, "", Vector3.INF, delta):
			_walker.global_position.z = -11.1
	elif bell or _out >= end:
		RoadFolk.stride(_walker, _walker.fig, at(s - 2.0) if s > 2.5 else Resident.GATE_IN, 6.0 if bell else 3.4, "", Vector3.INF, delta)
	else:
		RoadFolk.stride(_walker, _walker.fig, at(s + 2.0), 3.4, "", Vector3.INF, delta)
		_out = maxf(_out, s)


# --- Licht -------------------------------------------------------------------------------------------------------

## So weit sollen sie jetzt brennen (m vom Tor).
func _want() -> float:
	if _phase == "work" or _siege.active or _siege.warning_active():
		return 0.0
	return _out if is_instance_valid(_walker) and _out < STEP * NEAR - 1.0 else INF


func _process(delta: float) -> void:
	if _fort == null:
		_fort = get_tree().get_first_node_in_group("fortress")
		_hero = get_tree().get_first_node_in_group("player")
		_siege = get_tree().get_first_node_in_group("siege")
		_phase = _fort.phase()
		return
	if FirstNight.on():
		return
	var p := _fort.phase()
	if p != _phase:
		_phase = p
		if p == "free":
			_dusk()
		elif p == "work":
			_outlived()
	if is_instance_valid(_walker):
		_walk(delta)
	var want := _want()
	_burns = move_toward(_burns, minf(want, 500.0), delta * (45.0 if want > _burns else 30.0 + _burns))
	_tick -= delta
	if _tick <= 0.0 and not Lights.below:
		_tick = 0.4
		_stream()
	for i in _nodes:
		var n: Node3D = _nodes[i]
		if n is RoadLamp:
			var lit: bool = _spots[i][3] < _burns and _spots[i][2] in _paid
			if lit != n.lit and n.global_position.distance_to(_hero.global_position) < 25.0:
				Sfx.play_at("ignite" if lit else "snuff", n.global_position, -10.0 if lit else -4.0, 0.1)
			n.lit = lit
			n.fat = 0.25 if _spots[i][2] in dry else 1.0


## Wo überall eine Laterne steht.
func _lay_out() -> void:
	for n in _nodes.values():
		n.queue_free()
	_nodes.clear()
	_spots.clear()
	for i in NEAR:
		var t := lamp_at(i)
		_spots.append([t.origin, t.basis.get_euler().y, "", STEP * (i + 1)])
	for k in Unmaking.it.lamps:
		var line := route(k)
		var sums := _measure(line)
		var n := 2                 # die ersten beiden stehen schon
		while STEP * (n + 2) < sums[-1]:
			var q := _along(line, sums, STEP * (n + 1), -SIDE if n % 2 else SIDE)
			if _spots.all(func(s): return s[0].distance_to(q) > STEP * 0.7):
				_spots.append([q, PI / 4.0 + (0.0 if n % 2 else PI), k, STEP * (n + 1)])
			n += 1
	var crypt: Array = Save.erbe().get("crypt", [])
	var best: float = crypt.reduce(func(b, m): return maxf(b, float(m.get("night", 0))), 1.0)
	for m in crypt.slice(-Config.crypt_size):
		var s := lerpf(18.0, STEP * NEAR, float(m.get("night", 0)) / best)
		while _spots.any(func(x): return x[2] is Dictionary and absf(x[3] - s) < 3.0):
			s -= 3.0
		_spots.append([at(s, SIDE + 1.9 if int(s / 3.0) % 2 else -SIDE - 1.9), PI / 4.0, m, s])


func _stream() -> void:
	if _spots.is_empty():
		_lay_out()
	var r := Outland.view_radius(self)
	for i in _spots.size():
		var near: bool = _spots[i][0].distance_to(_hero.global_position) < r
		if near == _nodes.has(i):
			continue
		if not near:
			_nodes[i].queue_free()
			_nodes.erase(i)
			continue
		var n: Node3D = Fallen.new(_spots[i][2]) if _spots[i][2] is Dictionary else RoadLamp.new()
		add_child(n)
		n.global_position = _spots[i][0]
		n.rotation.y = _spots[i][1]
		_nodes[i] = n


## Am Morgen: Wen hat dieser Lauf gerade überlebt?
func _outlived() -> void:
	var past: Array = Save.erbe().get("crypt", []).filter(func(m): return int(m.get("night", 0)) == _fort.day - 2)
	if not past.is_empty():
		get_tree().call_group("hud", "toast", "You have outlived %s. The lantern on the road burns on." % Run.mask_title(past[-1]), 5.0)


func save_data() -> Dictionary:
	return {"dry": dry, "paid": _paid, "dust": _dust}


func load_data(d: Dictionary) -> void:
	dry = d.get("dry", [])
	_paid = d.get("paid", [""])
	_dust = float(d.get("dust", 0.0))
	_lay_out()


## Laterne eines gefallenen Helden: ein kleiner Haken, kalt und klein, nur Bild (Kriecher stört sie nicht). Nah davor steht, wer es war.
class Fallen extends Node3D:
	var _mask: Dictionary
	var _name := Label3D.new()

	func _init(m: Dictionary) -> void:
		_mask = m

	func _ready() -> void:
		var iron := StandardMaterial3D.new()
		iron.albedo_color = Holzbau.IRON
		iron.roughness = 0.8
		for p in [[Vector3.ZERO, Vector3(0.1, 1.5, 0)], [Vector3(0.1, 1.5, 0), Vector3(0.42, 1.62, 0)]]:
			Holzbau.pole(self, p[0], p[1], 0.035)
		for mi in get_children():
			mi.material_override = iron
		var l := LookProp.lantern(0.95)
		l.position = Vector3(0.42, 1.26, 0)
		add_child(l)
		set_meta("glow_r", 2.6)
		Lights.glows.append(self)
		_name.text = "%s\n%d nights" % [Run.mask_title(_mask), int(_mask.get("night", 0))]
		_name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_name.fixed_size = true
		_name.no_depth_test = true
		_name.render_priority = 20
		_name.outline_render_priority = 19
		_name.pixel_size = 0.0008
		_name.font_size = 36
		_name.outline_size = 12
		_name.modulate = Color(0.86, 0.83, 0.76, 0.0)
		_name.position.y = 2.3
		add_child(_name)

	func _exit_tree() -> void:
		Lights.glows.erase(self)

	func _process(delta: float) -> void:
		var hero := get_tree().get_first_node_in_group("player") as Node3D
		var a := move_toward(_name.modulate.a, float(hero.global_position.distance_to(global_position) < 4.0), delta * 3.0)
		_name.modulate.a = a
		_name.outline_modulate.a = a
