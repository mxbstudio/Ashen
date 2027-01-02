## The First Night (31.12., Max: „Ja, so einbauen“): Einführung ohne Textwände, statt der leeren ersten Nacht. Der Held geht die
## Laternenstraße heim (2.1., first_road.gd), lernt dabei kämpfen und bringt den Talg mit, der das sterbende Feuer entfacht, richtet
## mit den vier Leuten das Tor auf und hält es gegen neun Angreifer und einen Rammbock. Am Morgen gehören die zwei, die mit ihm
## gingen, zum Dorf, danach läuft der Lauf wie immer.
## - Wer sie sieht: der allererste Lauf (Erbe „first_night“, ui/main_menu.gd) und „The First Night“ unter New Run. „Skip“
##   springt zum Morgen. Der Spielstand beginnt erst dort; davor merkt sich das Erbe („road“), wie weit er ist.
## - Hinweise (Hint): ein Wort an der Sache selbst, erst wenn sie nach HINT_WAIT s nicht von allein getan ist (Dash sofort).
## - Oberfläche wächst mit: shows() in der Nacht, row() für die Menü-Reihe an den Tagen danach.
## - Nicht verlierbar: Der Tod kostet keine Zeit, das Tor hält bei gate.brace (die Leute stemmen sich dagegen).
## Die Uhr des Dorfs steht bis zur Glocke. Immer dieselbe Welt (SEED), damit der Anfang geprüft ist.
class_name FirstNight
extends Node3D

enum { ROAD, GATE, SIEGE, DAWN }
const SEED := 77
const HINT_WAIT := 4.0
const FIRE_REST := 0.32                      # so viel brennt vom Feuer noch
const GIFTS := {"holz": 15, "brei": 14, "boegen": 2}   # gleicht den Tag aus, der dem Dorf fehlt (Messung 31.12.)
const LOST_SCRIPT := preload("res://scripts/enemies/lost.gd")
const CRAWLER := preload("res://scripts/enemies/crawler.gd")

static var _me: FirstNight

var step := ROAD
var road := FirstRoad.new()
var place: Ort                     # hier kniet er gerade: Feuer, dann Tor
var _t := 0.0                      # s in diesem Schritt
var _hero: Node3D
var _fort: Fortress
var _siege: Node
var _fire: Node3D
var _gate: Node3D
var _wave := 0.0                   # m: so weit brennen die Lichter im Lager schon
var _crew: Array = []              # [Bewohner, Ziel, Bewegung]
var _hint: Hint
var _hidden: Array = []            # Bedienung, die bis zum Morgen ruht
var _skip: Button


static func on() -> bool:
	return is_instance_valid(_me)


## Ist dieser Teil der Oberfläche schon da? "skills" mit dem ersten Gegner, "top" (obere Leiste, Meldungen) mit dem Feuer,
## "level" (Stufenaufstieg) an den Laternen und dann wieder kurz nach dem Feuer.
static func shows(what: String) -> bool:
	if not on():
		return true
	match what:
		"skills": return _me.step > ROAD or _me.road.chapter > FirstRoad.KETTLE
		"top": return _me.step > ROAD
	return _me.step != GATE or _me._t > 4.5


## Karten, die der Stufenaufstieg auf der Straße zeigt ([] = gewürfelt).
static func cards() -> Array[String]:
	return _me.road.cards if on() else ([] as Array[String])


## Ist seine Laterne voll genug für Daybreak?
static func dawn() -> bool:
	return on_road() and _me.road.brim >= 1.0


static func on_road() -> bool:
	return on() and _me.step == ROAD


## Auf der Straße fängt ihn die Laterne auf, statt dass er stirbt.
static func caught() -> bool:
	if on_road():
		_me.road.catch_fall()
	return on_road()


static func road_render(e: EnemyBase) -> void:
	_me.road.render(e)


## Menü-Reihe (UiStyle.place_in_row): im ersten Lauf kommt jeder Knopf, wenn man ihn das erste Mal braucht.
## 0 Leiste · 1 Bewohner · 2 Lager · 3 Bauen · 4 Ausrüstung
static func row(i: int) -> bool:
	if on():
		return i == 0 and _me.step == ROAD and _me.road.bar_open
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
	add_child(road)
	var saved: Dictionary = get_tree().get_first_node_in_group("save").erbe().get("road", {})
	road.begin(self, saved)
	if road.chapter == FirstRoad.DONE:
		_hero.global_position = _fire.global_position + Vector3(0, 0, 2.5)
		_hero.camera_rig.global_position = _hero.global_position
		_fire.strength = 1.0
		_to_gate()


