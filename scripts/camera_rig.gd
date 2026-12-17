## Isometrische Kamera: orthografisch, schräg von oben (45° gedreht, ~35° geneigt).
## Folgt sanft dem Ziel (dem Hüter).
extends Node3D

@export var target: Node3D

const PITCH_DEG := -35.264   # klassischer Iso-Winkel
const YAW_DEG := 45.0
const DISTANCE := 160.0    # 37. Chat: weit zurück, sonst schneidet die nahe Bildebene die 100-m-Klippe ab

var camera: Camera3D


func _ready() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_update_size()
	camera.near = 1.0
	camera.far = 330.0
	camera.rotation_degrees = Vector3(PITCH_DEG, YAW_DEG, 0)
	# Kamera entlang ihrer Blickrichtung nach hinten versetzen
	camera.position = camera.transform.basis.z * DISTANCE
	add_child(camera)
	camera.current = true
	add_to_group("camera")
	if target:
		global_position = target.global_position


var _tower_k := 0.0                # 0 = normal, 1 = Hüter auf dem Turm (Kamera schaut nach draußen)


func _process(delta: float) -> void:
	var on_tower: bool = target != null and "on_tower" in target and target.on_tower != null
	_tower_k = move_toward(_tower_k, 1.0 if on_tower else 0.0, delta * 3.0)
	_update_size()
	if target:
		# auf dem Turm: Blick über die Mauer nach Norden (Turmhöhe ausgleichen)
		var goal: Vector3 = target.global_position + Vector3(0, -target.global_position.y, -7.0 * _tower_k)
		if Config.camera_follow <= 0.0:
			global_position = goal
		else:
			var w := 1.0 - exp(-Config.camera_follow * delta)
			global_position = global_position.lerp(goal, w)
	_shake_step()


# --- Wucht (60. Chat): Kamerastoß und Trefferstopp ---------------------------------------------------------------
var _trauma := 0.0                 # 0 … 1, klingt ab; Ausschlag wächst mit trauma²
var _last_ms := 0
var _stop_until := 0               # ms: bis dahin läuft das Spiel fast still (Trefferstopp)


## Treffer spürbar machen: trauma = Kamerastoß (0 … 1), stop = Trefferstopp in s. Stärke über Config.impact.
func impact(trauma: float, stop := 0.0) -> void:
	if Config.impact <= 0.0:
		return
	_trauma = minf(_trauma + trauma * Config.impact, 1.0)
	if stop <= 0.0 or get_tree().paused:
		return
	var now := Time.get_ticks_msec()
	var end := now + int(stop * 1000.0 * minf(Config.impact, 1.5))
	if now < _stop_until + 90 and not (now < _stop_until and end > _stop_until):
		return   # Abstand zwischen zwei Stopps (sonst ruckelt die Leiste); ein längerer Stopp verlängert den laufenden
	_stop_until = end
	Engine.time_scale = 0.05
	get_tree().create_timer(stop * minf(Config.impact, 1.5), true, false, true).timeout.connect(_resume)


func _resume() -> void:
	if Time.get_ticks_msec() >= _stop_until - 5:
		Engine.time_scale = 1.0


## Läuft in echter Zeit (auch während des Trefferstopps): Bild ruckt kurz und klingt ab.
func _shake_step() -> void:
	var now := Time.get_ticks_msec()
	var dt := minf((now - _last_ms) / 1000.0, 0.1)
	_last_ms = now
	if Engine.time_scale < 1.0 and now > _stop_until + 200:
		Engine.time_scale = 1.0   # Sicherung, falls der Timer in einer Pause hängen blieb
	if _trauma <= 0.0:
		return
	_trauma = maxf(_trauma - dt * 2.2, 0.0)
	var a := _trauma * _trauma * 0.45   # m
	var t := now / 1000.0
	camera.h_offset = a * sin(t * 47.0) * cos(t * 13.0)
	camera.v_offset = a * sin(t * 59.0 + 1.3)


## Hochformat: feste Breite in Metern. Querformat (z. B. PC): gleiche Zahl als Höhe.
func _update_size() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.y >= vp.x:
		camera.keep_aspect = Camera3D.KEEP_WIDTH
	else:
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = Config.camera_width + 5.0 * _tower_k   # auf dem Turm etwas weiter herauszoomen


## Wandelt eine Bildschirm-Richtung (x rechts, y unten) in eine Bodenrichtung um.
func screen_to_ground(dir: Vector2) -> Vector3:
	var right := camera.global_transform.basis.x
	var up := -camera.global_transform.basis.z   # Blickrichtung
	right.y = 0
	up.y = 0
	return (right.normalized() * dir.x - up.normalized() * dir.y)
