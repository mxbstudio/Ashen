## The First Night (31.12., Max: „Ja, so einbauen“): Einführung ohne Textwände, statt der leeren ersten Nacht. Der Held kommt
## allein aus der Gruft, kämpft, trägt eine lebendige Glut heim, entfacht das sterbende Feuer, richtet mit den vier Leuten das
## Tor auf und hält es gegen neun Angreifer und einen Rammbock. Am Morgen kommen zwei Fremde, danach läuft der Lauf wie immer.
## - Wer sie sieht: der allererste Lauf (Erbe „first_night“, ui/main_menu.gd) und „The First Night“ unter New Run. „Skip“
##   springt zum Morgen. Gespeichert wird erst dann; wer vorher aufhört, beginnt sie neu.
## - Hinweise (Hint): ein Wort an der Sache selbst, erst wenn sie nach HINT_WAIT s nicht von allein getan ist (Dash sofort).
## - Oberfläche wächst mit: shows() in der Nacht, row() für die Menü-Reihe an den Tagen danach.
## - Nicht verlierbar: Der Tod kostet keine Zeit, das Tor hält bei gate.brace (die Leute stemmen sich dagegen).
## Die Uhr des Dorfs steht bis zur Glocke. Immer dieselbe Welt (SEED), damit der Anfang geprüft ist.
class_name FirstNight
extends Node3D

enum { WAKE, CRAWLERS, LOST, EMBER, CARRY, GATE, SIEGE, DAWN }
const SEED := 77
const START := Vector3(4.8, 0, -68.4)        # lichte Stelle vor der Gruft
const HINT_WAIT := 4.0
const FIRE_REST := 0.32                      # so viel brennt vom Feuer noch
const GIFTS := {"holz": 15, "brei": 14, "boegen": 2}   # gleicht den Tag aus, der dem Dorf fehlt (Messung 31.12.)
const LOST_SCRIPT := preload("res://scripts/enemies/lost.gd")
const CRAWLER := preload("res://scripts/enemies/crawler.gd")

static var _me: FirstNight

var step := WAKE
var place: Ort                     # hier kniet er gerade: Feuer, dann Tor
var _t := 0.0                      # s in diesem Schritt
var _hero: Node3D
var _fort: Fortress
var _siege: Node
var _fire: Node3D
var _gate: Node3D
var _foes: Array = []
var _last := Vector3.ZERO          # hier fiel der letzte Gegner
var _packs := 0
var _near_t := 0.0                 # zuletzt war einer nah
var _ember: LootDrop
var _glow: OmniLight3D             # die Glut in seiner Hand
var _wave := 0.0                   # m: so weit brennen die Lichter im Lager schon
var _crew: Array = []              # [Bewohner, Ziel, Bewegung]
var _dashed := false
var _hint: Hint
var _hidden: Array = []            # Bedienung, die bis zum Morgen ruht
var _skip: Button


static func on() -> bool:
	return is_instance_valid(_me)


## Ist dieser Teil der Oberfläche schon da? "skills" mit dem ersten Gegner, "top" (obere Leiste, Meldungen) mit dem Feuer,
## "level" (Stufenaufstieg) kurz danach.
static func shows(what: String) -> bool:
	return not on() or _me.step >= {"skills": CRAWLERS, "top": GATE, "level": GATE}[what] \
			and (what != "level" or _me.step > GATE or _me._t > 4.5)


## Menü-Reihe (UiStyle.place_in_row): im ersten Lauf kommt jeder Knopf, wenn man ihn das erste Mal braucht.
## 0 Leiste · 1 Bewohner · 2 Lager · 3 Bauen · 4 Ausrüstung
static func row(i: int) -> bool:
	if on():
		return false
	var tree := Engine.get_main_loop() as SceneTree
	var f := tree.get_first_node_in_group("fortress") as Fortress if Run.first else null
	if f == null or f.day >= 3 or i == 3:
		return true
	var p := tree.get_first_node_in_group("player")
	match i:
		0: return not p.skill_bar.stash.is_empty()
		4: return p.runes.found > 0 or not p.talismans.is_empty()
	return not f.buildings.is_empty()


