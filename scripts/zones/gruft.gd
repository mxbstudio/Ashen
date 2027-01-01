## Unter der Karte (24.12., Max; 1.1.: mehrere Dungeons mit Portal statt einer Gruft). Welche es gibt: zones/dungeons.gd.
## - Eingänge draußen (Dungeons.mouth). Die Etagen sind jedes Mal neu gemischt (look/gruft_bau.gd), Dunkelheit = Etage.
## - Laternen-Stufe gegen Dunkelheit: je fehlende Stufe schrumpft der Lichtkreis (light_factor). Unten sieht man Gegner nur
##   im Licht (Lights.below). Erschlagene lassen Glut liegen, die ein paar Sekunden leuchtet (ember).
## - Rastfeuer auf jeder Config.rest_every-ten Etage: speichert, heilt beim Anzünden, füllt die Laterne, macht dort eine Stufe heller, und vom Dorffeuer
##   (ui/portal_map.gd) tritt der Held direkt hierher.
## - Auf der letzten Etage das Portal: dahinter die Monsterwelt (zones/monsterwelt.gd) mit dem Endboss. Fällt er, ist das Portal
##   zu (is_shut), und die Welle kommt nie wieder (siege.silent).
## - Heim durchs Glutportal: überall rufbar (Ort _rift), kostet Öl, bei Belagerung nichts. Die Uhr des Dorfs läuft weiter.
## - Schwarzglas (Ware) für die Laterne, je Etage einmal am Tag. Tod: Es bleibt auf der Etage liegen, bis man es holt oder wieder stirbt.
## Alles liegt weit neben der Karte (DEEP); solange der Held unten ist, ruht die Oberwelt (World unsichtbar).
class_name Gruft
extends Node3D

const DEEP := Vector3(0, 0, -3000)
const AMBIENT := Color(0.34, 0.36, 0.44)
const GLASS := Color(0.62, 0.62, 0.95)
const Rook := preload("res://scripts/enemies/rook.gd")
const KARTE := preload("res://scripts/ui/gruft_karte.gd")
const EMBER := Color(1.0, 0.55, 0.25)
const FOES := {"crawler": preload("res://scripts/enemies/crawler.gd"), "lost": preload("res://scripts/enemies/lost.gd"),
	"slinger": preload("res://scripts/enemies/slinger.gd"), "shieldbearer": preload("res://scripts/enemies/shieldbearer.gd"),
	"lighteater": preload("res://scripts/enemies/lighteater.gd"), "drowned": preload("res://scripts/enemies/drowned.gd")}
const WAKE := 9.0                  # m: so nah erwachen die Gegner eines Raums …
const WAKE_STONE := 3.4            # … und die Statuen, die keine sind

static var _me: Gruft

var floor_no := 0                  # 0 = oben
var den := ""                      # in diesem Dungeon (Dungeons.DEFS)
var closed: Array = []             # Dungeons, deren Portal zu ist
var rest := {}                     # Dungeon -> Etage des tiefsten Rastfeuers, das brennt
var stolen := 0                    # so viele Krähen tragen gerade Licht davon (enemies/rook.gd)
var _looted := {}                  # Dungeon -> [Tag, tiefste Etage, die heute schon ihr Schwarzglas zeigte]
var _lost := {}                    # Dungeon -> [Etage, Schwarzglas], das beim Tod liegen blieb
var _hero: Node3D
var _fort: Node3D
var _siege: Node
var _deep: Node3D
var _bau: GruftBau
var _foes: Array[EnemyBase] = []
var _wards: Array = []             # wer das Portal bewacht
var _gate: Glutportal              # das Portal in die Monsterwelt
var _world: Monsterwelt
var _flood: Flut
var _rift: Ort
var _fire: GruftBau.Bowl            # die Schale der Ankunft (Rastfeuer)
var _portal: Glutportal
var _portal_open := false
var _portal_left := 0.0
var _grow: Tween
var _embers: Array = []            # [Ember]
var _veil: ColorRect
var _busy := false                 # Bild wird gerade schwarz
var _warned := false
var _wake_t := 0.0
var _marks: Array = []             # Ziele der Etage: [Stelle (Vector2), Art, Farbe, Text, Ort, Schild-Versatz]


