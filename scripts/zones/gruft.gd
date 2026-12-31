## The Ossuary (24.12., Max): die erste Gruft unter der Karte. Entwurf: Projektordner look/dungeons/.
## - Eingang draußen (MOUTH), einmal am Tag. Drei Etagen, jedes Mal neu gemischt (look/gruft_bau.gd), Dunkelheit 1–3.
## - Laternen-Stufe gegen Dunkelheit: je fehlende Stufe schrumpft der Lichtkreis (light_factor). Unten sieht man Gegner nur
##   im Licht (Lights.below). Erschlagene lassen Glut liegen, die ein paar Sekunden leuchtet (ember).
## - Heim nur durchs Glutportal: überall rufbar (Ort _rift), kostet Öl, bei Belagerung nichts. Die Uhr des Dorfs läuft weiter.
## - Schwarzglas (Ware) für die Laterne; auf Etage 3 der Grabwächter und das Ankerfeuer, das jede Belagerung schwächt.
## - Tod: Schwarzglas bleibt auf der Etage liegen, bis man es holt oder wieder stirbt.
## Der Gruftraum liegt weit neben der Karte (DEEP); solange der Held unten ist, ruht die Oberwelt (World unsichtbar).
class_name Gruft
extends Node3D

const MOUTH := Vector3(0, 0, -76)
const DEEP := Vector3(0, 0, -3000)
const AMBIENT := Color(0.34, 0.36, 0.44)
const NAME := "The Ossuary"
const FLOORS := 3
const GLASS := Color(0.62, 0.62, 0.95)
const WARDEN := preload("res://scripts/enemies/grabwaechter.gd")
const KARTE := preload("res://scripts/ui/gruft_karte.gd")
const EMBER := Color(1.0, 0.55, 0.25)
const FOES := {"crawler": preload("res://scripts/enemies/crawler.gd"), "lost": preload("res://scripts/enemies/lost.gd"),
	"slinger": preload("res://scripts/enemies/slinger.gd"), "shieldbearer": preload("res://scripts/enemies/shieldbearer.gd"),
	"lighteater": preload("res://scripts/enemies/lighteater.gd")}
## Gruppen je Etage; eine davon je Raum
const PACKS := [
	[["crawler", "crawler", "crawler"], ["lost"], ["crawler", "crawler", "lost"]],
	[["crawler", "crawler", "crawler", "slinger"], ["lost", "lost"], ["shieldbearer", "crawler", "crawler"], ["lighteater", "crawler", "crawler"]],
	[["shieldbearer", "slinger", "slinger"], ["lost", "lost", "crawler", "crawler"], ["shieldbearer", "lost", "lighteater"]],
]
## Räume je Etage (look/gruft_raum.gd): oben fällt noch Mondlicht herein, unten kommt das Licht aus der Tiefe
const ROOMS := [
	["vigil", "nave", "ashfall", "gibbets", "guard"],
	["vigil", "nave", "ashfall", "gibbets", "guard", "well", "span"],
	["nave", "gibbets", "guard", "well", "span"],
]
const WAKE := 9.0                  # m: so nah erwachen die Gegner eines Raums …
const WAKE_STONE := 3.4            # … und die Statuen, die keine sind

static var _me: Gruft

var floor_no := 0                  # 0 = oben
var anchor := false                # das Ankerfeuer auf Etage 3 brennt
var _day := 0                      # an diesem Tag war er schon unten
var _lost := [0, 0]                # [Etage, Schwarzglas], das beim Tod liegen blieb
var _hero: Node3D
var _fort: Node3D
var _siege: Node
var _deep: Node3D
var _bau: GruftBau
var _foes: Array[EnemyBase] = []
var _warden: EnemyBase
var _rift: Ort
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
	GruftBau.mouth(self, MOUTH)
	var way := _ort(self, MOUTH + Vector3(1.1, 0, 1.1), "Descend into " + NAME, 0.0, func(_h): _go_down())
	way.reach = 3.2
	way.usable = func() -> bool: return open_today() and not _alarm()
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

func open_today() -> bool:
	return _fort.day != _day and not FirstNight.on()


func _alarm() -> bool:
	return _siege.active or _siege.warning_active()


## Für den Wegweiser im HUD: Eingang offen und nicht weit.
static func open_near(hero: Node3D) -> bool:
	return is_instance_valid(_me) and _me.open_today() and hero.global_position.distance_to(MOUTH) < 70.0


## Laternen-Stufe: geschliffenes Glas, wache Runen Wick und Dawn im Stab, Ankerfeuer, Segen „Torchbearer“.
func grade() -> int:
	var g: int = _fort.crafting.lantern_grade + int(anchor)
	g += int(_hero.runes.has("docht")) + int(_hero.runes.has("morgen"))
	return g + (Config.crypt_torch_grades if _hero.torch_light_mult() > 1.0 else 0)


## Faktor für den Lichtkreis der Laterne (lantern.get_light_radius).
static func light_factor() -> float:
	var over := _me.grade() - _me.floor_no
	return pow(Config.crypt_dark_step, -over) if over < 0 else 1.0 + Config.crypt_light_bonus * over / Config.lantern_radius_max


func siege_factor() -> float:
	return 1.0 - Config.anchor_relief * int(anchor)


# --- Hinab ---------------------------------------------------------------------------------------------------------