## Darf er hier knien? In dieser Nacht nur an der Stelle, um die es gerade geht.
static func allows(o: Ort) -> bool:
	return not on() or o == _me.place


## Brennen Laternen und Torfeuer an dieser Stelle? Sie gehen nach und nach an, sobald das Feuer brennt.
static func lit_at(p: Vector3) -> bool:
	return not on() or p.distance_to(_me._fire.global_position) < _me._wave


func _ready() -> void:
	_me = self
	var main := get_parent()
	_hero = main.get_node("Player")
	_fort = main.get_node("Fortress")
	_siege = main.get_node("Siege")
	_fire = main.get_node("Fire")
	_gate = _fort.defense.gate_node()
	main.get_node("Enemies").enabled = false
	_fort.set_process(false)
	_fort.day_time = Config.day_length * 0.8
	_fort._last_phase = "night"
	for g in GIFTS:
		_fort.add_good(g, GIFTS[g])
	_siege.set_process(false)
	_fire.strength = FIRE_REST
	_gate.hp = 0.0
	_gate._update_look()   # aus den Angeln; aufhalten tut es trotzdem, damit nichts ins Lager läuft
	_hero.respawned.connect(_on_respawned)
	_hero.dashed.connect(func(): _dashed = true)
	_siege.siege_ended.connect(func(_held, _final): _go(DAWN))
	var ui := main.get_node("UI")
	for n in ["BuildButton", "GateButton", "ZoomButtons", "VillageSigns"]:
		var c: Control = ui.get_node(n)
		c.visible = false
		c.process_mode = PROCESS_MODE_DISABLED
		_hidden.append(c)
	_hint = Hint.new()
	ui.add_child(_hint)
	_skip = UiStyle.button("Skip", UiStyle.BONE, 18, Vector2(96, 44))
	_skip.add_to_group("touch_blockers")
	_skip.pressed.connect(skip)
	ui.add_child(_skip)
	var veil := ColorRect.new()   # aus dem Schwarz
	veil.color = Color.BLACK
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(veil)
	var tw := veil.create_tween()
	tw.tween_interval(0.4)
	tw.tween_property(veil, "color:a", 0.0, 2.2)
	tw.tween_callback(veil.queue_free)
	_to_start()


func _exit_tree() -> void:
	for n in [_hint, _skip]:
		if is_instance_valid(n):
			n.queue_free()


func _to_start() -> void:
	_hero.global_position = START
	_hero.unstick()
	_hero.camera_rig.global_position = START
	_hero.lantern.fuel = _hero.lantern._max() * 0.3


func _go(to: int) -> void:
	step = to
	_t = 0.0
	_hint.word = ""