func _ready() -> void:
	_me = self
	Lights.below = false
	add_to_group("gruft")
	_hero = get_tree().get_first_node_in_group("player")
	_fort = get_tree().get_first_node_in_group("fortress")
	_siege = get_tree().get_first_node_in_group("siege")
	_hero.died.connect(_on_died)
	_hero.respawned.connect(_leave)
	for id in Dungeons.DEFS:
		GruftBau.mouth(self, Dungeons.mouth(id))
		var way := _ort(self, Dungeons.mouth(id) + Vector3(1.1, 0, 1.1), "Descend into " + Dungeons.DEFS[id]["name"], 0.0, func(_h): enter(id, 1))
		way.reach = 3.2
		way.usable = open_now
	_rift = _ort(self, Vector3.ZERO, "Call the rift home", Config.rift_seconds, func(_h): _rift_open())
	_rift.reach = INF
	_rift.usable = func() -> bool: return floor_no > 0 and _portal == null and not _busy
	_rift.begun = _rift_begin
	_rift.stopped = _rift_close
	var cl := CanvasLayer.new()   # schwarzes Bild beim Wechsel, über der Bedienung
	cl.layer = 20
	_veil = ColorRect.new()
	_veil.color = Color(0, 0, 0, 0)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(_veil)
	add_child(cl)
	var map := KARTE.new()
	map.gruft = self
	get_parent().get_node("UI").add_child.call_deferred(map)


func _ort(parent: Node3D, at: Vector3, text: String, secs: float, what: Callable) -> Ort:
	var o := Ort.new()
	o.label = text
	o.seconds = secs
	o.done = what
	parent.add_child(o)
	o.position = at
	return o


# --- Regeln, die andere fragen -----------------------------------------------------------------------------------

func open_now() -> bool:
	return floor_no == 0 and not _alarm() and not FirstNight.on()


func _alarm() -> bool:
	return _siege.active or _siege.warning_active()


## Ist das Portal dieser Welle zu?
static func is_shut(id: String) -> bool:
	return is_instance_valid(_me) and id in _me.closed


static func shut_count() -> int:
	return _me.closed.size() if is_instance_valid(_me) else 0


## Der Eingang, durch den er hinabstieg.
static func way_in() -> Vector3:
	return Dungeons.mouth(_me.den) if _me.den != "" else Vector3.INF


## Für den Wegweiser im HUD: der Dungeon mit offenem Portal ganz in der Nähe ("" = keiner).
static func open_near(hero: Node3D) -> String:
	if is_instance_valid(_me) and _me.open_now():
		for id in Dungeons.DEFS:
			if not is_shut(id) and hero.global_position.distance_to(Dungeons.mouth(id)) < 70.0:
				return id
	return ""


## Steht der Held an einem brennenden Rastfeuer? Nur dort kann er unten speichern.
static func resting() -> bool:
	return is_instance_valid(_me) and _me.floor_no > 0 and _me.rest.get(_me.den, 0) == _me.floor_no and _me._fire != null \
			and _me._fire.global_position.distance_to(_me._hero.global_position) < 4.5


func _def() -> Dictionary:
	return Dungeons.DEFS[den]


## Laternen-Stufe: geschliffenes Glas, wache Runen Wick und Dawn im Stab, ein Rastfeuer in diesem Dungeon, Segen „Torchbearer“.
func grade() -> int:
	var g: int = _fort.crafting.lantern_grade + int(rest.has(den))
	g += int(_hero.runes.has("docht")) + int(_hero.runes.has("morgen"))
	return g + (Config.crypt_torch_grades if _hero.torch_light_mult() > 1.0 else 0)


## Faktor für den Lichtkreis der Laterne (lantern.get_light_radius).
static func light_factor() -> float:
	var over := _me.grade() - _me.floor_no if _me._world == null else 0
	return (pow(Config.crypt_dark_step, -over) if over < 0 else 1.0 + Config.crypt_light_bonus * over / Config.lantern_radius_max) \
			* maxf(pow(Config.rook_share, _me.stolen), 0.3)


# --- Hinab ---------------------------------------------------------------------------------------------------------

