## Große Momente (31.12., Max): Boss, Fall des Tors, erster Sonnenstrahl. Zwei bis drei Sekunden Blick, Licht und Klang.
## Nichts hält die Zeit an und der Held bleibt lenkbar; Blick und Schutz laufen über Uhren, die von selbst ablaufen.
class_name Moments
extends Node

const BOSS_HIT := 1.9     # s bis zum Schlag in stingboss
const GATE_HOLD := 1.6    # s, die die Horde vor der Bresche stockt
const GATE_HIT := 3.4     # s bis zum zweiten Schlag in stinggate: da setzt der Sturm ein
const DAWN_TIME := 6.0

static var safe := 0.0    # s, die der Held noch unverwundbar ist
static var veil := 0.0    # 0 Oberfläche da … 1 ausgeblendet
static var dawn := 0.0    # erster Sonnenstrahl: 0 = aus, bis 1 zieht das Licht übers Lager, 1 = Tag bis zur Dämmerung

var ui: CanvasLayer       # blendet aus, solange der Blick frei sein soll
var _veil_t := 0.0
var fortress: Node3D
var player: Node3D
var _held := false        # die letzte Belagerung wurde gehalten: der Morgen gehört dem Lager


func _ready() -> void:
	add_to_group("moments")
	process_mode = PROCESS_MODE_ALWAYS
	safe = 0.0
	veil = 0.0
	dawn = 0.0


func _process(delta: float) -> void:
	_veil_t = 0.0 if get_tree().paused else _veil_t - delta   # ein Menü (Stufenaufstieg) holt die Oberfläche sofort zurück
	var v := move_toward(veil, 1.0 if _veil_t > 0.0 else 0.0, delta * 4.0)
	if v != veil:
		veil = v
		for c in ui.get_children():
			if c.is_in_group("hud"):
				c.self_modulate.a = 1.0 - v   # die Namenstafel (Kind) bleibt stehen
			elif c is CanvasItem:
				c.modulate.a = 1.0 - v
	if get_tree().paused:
		return
	safe -= delta
	if _held and fortress.phase() == "work":
		_held = false
		sunrise()
	if dawn > 0.0:
		dawn = minf(dawn + delta / DAWN_TIME, 1.0)
		if fortress.phase() == "free":
			dawn = 0.0


## Stille, zwei schwere Schritte, dann Brüllen, Druckwelle und Name auf denselben Schlag.
func boss(b: Node3D, rank: String) -> void:
	safe = BOSS_HIT + 1.2
	_veil_t = BOSS_HIT + 0.9
	Sfx.hush(BOSS_HIT + 0.4, 1.0)
	Sfx.play("stingboss", 0.0, 0.0)
	b.root((BOSS_HIT - 0.2) * 3.0)   # Bosse halten nur ein Drittel der Zeit
	get_tree().call_group("hud", "boss_intro", b.boss_name, rank)
	get_tree().call_group("camera", "look", b.global_position, BOSS_HIT + 0.6, 0.78, 0.2)
	b.siege_marked = true   # ab jetzt auch im Dunkeln zu sehen
	_glow(b, 10.0, BOSS_HIT, 3.0)   # seine Glut bricht auf und reißt ihn aus der Nacht
	var tw := b.create_tween()   # hängt am Boss: stirbt er vorher, fällt der Rest weg
	for t in [0.55, 0.65]:
		tw.tween_interval(t)
		tw.tween_callback(func() -> void:
			ImpactFx.dust(get_parent(), b.global_position, Vector3.UP)
			get_tree().call_group("camera", "impact", 0.45))
	tw.tween_interval(BOSS_HIT - 1.2)
	tw.tween_callback(func() -> void:
		Sfx.play("roar", 2.0, 0.0)
		AshFx.wave(get_parent(), b.global_position, 9.0)
		get_tree().call_group("camera", "impact", 1.0))


## Das Tor birst, alles verstummt, dann bricht der Sturm los.
func gate_falls(gate: Node3D) -> void:
	Sfx.hush(GATE_HIT, 1.0)
	Sfx.play("stinggate", 0.0, 0.0)
	var at := gate.global_position
	_veil_t = 3.0
	ImpactFx.gate_burst(get_parent(), at)
	var mark := Node3D.new()
	get_parent().add_child(mark)
	mark.global_position = at + Vector3(0, 0, -0.6)
	_glow(mark, 8.0, 0.12, GATE_HIT)
	get_tree().create_timer(GATE_HIT + 3.0).timeout.connect(mark.queue_free)
	get_tree().call_group("camera", "impact", 1.0)
	if player.is_alive() and player.global_position.distance_to(at) < 30.0:
		safe = GATE_HOLD
		get_tree().call_group("camera", "look", at + Vector3(0, 0, -1.0), 3.0, 1.0, 0.2)


## Schein an einem Ort (nur Bild): wächst in `rise` s auf r Meter, bleibt `hold` s und verlischt.
func _glow(at: Node3D, r: float, rise: float, hold: float) -> void:
	at.set_meta("glow_r", 0.1)
	Lights.glows.append(at)
	var tw := at.create_tween()
	tw.tween_method(func(x: float) -> void: at.set_meta("glow_r", x), 0.1, r, rise).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tw.tween_interval(hold)
	tw.tween_method(func(x: float) -> void: at.set_meta("glow_r", x), r, 0.1, 1.0)
	tw.tween_callback(func() -> void: Lights.glows.erase(at))


func night_over(held: bool, _final: bool) -> void:
	_held = held


## Nach einer gehaltenen Nacht streift das erste Licht übers Lager.
func sunrise() -> void:
	dawn = 0.001
	_veil_t = DAWN_TIME - 1.0
	Sfx.hush(DAWN_TIME, 0.0)
	Sfx.play("stingdawn", 0.0, 0.0)
	get_tree().call_group("camera", "look", player.global_position, DAWN_TIME - 1.5, 0.0, -0.3)