func _go_down() -> void:
	if _busy:
		return
	_dark(func() -> void:
		if floor_no == 0:
			_day = _fort.day
			_warned = _alarm()
			get_tree().call_group("save", "save_soon")
		_build_floor(floor_no + 1))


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
	_deep = Node3D.new()
	_deep.position = DEEP
	add_child(_deep)
	_bau = GruftBau.new(_deep, [4, 4, 5][n - 1], 2, n < FLOORS, ROOMS[n - 1])
	var start := _bau.rooms[0]
	_hero.global_position = DEEP + Vector3(start.x + 0.8, 0, start.y + 1.2)
	_hero.velocity = Vector3.ZERO
	for i in range(1, _bau.rooms.size()):
		if n < FLOORS or i != _bau.main - 1:
			_pack(i, PACKS[n - 1][randi() % PACKS[n - 1].size()])
	for i in range(_bau.main, _bau.rooms.size()):   # Seitenräume lohnen sich
		_glass(GruftRaum.spot(_bau, i), [1, 1, 2][n - 1])
	if _lost[0] == n and _lost[1] > 0:
		var fell := GruftRaum.spot(_bau, 1)
		LootDrop.place(_deep, Vector3(fell.x, 0, fell.y) + DEEP, GLASS, "Black Glass", "mask", "you fell here", _take.bind(_lost[1]),
				preload("res://assets/ui/waren/schwarzglas.svg"))
		_lost = [0, 0]
	if n < FLOORS:
		var down := _ort(_deep, _bau.stairs_at, "Descend – floor %d" % (n + 1), 0.0, func(_h): _go_down())
		down.reach = 3.2
		_mark(down, "stairs", EMBER, "Floor %d" % (n + 1), Vector3(0, 0, -2.4))
	else:
		_last_room(_bau.rooms[_bau.main - 1])
	var short := n - grade()
	get_tree().call_group("hud", "found", "%s · Floor %d" % [NAME, n], "Darkness %d – Lantern %d" % [n, grade()], Color(1.0, 0.55, 0.28))
	if short > 0:
		get_tree().call_group("hud", "toast", "The dark swallows your light. A finer lantern glass would hold it off.", 5.0)
	Sfx.play("omen", -8.0)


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
		_foe(FOES[kinds[i]], GruftRaum.spot(_bau, room, i, kinds.size()))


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


## Etage 3: der Grabwächter vor dem Ankerfeuer.
func _last_room(at: Vector2) -> void:
	var p := Vector3(at.x, 0, at.y)
	var fire := _bau.bowl(p + Vector3(-1.6, 0, -4.4), anchor, true)
	_warden = _foe(WARDEN, at + Vector2(-1.0, -2.0))
	_warden.died.connect(func(e: EnemyBase) -> void:
		LootDrop.drop(_deep, e.global_position, GLASS, "Black Glass", "glass", _take.bind(3))
		get_tree().call_group("hud", "toast", "The warden falls." if anchor else "The warden falls. The anchor fire can be lit.", 5.0))
	var o := _ort(_deep, fire.position + Vector3(0, 0, 0.8), "Light the anchor fire", 2.0, func(_h) -> void:
		anchor = true
		fire.ignite()
		Sfx.play("ignite")
		Sfx.play("choir", -8.0)
		get_tree().call_group("hud", "found", "The anchor fire burns", "%d %% fewer attackers each siege" % roundi(Config.anchor_relief * 100), Color(1.0, 0.6, 0.3)))
	o.usable = func() -> bool: return not anchor and not is_instance_valid(_warden)
	_mark(o, "fire", EMBER, "Anchor fire", Vector3(0, 0, -0.8))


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
	return _marks.filter(func(m): return is_instance_valid(m[4]) and not m[4].is_queued_for_deletion() and _bau.seen.has(_bau.tile_at(m[0])))


# --- Unten ---------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if floor_no == 0:
		return
	_wake_t -= delta
	if _wake_t <= 0.0:
		_wake_t = 0.25
		_wake()
		_bau.explore(hero_on_plan(), Config.crypt_sight)
		if not _warned and _alarm():
			_warned = true
			Sfx.play("bell", 0.0, 0.0)
			get_tree().call_group("hud", "toast", "The bell tolls above. Call the rift – it asks no oil now.", 7.0)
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
func ember(at: Vector3) -> void:
	if floor_no == 0:
		return
	if _embers.size() >= 10:
		_embers.pop_front().queue_free()
	var e := Ember.new()
	_deep.add_child(e)
	e.global_position = Vector3(at.x, 0.05, at.z)
	_embers.append(e)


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
		if _bau.inside(Vector2(p.x, p.z)):
			best = p
			break
	_portal = Glutportal.new()
	_portal.position = best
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
	if not _alarm():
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
		_lost = [floor_no, n]
		if n > 0:
			get_tree().call_group("hud", "toast", "%d black glass lies on floor %d, where you fell." % [n, floor_no], 6.0)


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


# --- Speicherstand: nur der Fortschritt, nie mitten in der Gruft ---------------------------------------------------------

func save_data() -> Dictionary:
	return {"day": _day, "anchor": anchor, "lost": _lost}


func load_data(d: Dictionary) -> void:
	_day = int(d.get("day", 0))
	anchor = bool(d.get("anchor", false))
	var l: Array = d.get("lost", [0, 0])
	_lost = [int(l[0]), int(l[1])]