## Hinein in diesen Dungeon, gleich auf Etage n (1 oder die des tiefsten Rastfeuers).
func enter(id: String, n: int) -> void:
	if _busy:
		return
	_dark(func() -> void:
		den = id
		_warned = _alarm()
		get_tree().call_group("save", "save_soon")
		_build_floor(n))


func _go_down() -> void:
	if not _busy:
		_dark(_build_floor.bind(floor_no + 1))


## Bild schwarz, dann what, dann wieder hell.
func _dark(what: Callable) -> void:
	_busy = true
	var tw := create_tween()
	tw.tween_property(_veil, "color:a", 1.0, 0.35)
	tw.tween_callback(func() -> void:
		what.call()
		_busy = false)
	tw.tween_interval(0.35)
	tw.tween_property(_veil, "color:a", 0.0, 0.8)


func _build_floor(n: int) -> void:
	_clear()
	floor_no = n
	Lights.below = true
	get_parent().get_node("World").visible = false
	for e in get_tree().get_nodes_in_group("enemies"):   # Streuner oben verlieren seine Spur
		if e.has_meta("roams"):
			e.queue_free()
	Lights.air = _def()["air"]
	_deep = Node3D.new()
	_deep.position = DEEP
	add_child(_deep)
	var d := _def()
	var last: bool = n == d["floors"]
	if n > d["floors"]:
		_cross_over()
		return
	_bau = GruftBau.new(_deep, [4, 4, 5][mini(n, 3) - 1], 2, not last, d["rooms"][n - 1])
	var start := _bau.rooms[0]
	_hero.global_position = DEEP + Vector3(start.x + 0.8, 0, start.y + 1.2)
	_hero.velocity = Vector3.ZERO
	if d.get("flood", false):
		_flood = Flut.new(_bau, _hero)
		_deep.add_child(_flood)
	for i in range(1, _bau.rooms.size()):
		if not last or i != _bau.main - 1:
			_pack(i, d["packs"][n - 1].pick_random())
	for i in d["thieves"][n - 1] if d.has("thieves") else 0:
		_foe(Rook, GruftRaum.spot(_bau, 1 + (i + 1) % (_bau.rooms.size() - 1)) + Vector2(1.5, -1.5))
	var been: Array = _looted.get(den, [0, 0])
	if been[0] != _fort.day or been[1] < n:   # Seitenräume lohnen sich, jeden Tag einmal
		_looted[den] = [_fort.day, n]
		for i in range(_bau.main, _bau.rooms.size()):
			_glass(GruftRaum.spot(_bau, i), 1 if n < 3 else 2)
	var fallen: Array = _lost.get(den, [0, 0])
	if fallen[0] == n and fallen[1] > 0:
		var fell := GruftRaum.spot(_bau, 1)
		LootDrop.place(_deep, Vector3(fell.x, 0, fell.y) + DEEP, GLASS, "Black Glass", "mask", "you fell here", _take.bind(fallen[1]),
				preload("res://assets/ui/waren/schwarzglas.svg"))
		_lost.erase(den)
	_rest_fire(Vector3(start.x - 2.6, 0, start.y - 2.6))
	if last:
		_last_room(_bau.rooms[_bau.main - 1])
	else:
		var down := _ort(_deep, _bau.stairs_at, "Descend – floor %d" % (n + 1), 0.0, func(_h): _go_down())
		down.reach = 3.2
		_mark(down, "stairs", EMBER, "Floor %d" % (n + 1), Vector3(0, 0, -2.4))
	var short := n - grade()
	get_tree().call_group("hud", "found", "%s · Floor %d" % [d["name"], n], d["rule"] if n == 1 else "Darkness %d – Lantern %d" % [n, grade()], Color(1.0, 0.55, 0.28))
	if short > 0:
		get_tree().call_group("hud", "toast", "The dark swallows your light. A finer lantern glass would hold it off.", 5.0)
	Sfx.play("omen", -8.0)


