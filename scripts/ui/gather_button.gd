## Knopf „Holz hacken“ / „Nahrung sammeln“ / „Stein abbauen“ / „Mitbauen“ an Baustellen (55. Chat) (Wunsch Max, 17. Chat): Sammeln nur noch auf Knopfdruck,
## nicht mehr automatisch beim Stehenbleiben (das unterbrach ständig den Angriff). Während er sammelt: „Aufhören“.
## Taste C. Der Knopf sucht sich einen freien Platz über den anderen Kontext-Knöpfen (Turm, Reise, Tor, Bauen).
extends Button

@export var player: Node3D

const ROWS := [580.0, 680.0, 780.0, 880.0]   # Abstand vom unteren Rand, wie die anderen Kontext-Knöpfe
const NAMES := {"drop": "Unload materials", "build": "Help build", "wood": "Chop wood", "food": "Gather food", "stone": "Mine stone"}

var _check_t := 0.0
var _kind := ""
var _big := false                  # an einer Stelle (Glas, Treppe …): großer, glühender Knopf
var _t := 0.0
var _porters: Button               # 18.12. (Max): „Porters 0–3“ rechts daneben – freie Bewohner folgen dem Helden


func _ready() -> void:
	add_to_group("touch_blockers")
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(360, 80)
	add_theme_font_size_override("font_size", 24)
	UiStyle.dress(self, Color(0.7, 0.95, 0.6))
	pressed.connect(_on_pressed)
	visible = false
	_porters = Button.new()
	_porters.focus_mode = Control.FOCUS_NONE
	_porters.custom_minimum_size = Vector2(220, 80)
	_porters.add_theme_font_size_override("font_size", 20)
	UiStyle.dress(_porters, Color(0.7, 0.95, 0.6))
	_porters.pressed.connect(_cycle_porters)
	_porters.visible = false
	_porters.add_to_group("touch_blockers")
	get_parent().add_child.call_deferred(_porters)


## Wichtig: Sichtbarkeit nur ändern, wenn nötig – sonst geht ein Fingertipp verloren.
func _process(delta: float) -> void:
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.15                # die Suche nach Bäumen/Felsen nicht in jedem Bild
		_kind = player.gather_kind() if player.is_alive() else ""
	var show: bool = _kind != "" and not get_tree().paused
	var big: bool = _kind == "ort" and player.at_ort() and not player.gather_on
	if _big != big:
		_big = big
		custom_minimum_size = Vector2(460, 104) if big else Vector2(360, 80)
		add_theme_font_size_override("font_size", 32 if big else 24)
		UiStyle.dress(self, Color(0.7, 0.95, 0.6), false, big)
	_t += delta
	self_modulate = Color.WHITE * (1.12 + 0.18 * sin(_t * 4.0)) if big else Color.WHITE
	if show:
		text = ("Stop" if player.gather_on else player.ort_label() if _kind == "ort" else "Take the dead" if _kind == "wood" and Run.treeless() else NAMES.get(_kind, "Gather")) + UiStyle.key_hint("C")
		var vp := get_viewport_rect().size
		size = custom_minimum_size
		# Mittig – am schmalen Handy so weit links, dass „Porters“ daneben noch ganz ins Bild passt
		var pair := size.x + (0.0 if _alone() else 12.0 + _porters.custom_minimum_size.x)
		position = Vector2(minf((vp.x - size.x) / 2.0, vp.x - pair - 16.0), UiStyle.bottom(vp) - _free_row(vp) + 80.0 - size.y)
	if visible != show:
		visible = show
	_porter_button(show)


func _fort() -> Node3D:
	return get_tree().get_first_node_in_group("fortress")


## Kein Träger folgt ihm in die Gruft oder durch die erste Nacht.
func _alone() -> bool:
	return Lights.below or FirstNight.on()


## Neben dem Sammel-Knopf – oder allein an seinem Platz, solange Träger unterwegs sind.
func _porter_button(gather_shown: bool) -> void:
	var f := _fort()
	var want: int = f.transport.porters_wanted if f else 0
	var show: bool = (gather_shown or want > 0) and not _alone() and player.is_alive() and not get_tree().paused
	if show:
		var on: int = f.transport.porters_on()
		_porters.text = "Porters %d/%d%s" % [on, want, UiStyle.key_hint("G")] \
				+ ("\nno free residents" if on < want and f.labor.free_count() == 0 else "")
		var vp := get_viewport_rect().size
		_porters.size = _porters.custom_minimum_size
		_porters.position = position + Vector2(size.x + 12, 0) if gather_shown \
				else Vector2((vp.x - _porters.size.x) / 2.0, UiStyle.bottom(vp) - _free_row(vp))
	if _porters.visible != show:
		_porters.visible = show


func _cycle_porters() -> void:
	var f := _fort()
	f.transport.porters_wanted = (f.transport.porters_wanted + 1) % (Config.porters_max + 1)
	Sfx.play("pickup")


## Erste Zeile, auf der kein anderer Knopf steht.
func _free_row(vp: Vector2) -> float:
	for r in ROWS:
		var taken := false
		for c in get_parent().get_children():
			if c != self and c != _porters and c is Button and c.visible and absf(c.position.y - (UiStyle.bottom(vp) - r)) < 40.0 \
					and absf(c.position.x + c.size.x / 2.0 - vp.x / 2.0) < 200.0:
				taken = true
				break
		if not taken:
			return r
	return ROWS[0]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("gather") and visible:
		_on_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("porters") and _porters.visible:
		_cycle_porters()
		get_viewport().set_input_as_handled()


func _on_pressed() -> void:
	player.toggle_gather()
	_check_t = 0.0