func _process(delta: float) -> void:
	_t += delta
	_skip.position = Vector2(UiStyle.column(_hint.size).position.x + 16.0, 34.0 + UiStyle.safe_top(get_viewport()))
	_skip.visible = _hero.is_alive() and not get_tree().paused
	_crew_step(delta)
	if _glow:
		_hero.lantern._flare = maxf(_hero.lantern._flare, 0.75)   # die Glut leuchtet weit
	if step >= GATE:
		_wave += delta * 14.0
	if not _hero.is_alive():
		return
	match step:
		WAKE:
			if _hero.global_position.distance_to(START) > 1.5:
				_hint.word = ""
			elif _t > HINT_WAIT:
				_hint.show_at("Move", func(): return _hero.global_position + Vector3(1.6, 0, 1.6))
			if _t > 9.0 or _hero.global_position.distance_to(START) > 4.0:
				_go(CRAWLERS)
		CRAWLERS:   # erst drei, dann fünf
			if _cleared():
				if _packs == 2:
					_go(LOST)
				elif _t > 1.0:
					_spawn(CRAWLER, [3, 5][_packs], 6.0)
					_packs += 1
		LOST:   # holt weit aus: Zeit zum Ausweichen
			if _packs == 2 and _t > 1.5:
				_spawn(LOST_SCRIPT, 1, 7.0)
				_packs += 1
			elif _packs == 3 and _cleared():
				_ember = LootDrop.drop(get_parent(), _last, AshFx.EMBER, "Still burning", "heart", _take_ember)
				_go(EMBER)
			elif not _foes.is_empty() and not _dashed and _foes[0].global_position.distance_to(_hero.global_position) < 6.0:
				_hint.show_at("Dash", _hero_or_knob, "Space")
			elif _dashed:
				_hint.word = ""
		EMBER:
			if _t > HINT_WAIT:
				var at: Vector3 = _ember._to   # sie ist weg, bevor das Wort verblasst
				_hint.show_at("Take it", func(): return at)
		CARRY:
			var home: float = _hero.global_position.distance_to(_fire.global_position)
			if home < 14.0:
				if _hero._pray_at:
					_hint.word = ""
				else:
					_hint.show_at("Give it to the fire", func(): return _fire.global_position + Vector3(0, 0, 2.4))
			elif _t > HINT_WAIT:
				_hint.show_at("Bring it home", func(): return _gate.global_position)
			if _packs < 5 and _t > 2.5 and _cleared() and _hero.global_position.z < -34.0:   # die Glut lockt sie an
				_spawn(CRAWLER, [6, 3][_packs - 3], 9.0)
				_packs += 1
		GATE:
			if _hero._pray_at or _t < HINT_WAIT:
				_hint.word = ""
			elif place:
				_hint.show_at("Raise the gate", func(): return _gate.global_position + Vector3(0, 0, 1.5))
		SIEGE:
			if _hero.global_position.z < -13.0 or _t > 20.0:
				_hint.word = ""
			elif _t > HINT_WAIT:
				_hint.show_at("Hold the gate", func(): return _gate.global_position + Vector3(0, 0, -5))
			if _crew.is_empty() and _gate.hp <= _gate.max_hp() * (_gate.brace + 0.15):
				_brace()
		DAWN:
			if _fort.day > 1:
				_finish()
			elif _t > 2.0:   # kurz still, dann wird es hell
				_fort.day_time = maxf(_fort.day_time, Config.day_length - 1.0)


## Hierhin zeigt „Dash“: am Handy auf den Knopf, sonst neben den Helden.
func _hero_or_knob() -> Variant:
	var touch: Control = get_parent().get_node("UI/TouchControls")
	return touch.button_center("dash") - Vector2(0, 100) if UiStyle.is_phone() else _hero.global_position + Vector3(1.6, 0, 1.6)


# --- Gegner --------------------------------------------------------------------------------------------------------

## Sind alle erschlagen? Kommt 5 s lang keiner heran (abgehängt, zwischen Bäumen fest), tauchen sie in der Nähe wieder auf.
func _cleared() -> bool:
	_foes = _foes.filter(func(e): return is_instance_valid(e) and e.is_alive())
	for e in _foes:
		if e.global_position.distance_to(_hero.global_position) < 9.0:
			_near_t = _t
	if _t > _near_t + 5.0 or _t < _near_t:
		_near_t = _t
		for e in _foes:
			e.global_position = _spot(7.0)
			e.rise()
	if not _foes.is_empty():
		_last = _foes[0].global_position
	return _foes.is_empty()


func _spawn(script: Script, n: int, dist: float) -> void:
	var at := _spot(dist)
	Sfx.play_at("howl", at, -4.0, 0.1)
	for i in n:
		var e: EnemyBase = script.new()
		e.player = _hero
		get_parent().get_node("Enemies").add_child(e)
		e.global_position = at + Vector3(randf_range(-2.2, 2.2), 0, randf_range(-2.2, 2.2))
		e.rise()
		_foes.append(e)