## Die Schale im ersten Raum. Auf Rast-Etagen ist sie kalt, bis der Held sie anzündet.
func _rest_fire(p: Vector3) -> void:
	var rests := floor_no % Config.rest_every == 0
	var lit: bool = not rests or rest.get(den, 0) >= floor_no
	_fire = _bau.bowl(p, lit, rests)
	if not rests:
		return
	var o := _ort(_deep, p + Vector3(0.6, 0, 0.6), "Kindle the rest fire", 1.5, func(_h) -> void:
		rest[den] = floor_no
		_fire.ignite()
		_hero.heal(_hero.max_hp())
		Sfx.play("ignite")
		Sfx.play("choir", -8.0)
		get_tree().call_group("hud", "found", "The rest fire burns", "The village fire leads straight here now", Color(1.0, 0.6, 0.3))
		get_tree().call_group("save", "save_soon"))
	o.usable = func() -> bool: return rest.get(den, 0) < floor_no
	_mark(o, "fire", EMBER, "Rest fire", Vector3(0, 0, -0.8))


func _pack(room: int, kinds: Array) -> void:
	var sleep: Array = _bau.sleepers.get(room, [])   # Wachsaal: statt eines Rudels stehen Lebende zwischen den Statuen
	for i in sleep.size():
		if i < floor_no:
			var e := _foe(FOES["shieldbearer"], Vector2(sleep[i].x, sleep[i].z))
			e.model.rotation.y = sleep[i].y
			e.model.visible = false          # steckt in einer Hülle aus Stein und ist noch kein Ziel
			e.remove_from_group("enemies")
			e.set_meta("shell", GruftRaum.statue(_bau, "ritter", Vector2(sleep[i].x, sleep[i].z), PI / 2.0 - sleep[i].y, "statue", 1.25, 0.0))
	if not sleep.is_empty():
		return
	for i in kinds.size():
		var e := _foe(FOES[kinds[i]], GruftRaum.spot(_bau, room, i, kinds.size()))
		if _flood:
			_flood.sink(e)


func _foe(script: Script, at: Vector2) -> EnemyBase:
	var e: EnemyBase = script.new()
	e.player = _hero
	e.set_meta("gruft", true)
	get_parent().get_node("Enemies").add_child(e)
	e.global_position = DEEP + Vector3(at.x, 0, at.y)
	e.set_physics_process(false)
	_foes.append(e)
	return e


func _glass(at: Vector2, n: int) -> void:
	var p := Vector3(at.x, 0, at.y)
	var look := _bau.glass(p)
	var o := _ort(_deep, p, "Break the black glass", 1.2, func(_h): pass)
	_mark(o, "glass", Color(0.66, 0.7, 1.0), "Black Glass")
	o.done = func(_h) -> void:
		get_tree().call_group("hud", "toast", _take(n))
		Sfx.play_at("pick", look.global_position)
		ImpactFx.ash(_deep, look.global_position + Vector3(0, 0.6, 0), 0.7)
		look.queue_free()
		o.queue_free()


func _take(n: int) -> String:
	_hero.goods["schwarzglas"] = _hero.goods.get("schwarzglas", 0) + n
	return "+%d Black Glass" % n


## Letzte Etage: das Portal, aus dem die Welle kommt, und wer davor steht.
func _last_room(at: Vector2) -> void:
	var p := Vector3(at.x, 0, at.y)
	_wards = []
	if is_shut(den):
		for a in 7:                # kalt: nur die Klauen liegen noch da
			_bau.rubble(at + GruftRaum.BACK * 3.4 + Vector2.from_angle(a * 2.4) * 0.45 * sqrt(a), 0.4, 3)
		return
	_gate = Glutportal.new()
	_gate.position = p + Vector3(GruftRaum.BACK.x, 0, GruftRaum.BACK.y) * 3.6
	_gate.home = preload("res://assets/look/gruft/heer.jpg")
	_deep.add_child(_gate)
	_gate.set_open(1.0, 0.0 if _def().get("guard", false) else 1.0)
	if _def().get("guard", false):
		_wards.append(_foe(_def()["boss"], at))
		_wards[0].died.connect(func(e: EnemyBase) -> void:
			LootDrop.drop(_deep, e.global_position, GLASS, "Black Glass", "glass", _take.bind(3))
			get_tree().call_group("hud", "toast", "The warden falls. Behind him the portal tears open.", 5.0)
			Sfx.play("blast", -4.0)
			_gate.create_tween().tween_method(func(k: float) -> void: _gate.set_open(1.0, k), 0.0, 1.0, 1.6))
	else:
		var kinds: Array = _def()["packs"][-1].pick_random()
		for i in kinds.size():
			_wards.append(_foe(FOES[kinds[i]], at + Vector2.from_angle(TAU * i / kinds.size()) * 1.9))
	var o := _ort(_deep, _gate.position + Vector3(1.0, 0, 1.0), "Step into the world they come from", 0.0, func(_h): _go_down())
	o.reach = 2.4
	o.usable = func() -> bool: return not _wards.any(func(e): return is_instance_valid(e) and e.is_alive())
	_mark(o, "gate", Color(1.0, 0.36, 0.14), "The portal", Vector3(-1.0, 0, -1.0))