func _exit_tree() -> void:
	for n in [_hint, _skip]:
		if is_instance_valid(n):
			n.queue_free()


func _go(to: int) -> void:
	step = to
	_t = 0.0
	_hint.word = ""


func _process(delta: float) -> void:
	_t += delta
	_skip.position = Vector2(UiStyle.column(_hint.size).position.x + 16.0, 34.0 + UiStyle.safe_top(get_viewport()))
	_skip.visible = _hero.is_alive() and not get_tree().paused
	_crew_step(delta)
	if step >= GATE:
		_wave += delta * 14.0
	if not _hero.is_alive():
		return
	match step:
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
			_edda()
			if _crew.is_empty() and _gate.hp <= _gate.max_hp() * (_gate.brace + 0.15):
				_brace()
		DAWN:
			if _fort.day > 1:
				_finish()
			elif _t > 2.0:   # kurz still, dann wird es hell
				_fort.day_time = maxf(_fort.day_time, Config.day_length - 1.0)


# --- Feuer und Tor --------------------------------------------------------------------------------------------------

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


func _kindle() -> void:
	_drop_place()
	EmberStream.release(_hero, _hero.global_position + Vector3(0, 1.2, 0), 0, _fire.global_position - _hero.global_position, _fire, true)
	Lights.cold_flash(_fire.global_position, 9.0, AshFx.EMBER, 2.0)
	ImpactFx.sparks(get_parent(), _fire.global_position + Vector3(0, 1.0, 0), 60)
	ImpactFx.shockwave(get_parent(), _fire.global_position + Vector3(0, 0.25, 0))
	Sfx.play("pour", 2.0, 0.05)
	Sfx.play("slam", -2.0, 0.05)
	get_tree().call_group("camera", "impact", 0.7)
	create_tween().tween_property(_fire, "strength", 1.0, 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for e in get_tree().get_nodes_in_group("enemies"):   # der Schein verbrennt, was ihm bis ans Tor gefolgt ist
		if not e.is_in_group("boss"):
			e.take_damage(9999.0, null)
	road.brim = 0.0
	_to_gate()


func _to_gate() -> void:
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
		road.go_dark()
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
			_crew.append([r, at, "Fixing_Kneeling"])
	for c in _crew:
		var r: Resident = c[0]
		if not is_instance_valid(r):
			continue
		RoadFolk.stride(r, r.fig, c[1], 4.2, c[2], r.global_position + Vector3.FORWARD if c[2] == "Push" else _fire.global_position, delta)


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


## Der Rammbock-Träger hat ihren Kessel noch am Arm. Fällt er, bleibt der Kessel liegen.
func _edda() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is NightData.Breaker and not e.has_meta("kettle"):
			e.set_meta("kettle", true)
			e._fig.attach("hand_l", RoadLamp.kettle())
			e.died.connect(func(_e) -> void:
				var k := RoadLamp.kettle()
				get_parent().add_child(k)
				k.global_position = e.global_position + Vector3(0, 0.16, 0)
				k.rotation.z = 1.4)
			await get_tree().create_timer(3.5, false).timeout
			road.walkers[1].say("That kettle. That is Edda's.")


# --- Tod, Überspringen, Morgen -------------------------------------------------------------------------------------

func skip() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.is_in_group("boss"):
			e.queue_free()
	_drop_place()
	road.leave()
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
	road.leave()
	get_parent().get_node("Enemies").enabled = true
	for c in _hidden:
		c.process_mode = PROCESS_MODE_INHERIT
		c.visible = true
	var guests := []
	for i in 2:                    # die beiden, die mit ihm gingen
		guests.append(_fort._add_resident(road.walkers[i].global_position if i < road.walkers.size() else Vector3(i * 1.8 - 0.9, 0, -9.5), road.guests[i]))
	_fort.labor._assign_jobs()
	guests[0].shout("We walked behind your light.")
	_fort.pleas._cool = 8.0   # die erste Bitte des Dorfs
	var save := get_tree().get_first_node_in_group("save")
	var e: Dictionary = save.erbe()
	e["first_night"] = true
	e.erase("road")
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
		if pos == null:
			return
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