## Stelle draußen, dist m vom Helden, mit möglichst viel Luft zwischen den Bäumen.
func _spot(dist: float) -> Vector3:
	var forest := get_tree().get_first_node_in_group("forest")
	var best := Vector3.INF
	var room := -1.0
	for i in 12:
		var p := _hero.global_position + Vector3(0, 0, -dist).rotated(Vector3.UP, TAU * i / 12.0)
		if not Outland.is_outside(p, 3.0):
			continue
		var tree: int = forest.nearest(p, 3.0)
		var r: float = randf() + (3.0 if tree < 0 else forest.tree_pos(tree).distance_to(p))
		if r > room:
			room = r
			best = p
	return best if best != Vector3.INF else Vector3(0, 0, -30)


# --- Glut, Feuer, Tor ----------------------------------------------------------------------------------------------

func _take_ember() -> String:
	if step == EMBER:
		_go(CARRY)
		_glow = OmniLight3D.new()
		_glow.light_color = Color(1, 0.42, 0.12)
		_glow.light_energy = 3.0
		_glow.omni_range = 7.0
		_glow.position.y = 1.3
		_hero.add_child(_glow)
		_hero.lantern.fuel = _hero.lantern._max()
		place = _ort(_fire.global_position, "Give it to the fire", 2.0, 4.2, "Fixing_Kneeling", _kindle)
	return "Living Ember"


func _ort(at: Vector3, text: String, secs: float, reach: float, move: String, what: Callable) -> Ort:
	var o := Ort.new()
	o.label = text
	o.seconds = secs
	o.reach = reach
	o.move = move
	o.done = func(_h): what.call()
	add_child(o)
	o.global_position = at
	return o


func _drop_place() -> void:
	if place:
		place.queue_free()
		place = null
	if _glow:
		_glow.queue_free()
		_glow = null