# --- Monsterwelt (zones/monsterwelt.gd) ------------------------------------------------------------------------------

func _cross_over() -> void:
	_bau = null
	Lights.mist = true
	_world = Monsterwelt.new()
	_world.id = den
	_world.hero = _hero
	_world.fallen.connect(_portal_falls)
	_deep.add_child(_world)
	_hero.global_position = DEEP + Monsterwelt.START
	_hero.velocity = Vector3.ZERO
	get_tree().call_group("hud", "found", "The other side", "The birthplace of %s" % _def()["wave"], Color(0.62, 0.74, 0.78))
	Sfx.play("omen", -2.0)


## Der Endboss ist gefallen: Das Portal ist zu, für immer. Die Welle zahlt alles auf einmal aus.
func _portal_falls(where: Vector3) -> void:
	closed.append(den)
	var d := _def()
	_hero.gain_xp(roundi(_siege.wave_xp(den) * Config.portal_xp))
	for g in d["pays"]:
		var n: int = d["pays"][g]
		LootDrop.drop(_deep, where, Goods.color_of(g), Goods.name_of(g), g, func() -> String:
			_hero.goods[g] = _hero.goods.get(g, 0) + n
			return "+%d %s" % [n, Goods.name_of(g)])
	LootDrop.drop(_deep, where, GLASS, "Black Glass", "glass", _take.bind(4))
	_siege.wave_ends(den)
	Unmaking.it.portal_shut(d["mark"])
	get_tree().call_group("hud", "found", "The portal is shut", "%s will never come again" % d["wave"], Color(0.62, 0.74, 0.78))
	var left := Dungeons.DEFS.keys().filter(func(id): return not is_shut(id)).size()
	get_tree().call_group("hud", "toast", "%s. The embers open a way home." % ("No portal you know of still burns" if left == 0
			else "%s more still burn%s" % [Run.number(left, true), "s" if left == 1 else ""]), 7.0)


# --- Karte und Schilder (ui/gruft_karte.gd, hud._draw_pointers) -------------------------------------------------------

func plan() -> GruftBau:
	return _bau


func hero_at() -> Vector3:
	return _hero.global_position


func hero_on_plan() -> Vector2:
	return Vector2(_hero.global_position.x - DEEP.x, _hero.global_position.z - DEEP.z)


## off: Das Schild hängt so weit neben der Stelle zum Benutzen.
func _mark(o: Ort, kind: String, col: Color, text: String, off := Vector3.ZERO) -> void:
	_marks.append([Vector2(o.position.x, o.position.z), kind, col, text, o, off])


## Entdeckte Ziele, die es noch gibt.
func marks() -> Array:
	return [] if _bau == null else _marks.filter(func(m): return is_instance_valid(m[4]) and not m[4].is_queued_for_deletion() and _bau.seen.has(_bau.tile_at(m[0])))


# --- Unten ---------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if floor_no == 0:
		return
	_wake_t -= delta
	if _wake_t <= 0.0:
		_wake_t = 0.25
		if _bau:
			_wake()
			_bau.explore(hero_on_plan(), Config.crypt_sight)
		if not _warned and _alarm():
			_warned = true
			Sfx.play("bell", 0.0, 0.0)
			get_tree().call_group("hud", "toast", "The bell tolls above. Call the rift – it asks no oil now.", 7.0)
	if _bau:
		_bau.path_mat.set_shader_parameter("hero", _hero.global_position - DEEP)
	for e in _embers.duplicate():
		if not e.burn(delta):
			_embers.erase(e)
	if _portal_open:
		_portal_left -= delta
		var d := _hero.global_position - _portal.global_position
		if not _busy and _hero.is_alive() and Vector2(d.x, d.z).length() < 0.95:
			_go_up()
		elif _portal_left <= 0.0 and not _busy:
			_rift_close()


