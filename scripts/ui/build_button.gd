## Knopf "… verbessern": vor dem Gebäude stehen (Seite zum Feuer) oder im Baufeld zum Gebäude schauen (56. Chat).
## (Neu gebaut wird seit Etappe 4 der Mauer über das Baumenü und Baustellen, siehe build_panel.gd.)
## Nach dem Drücken verschwindet der Knopf, bis der Hüter einmal weggeht –
## so wird nicht aus Versehen doppelt getippt.
extends Button

@export var player: Node3D
@export var fortress: Node3D

var _target: Node3D = null
var _locked: Node3D = null         # gerade benutzt: erst wieder zeigen, wenn der Hüter weggeht


func _ready() -> void:
	add_to_group("touch_blockers")
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(460, 90)
	add_theme_font_size_override("font_size", 22)
	add_theme_stylebox_override("normal", UiStyle.box(Color(0.9, 0.6, 0.25, 0.4), Color(1, 0.75, 0.4)))
	add_theme_stylebox_override("pressed", UiStyle.box(Color(0.9, 0.6, 0.25, 0.8), Color.WHITE, 3))
	add_theme_stylebox_override("hover", UiStyle.box(Color(0.9, 0.6, 0.25, 0.5), Color(1, 0.75, 0.4), 2, "hover"))
	add_theme_stylebox_override("disabled", UiStyle.box(Color(0.3, 0.3, 0.3, 0.5), Color(0.6, 0.6, 0.6)))
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	pressed.connect(_on_pressed)
	visible = false


## Steht der Hüter vor dem Gebäude – oder (56. Chat, Max) in einer Wabe seines Baufelds und schaut zum Gebäude hin,
## egal von welcher Seite? Vor dem Gebäude zählt die feste Stelle work_spot_front (bei der Farm wanderte work_spot mit
## dem Feld, an dem gerade gearbeitet wird – daher flackerte der Knopf). Wer schon den Knopf sieht, darf etwas mehr
## zur Seite schauen (kein Flackern beim Drehen).
func _near(b: Node3D, shown := false) -> bool:
	var p: Vector3 = player.global_position
	if b.built and fortress.hex_owner(Hex.center(p)) == b:
		var to: Vector3 = b.global_position - p
		to.y = 0.0
		if to.length() < 1.5 or player.facing.angle_to(to.normalized()) < deg_to_rad(85.0 if shown else 65.0):
			return true
	var spot: Vector3 = b.work_spot_front() if b.built else b.global_position
	return Vector2(spot.x - p.x, spot.z - p.z).length() < (2.6 if shown else 2.2)


## Wichtig: Sichtbarkeit nur ändern, wenn nötig – sonst geht ein Fingertipp verloren.
func _process(_delta: float) -> void:
	var prev := _target
	_target = null
	if _locked and not _near(_locked, true):
		_locked = null
	if player.is_alive() and not get_tree().paused:
		if prev and is_instance_valid(prev) and prev.built and prev.can_improve() and prev != _locked and _near(prev, true):
			_target = prev   # bleibt, solange man dort steht
		else:
			for b in get_tree().get_nodes_in_group("buildings"):
				if b.built and b.can_improve() and b != _locked and _near(b):
					_target = b
					break
	var show := _target != null
	if _target:
		var ok: bool = fortress.can_build(_target)
		disabled = not ok
		var c: int = fortress.improve_wood(_target)
		var why: String = fortress.improve_blocker(_target)
		var no_text: String = why if why != "" else "Nicht genug Holz – %d bleiben fürs Feuer" % Config.fire_wood_reserve
		if not _target.built:
			text = "%s bauen (%d Holz)\n%s" % [_target.display_name(), c, _target.description(1) if ok else no_text]
		else:
			var nl: int = _target.level + 1
			var goal := "Stufe %d" % nl
			if _target.kind == "kitchen":
				goal = "Wirtshaus" if nl == 2 else "Wirtshaus Stufe %d" % (nl - 1)
			if _target.kind == "workshop":
				goal = "Schmiede" if nl == 2 else "Schmiede Stufe %d" % (nl - 1)
			if _target.kind == "bakery" and nl == 2:
				goal = "Mühle"
			if _target.kind == "house":
				goal = "%d Häuser%s" % [_target.house_count(nl), " in Fachwerk" if nl >= Config.house_fine_level else ""]
			var ctext: String = fortress.improve_cost_text(_target)
			text = "%s verbessern → %s (%s)\n%s" % [_target.display_name(), goal, ctext,
					_target.description(nl) + _target.role_unlock_text(nl) if ok else no_text]
		text += UiStyle.key_hint("E")
		var vp := get_viewport_rect().size
		size = custom_minimum_size
		position = Vector2((vp.x - size.x) / 2.0, vp.y - 580.0)
	if visible != show:
		visible = show


func _on_pressed() -> void:
	if _target == null:
		return
	var b := _target
	var was_built: bool = b.built
	fortress.build(b)
	_locked = b
	if b.built and not was_built:
		# Hüter vor das neue Gebäude stellen (nicht darin einsperren)
		player.global_position = b.work_spot() + (b.work_spot() - b.global_position).normalized() * 0.8
