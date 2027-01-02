## Knopf "… öffnen" (57. Chat, Wunsch Max: ersetzt „… verbessern“): vor dem Gebäude stehen (Seite zum Feuer) oder im
## Baufeld zum Gebäude schauen (56. Chat). Öffnet das Gebäude-Menü (building_panel.gd) – dort sind Arbeiter, Grenzen,
## Aufträge und ganz unten Verbessern. (Neu gebaut wird seit Etappe 4 der Mauer über das Baumenü und Baustellen.)
extends Button

@export var player: Node3D
@export var fortress: Node3D

var _target: Node3D = null
var _fire := false                 # steht am Dorffeuer – Knopf öffnet dessen Menü (Runen, Festplatz)
var _panel: Control                # das Gebäude-Menü
var _hearth: Control               # das Menü am Dorffeuer
const HearthScript := preload("res://scripts/ui/hearth_panel.gd")
const PanelScript := preload("res://scripts/ui/building_panel.gd")


func _ready() -> void:
	add_to_group("touch_blockers")
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(460, 90)
	add_theme_font_size_override("font_size", 22)
	UiStyle.dress(self, Color(1, 0.75, 0.4))
	pressed.connect(_on_pressed)
	visible = false
	_panel = PanelScript.new()
	_panel.name = "BuildingPanel"
	_panel.player = player
	_panel.fortress = fortress
	_panel.camera_rig = get_node("../../CameraRig")
	_panel.touch_controls = get_node("../TouchControls")
	add_sibling.call_deferred(_panel)
	_hearth = HearthScript.new()
	_hearth.player = player
	_hearth.fortress = fortress
	_hearth.touch_controls = _panel.touch_controls
	add_sibling.call_deferred(_hearth)


## Steht der Hüter vor dem Gebäude – oder (56. Chat, Max) in einer Wabe seines Baufelds und schaut zum Gebäude hin,
## egal von welcher Seite? Vor dem Gebäude zählt die feste Stelle work_spot_front (bei der Farm wanderte work_spot mit
## dem Feld, an dem gerade gearbeitet wird – daher flackerte der Knopf). Wer schon den Knopf sieht, darf etwas mehr
## zur Seite schauen (kein Flackern beim Drehen).
func _near(b: Node3D, shown := false) -> bool:
	var p: Vector3 = player.global_position
	if b.built and fortress.construction.hex_owner(Hex.center(p)) == b:
		var to: Vector3 = b.global_position - p
		to.y = 0.0
		if to.length() < 1.5 or player.facing.angle_to(to.normalized()) < deg_to_rad(85.0 if shown else 65.0):
			return true
	var spot: Vector3 = b.staff.work_spot_front() if b.built else b.global_position
	return Vector2(spot.x - p.x, spot.z - p.z).length() < (2.6 if shown else 2.2)


## Wichtig: Sichtbarkeit nur ändern, wenn nötig – sonst geht ein Fingertipp verloren.
func _process(_delta: float) -> void:
	var prev := _target
	_target = null
	if player.is_alive() and not get_tree().paused:
		if prev and is_instance_valid(prev) and prev.built and _near(prev, true):
			_target = prev   # bleibt, solange man dort steht
		else:
			for b in get_tree().get_nodes_in_group("buildings"):
				if b.built and b.kind != "gatework" and _near(b):
					_target = b
					break
	_fire = _target == null and player.is_alive() and not get_tree().paused \
			and (fortress.hearth.open or Unmaking.it.known() or fortress.growth.kind_unlocked("festground") and not fortress._has_built("festground")) \
			and Vector2(fortress.FIRE_POS.x - player.global_position.x, fortress.FIRE_POS.z - player.global_position.z).length() < 3.0
	var show := _target != null or _fire
	if _fire:
		var asleep: bool = fortress.hearth.lacking() > 0
		text = "Open the hearth%s%s" % [UiStyle.key_hint("E"), "\nthe dark gives back what it took" if Unmaking.it.owed > 0 else "\nits runes need ash to awaken" if asleep else ""]
	elif _target:
		var state := ""
		if _target.has_site_work():
			state = "being upgraded"
		elif _target.resting:
			state = "resting – " + _target.rest_reason()
		elif _target.can_improve() and fortress.construction.can_build(_target):
			state = "can be upgraded"
		text = "Open %s%s%s" % [_target.display_name(), UiStyle.key_hint("E"), "\n" + state if state != "" else ""]
	if show:
		var vp := get_viewport_rect().size
		size = custom_minimum_size
		position = Vector2((vp.x - size.x) / 2.0, UiStyle.bottom(vp) - 580.0)
	if visible != show:
		visible = show


func _on_pressed() -> void:
	if _fire:
		_hearth.open()
	elif _target:
		_panel.open(_target)