## Gegner schlafen, bis der Held nah ist oder sie getroffen werden (spart auch Rechenzeit).
func _wake() -> void:
	_foes = _foes.filter(func(e) -> bool:
		if is_instance_valid(e) and e.has_meta("sunk"):
			return not _flood.heard(e)
		if is_instance_valid(e) and (e.hp < e.max_hp or e.global_position.distance_to(_hero.global_position) < (WAKE_STONE if e.has_meta("shell") else WAKE)):
			if e.has_meta("shell"):
				_break_shell(e)
			e.set_physics_process(true)
			return false
		return is_instance_valid(e))


## Eine Statue war keine: Der Stein platzt ab.
func _break_shell(e: EnemyBase) -> void:
	e.get_meta("shell").queue_free()
	e.remove_meta("shell")
	e.model.visible = true
	e.add_to_group("enemies")
	ImpactFx.chunks(_deep, e.global_position + Vector3(0, 1.0, 0), 0.7, false)
	ImpactFx.ash(_deep, e.global_position + Vector3(0, 1.0, 0), 1.2)
	Sfx.play_at("slam", e.global_position)
	Sfx.play_at("chain", e.global_position)
	get_tree().call_group("camera", "impact", 0.25)


## Glut eines Erschlagenen bleibt liegen und leuchtet (enemy_base._die).
func ember(where: Vector3) -> void:
	if floor_no == 0:
		return
	if _embers.size() >= 10:
		_embers.pop_front().queue_free()
	var e := Ember.new()
	_deep.add_child(e)
	e.global_position = Vector3(where.x, 0.05, where.z)
	_embers.append(e)


## Eine Krähe nimmt Licht aus der Laterne mit (enemies/rook.gd). Gibt zurück, wo sie sich damit niederlässt.
func steal(from: Vector3) -> Vector3:
	stolen += 1
	if stolen == 1:
		get_tree().call_group("hud", "toast", "She took a piece of your light. Bring her down.", 4.0)
	var best := from
	var far := 0.0
	for i in 24:                   # so weit wie möglich, aber der Weg dorthin ist frei und die Glut vom Helden aus zu sehen
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 24.0)
		var r := 1.0
		while r < 10.0 and _open(from + way * (r + 1.0)):
			r += 1.0
		if r * randf_range(0.7, 1.0) > far:
			far = r
			best = from + way * (r - 0.5)
	return best


func _open(p: Vector3) -> bool:
	var q := Vector2(p.x - DEEP.x, p.z - DEEP.z)
	return _bau.inside(q) if _bau else q.length() < Monsterwelt.RADIUS - 1.5


## Sie ist tot: Ihr Stück Licht fliegt zurück.
func give_back(from: Vector3) -> void:
	stolen = maxi(stolen - 1, 0)
	EmberStream.release(_hero, from, 3, Vector3.UP)


class Ember extends Node3D:
	var _left := 0.0
	var _glow: MeshInstance3D

	func _ready() -> void:
		_left = Config.crypt_ember_time
		for i in 6:
			var c := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.12, 0.07, 0.1) * randf_range(0.7, 1.5)
			c.mesh = b
			c.material_override = GruftBau.stone_mat("coal")
			c.position = Vector3(cos(i * 2.4), 0.2, sin(i * 2.4)) * 0.16 * sqrt(i)
			c.position.y = 0.03
			c.rotation = Vector3(randf(), randf() * TAU, randf())
			add_child(c)
		_glow = Wegmarken.glow(Vector3(0, 0.15, 0), Color(1.0, 0.36, 0.1), 1.6, 0.6)
		add_child(_glow)
		set_meta("light_kind", 0.0)
		Lights.register(self)

	func burn(delta: float) -> bool:
		_left -= delta
		if _left <= 0.0:
			queue_free()
			return false
		(_glow.material_override as ShaderMaterial).set_shader_parameter("strength", 0.6 * minf(_left / 3.0, 1.0))
		return true

	func get_light_radius() -> float:
		return Config.crypt_ember_radius * minf(_left / 3.0, 1.0)

	func _exit_tree() -> void:
		Lights.unregister(self)