func _kindle() -> void:
	_drop_place()
	EmberStream.release(_hero, _hero.global_position + Vector3(0, 1.2, 0), 7, _fire.global_position - _hero.global_position, _fire)
	Lights.cold_flash(_fire.global_position, 9.0, AshFx.EMBER, 2.0)
	ImpactFx.sparks(get_parent(), _fire.global_position + Vector3(0, 1.0, 0), 60)
	ImpactFx.shockwave(get_parent(), _fire.global_position + Vector3(0, 0.25, 0))
	Sfx.play("slam", -2.0, 0.05)
	get_tree().call_group("camera", "impact", 0.7)
	create_tween().tween_property(_fire, "strength", 1.0, 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for e in _foes:   # der Schein verbrennt, was ihm bis ans Tor gefolgt ist
		if is_instance_valid(e) and e.is_alive():
			e.take_damage(9999.0, null)
	_go(GATE)
	var speaker: Node3D = _fort.residents[-1]   # rechts vom Feuer, also ganz im Bild
	await get_tree().create_timer(1.2, false).timeout
	if step != GATE:
		return
	speaker.shout("It burns. It burns again.")
	await get_tree().create_timer(2.0, false).timeout
	if step != GATE:
		return
	_crew = []
	for i in _fort.residents.size():   # alle ans Tor
		_crew.append([_fort.residents[i], Vector3(-2.7 + i * 1.8, 0, -9.9), "Push"])
	place = _ort(_gate.global_position + Vector3(0, 0, 1.6), "Raise the gate", 4.0, 3.4, "Push", _raise_gate)


func _raise_gate() -> void:
	_drop_place()
	_gate.repair_full()
	_gate.brace = 0.1
	for x in [-2.0, 0.0, 2.0]:
		ImpactFx.dust(get_parent(), _gate.global_position + Vector3(x, 0, 0.6), Vector3.UP)
	Lights.cold_flash(_gate.global_position, 7.0, AshFx.EMBER, 1.6)
	Sfx.play("slam", 0.0, 0.05)
	Sfx.play("gate", 0.0, 0.0)
	get_tree().call_group("camera", "impact", 0.9)
	_go(SIEGE)
	await get_tree().create_timer(2.5, false).timeout
	if step == SIEGE:
		_wake_village()
		_siege.ram = true
		_siege._start()


## Das Dorf lebt wieder selbst: Uhr, Bewohner, Bögen.
func _wake_village() -> void:
	_fort.defense._hand_out_bows()
	_free_crew()
	_fort.set_process(true)
	_siege.last_night = _fort.day   # in dieser Nacht kommt nichts mehr nach
	_siege._wind_told = _fort.day
	_siege.set_process(true)


# --- Die vier Leute ------------------------------------------------------------------------------------------------

## Sie kauern am letzten Rest Feuer, gehen ans Tor, stemmen sich dagegen.
func _crew_step(delta: float) -> void:
	if step < GATE and _crew.is_empty():
		if _fort.residents.any(func(r): return r.fig == null):
			return   # ihre Körper entstehen im ersten Bild
		for i in _fort.residents.size():
			var r: Node3D = _fort.residents[i]
			r.set_process(false)
			var at := _fire.global_position + Vector3([-2.4, 2.4, -2.7, 2.7][i % 4], 0, [1.6, 1.4, -1.0, -1.2][i % 4])
			r.global_position = at
			r.rotation.y = atan2(_fire.global_position.x - at.x, _fire.global_position.z - at.z)
			_crew.append([r, at, "Fixing_Kneeling"])
	for c in _crew:
		var r: Resident = c[0]
		if not is_instance_valid(r):
			continue
		var way: Vector3 = c[1] - r.global_position
		way.y = 0.0
		var go := minf(way.length(), 4.2 * delta)
		if way.length() > 0.05:
			r.global_position += way.normalized() * go
			r.rotation.y = lerp_angle(r.rotation.y, atan2(way.x, way.z), minf(delta * 8.0, 1.0))
		elif c[2] == "Push":
			r.rotation.y = lerp_angle(r.rotation.y, PI, minf(delta * 8.0, 1.0))
		r.fig.work("" if way.length() > 0.05 else c[2])
		r.fig.update(go / maxf(delta, 0.001))


## Das Tor gibt nach: Wer nicht oben schießt, stemmt sich dagegen.
func _brace() -> void:
	for r in _fort.residents:
		if r.state != Resident.State.DEFEND and r.state != Resident.State.WATCH and r.global_position.z > -11.0 and r.global_position.y < 1.0:
			r.set_process(false)
			_crew.append([r, Vector3(-1.4 + _crew.size() * 1.4, 0, -10.2), "Push"])
	if not _crew.is_empty():
		_crew[0][0].shout("Hold it. HOLD IT!")


func _free_crew() -> void:
	for c in _crew:
		if is_instance_valid(c[0]):
			c[0].set_process(true)
	_crew = []


# --- Tod, Überspringen, Morgen -------------------------------------------------------------------------------------

## Vor der Glut beginnt er wieder an der Gruft, danach steht er wie immer am Feuer auf.
func _on_respawned() -> void:
	if step >= EMBER:
		return
	for e in _foes:
		if is_instance_valid(e):
			e.queue_free()
	_foes = []
	_packs = clampi(_packs - 1, 0, 2)
	_to_start()
	_go(CRAWLERS if step < LOST or _packs < 2 else LOST)


func skip() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.is_in_group("boss"):
			e.queue_free()
	_drop_place()
	_fire.strength = 1.0
	_wave = INF
	if _gate.hp <= 0.0:
		_gate.repair_full()
	if _siege.active:
		_siege.dawn_retreat()
	elif step != DAWN:
		if not _siege.is_processing():
			_wake_village()
		_go(DAWN)
	_hero.global_position = _fire.global_position + Vector3(0, 0, 2.5)


## Es wird hell, zwei Fremde haben das Feuer gesehen.
func _finish() -> void:
	_me = null
	_free_crew()
	_gate.brace = 0.0
	get_parent().get_node("Enemies").enabled = true
	for c in _hidden:
		c.process_mode = PROCESS_MODE_INHERIT
		c.visible = true
	var guests: Array = [-0.9, 0.9].map(func(x): return _fort._add_resident(Vector3(x, 0, -9.5)))
	_fort.labor._assign_jobs()
	guests[0].shout("We saw your fire from the ridge.")
	_fort.pleas._cool = 8.0   # die erste Bitte des Dorfs
	var save := get_tree().get_first_node_in_group("save")
	var e: Dictionary = save.erbe()
	e["first_night"] = true
	save.erbe_write(e)
	save.save_soon()
	queue_free()


## Ein Wort an der Sache selbst; liegt sie außerhalb des Bilds, steht es am Rand und zeigt hin.
class Hint extends Control:
	var word := "":
		set(v):
			if v != "":
				_shown = v
			word = v
	var _shown := ""
	var _key := ""
	var _at := Callable()          # Stelle in der Welt (Vector3) oder auf dem Bildschirm (Vector2)
	var _a := 0.0

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_at(w: String, at: Callable, key := "") -> void:
		if word != w:
			word = w
			_at = at
			_key = "" if UiStyle.is_phone() else key

	func _process(delta: float) -> void:
		_a = move_toward(_a, 1.0 if word != "" else 0.0, delta * 3.0)
		queue_redraw()

	func _draw() -> void:
		var cam := get_viewport().get_camera_3d()
		if _a <= 0.0 or cam == null or not _at.is_valid():
			return
		var pos: Variant = _at.call()
		var p: Vector2 = pos if pos is Vector2 else cam.unproject_position(pos)
		var font := get_theme_default_font()
		var col := UiStyle.column(size)
		var r := Rect2(col.position.x + 150.0, 230.0, col.size.x - 300.0, UiStyle.bottom(size) - 230.0 - 480.0)
		var glow := Color(UiStyle.EMBER, _a)
		if pos is Vector3 and not r.has_point(p):
			var mid := r.get_center()
			var d := (p - mid).normalized()
			var k := INF
			if d.x != 0.0:
				k = minf(k, ((r.end.x if d.x > 0.0 else r.position.x) - mid.x) / d.x)
			if d.y != 0.0:
				k = minf(k, ((r.end.y if d.y > 0.0 else r.position.y) - mid.y) / d.y)
			p = mid + d * k
			for i in 3:
				var q := p + d * (30.0 + i * 13.0)
				var n := d.orthogonal()
				draw_polyline([q - d * 9.0 + n * 11.0, q, q - d * 9.0 - n * 11.0], Color(glow, _a * (0.9 - i * 0.25)), 3.0, true)
		var pad := 0.0 if _key == "" else font.get_string_size(_key, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 34.0
		var w := font.get_string_size(_shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x + pad
		var x := clampf(p.x - w / 2.0, col.position.x + 30.0, col.end.x - w - 30.0)
		for i in 7:   # weicher dunkler Grund
			draw_rect(Rect2(x - 30.0 + i * 4.0, p.y - 32.0 + i, w + 60.0 - i * 8.0, 46.0 - i * 2.0), Color(0.01, 0.01, 0.012, 0.11 * _a))
		if _key != "":
			draw_rect(Rect2(x, p.y - 26.0, pad - 14.0, 32.0), glow, false, 2.0)
			draw_string(font, Vector2(x + 10.0, p.y - 2.0), _key, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, glow)
		draw_string(font, Vector2(x + pad, p.y + 2.0), _shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(0.96, 0.9, 0.8, _a))