# --- Glutportal ------------------------------------------------------------------------------------------------------

## Der Held kniet: hinter ihm (von der Kamera weg) brechen die Klauen aus dem Boden.
func _rift_begin() -> void:
	var here := _hero.global_position - DEEP
	var best := here
	for a in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, PI]:
		var p := here + Vector3(-0.707, 0, -0.707).rotated(Vector3.UP, a) * 2.9
		if _open(p + DEEP):
			best = p
			break
	_portal = Glutportal.new()
	_portal.position = best
	if _bau:
		_bau.glow_mat.set_shader_parameter("spot", best)
		_bau.path_mat.next_pass = _bau.glow_mat
		_portal.floor_glow = _bau.glow_mat
	_deep.add_child(_portal)
	_rift.global_position = _portal.global_position
	_grow = create_tween()
	_grow.tween_method(func(k: float) -> void: _portal.set_open(smoothstep(0.0, 0.7, k), smoothstep(0.62, 1.0, k)), 0.0, 1.0, Config.rift_seconds)
	Sfx.play("omen", -4.0)


func _rift_open() -> void:
	_portal_open = true
	_portal_left = 25.0
	if not _alarm() and not (_world and is_shut(den)):
		_hero.lantern.drain(_hero.lantern_max() * Config.rift_oil)
	Sfx.play("blast", -6.0)
	get_tree().call_group("camera", "impact", 0.4)
	get_tree().call_group("hud", "toast", "The rift is open – step through", 4.0)


func _rift_close() -> void:
	_portal_open = false
	if _grow:
		_grow.kill()
	var p := _portal
	_portal = null
	if p:
		p.collapse()


func _go_up() -> void:
	_dark(func() -> void:
		_leave()
		_hero.go_home()
		var p := Glutportal.new()   # am Lagerfeuer schließt sich der Riss hinter ihm
		p.bare = true
		p.position = _hero.global_position + Vector3(-1.1, 0, -1.1)
		get_parent().add_child(p)
		p.set_open(0.0, 1.0)
		p.collapse(1.2))


# --- Zurück an der Oberfläche ------------------------------------------------------------------------------------------

func _on_died() -> void:
	if floor_no > 0:
		var n: int = _hero.goods.get("schwarzglas", 0)
		_hero.goods.erase("schwarzglas")
		_lost[den] = [mini(floor_no, _def()["floors"]), n]
		if n > 0:
			get_tree().call_group("hud", "toast", "%d black glass lies on floor %d, where you fell." % [n, _lost[den][0]], 6.0)


func _leave() -> void:
	if floor_no == 0:
		return
	_clear()
	floor_no = 0
	Lights.below = false
	get_parent().get_node("World").visible = true
	get_tree().call_group("save", "save_soon")


func _clear() -> void:
	_portal_open = false
	_portal = null
	if _grow:
		_grow.kill()
	_gate = null
	_world = null
	_flood = null
	_fire = null
	stolen = 0
	Lights.mist = false
	_embers.clear()
	for e in _foes:
		if is_instance_valid(e):
			e.queue_free()
	_foes.clear()
	_marks.clear()
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.has_meta("gruft"):
			e.queue_free()
	if _deep:
		_deep.queue_free()
		_deep = null


# --- Speicherstand: nur der Fortschritt, nie mitten im Dungeon ---------------------------------------------------------

func save_data() -> Dictionary:
	return {"closed": closed, "rest": rest, "looted": _looted, "lost": _lost}


func load_data(d: Dictionary) -> void:
	closed = d.get("closed", [])
	rest = {}
	_looted = {}
	_lost = {}
	if not d.has("closed"):        # vor dem 1.1. gab es nur The Ossuary mit einem Ankerfeuer
		if d.get("anchor", false):
			rest["march"] = 3
		_lost["march"] = d.get("lost", [0, 0])
		return
	for k in d["rest"]:
		rest[k] = int(d["rest"][k])
	_looted = d["looted"]
	_lost = d["lost"]
