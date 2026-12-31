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




func _process(delta: float) -> void:
	_update_size()
	if target:
		# auf dem Turm: Blick über die Mauer nach Norden (Turmhöhe ausgleichen)
		var goal: Vector3 = target.global_position - Vector3(0, target.global_position.y, 0)
		if _look > 0.0:   # großer Moment (moments.gd): der Blick gleitet ein Stück hinüber, der Held bleibt im Bild
			goal = goal.lerp(_look_at, smoothstep(0.0, 1.0, _look) * _look_share)
		if Config.camera_follow <= 0.0 or global_position.distance_to(goal) > 30.0:   # Heimweg, Wiederkehr: Schnitt
			global_position = goal
		else:
			var w := 1.0 - exp(-Config.camera_follow * delta)
			global_position = global_position.lerp(goal, w)
	_look = move_toward(_look, 1.0 if _look_t > 0.0 else 0.0, delta * 1.6)
	_look_t -= delta
	_shake_step(delta)


var _look := 0.0                   # 0 beim Helden … 1 ganz beim Moment
var _look_t := 0.0                 # s, die der Blick noch bleibt – läuft immer ab, kann also nicht hängen bleiben
var _look_at := Vector3.ZERO
var _look_share := 0.5
var _look_zoom := 0.0


## Großer Moment: für t Sekunden zum Ort at schauen (share = wie weit, zoom > 0 näher, < 0 weiter weg).
func look(at: Vector3, t: float, share := 0.5, zoom := 0.0) -> void:
	_look_at = Vector3(at.x, 0.0, at.z)
	_look_t = t
	_look_share = share
	_look_zoom = zoom


# --- Wucht (60. Chat): Kamerastoß. Trefferstopp (Zeitlupe) 17.12. ganz gestrichen (Max: blieb hängen) ------------
var _trauma := 0.0                 # 0 … 1, klingt ab; Ausschlag wächst mit trauma²


## Treffer spürbar machen: trauma = Kamerastoß (0 … 1). Stärke über Config.impact.
func impact(trauma: float) -> void:
	if Config.impact <= 0.0:
		return
	_trauma = minf(_trauma + trauma * Config.impact, 1.0)


var _kick := 0.0
var lean := 0.0                    # Combo (skills/combo.gd): 1 = Bild rückt heran, < 0 wirft es zurück


## Dash (18.12., Video „FOV-Kick“): Bild zoomt kurz ein Stück heraus und federt zurück.
func kick() -> void:
	if Config.impact > 0.0:
		_kick = 1.0


## Bild ruckt kurz und klingt ab.
func _shake_step(dt: float) -> void:
	if _trauma <= 0.0:
		return
	_trauma = maxf(_trauma - dt * 2.2, 0.0)
	var a := _trauma * _trauma * 0.45   # m
	var t := Time.get_ticks_msec() / 1000.0
	camera.h_offset = a * sin(t * 47.0) * cos(t * 13.0)
	camera.v_offset = a * sin(t * 59.0 + 1.3)


## Hochformat: feste Breite in Metern. Querformat (z. B. PC): gleiche Zahl als Höhe.
func _update_size() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.y >= vp.x:
		camera.keep_aspect = Camera3D.KEEP_WIDTH
	else:
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_kick = maxf(_kick - get_process_delta_time() * 4.0, 0.0)
	camera.size = Config.camera_width * (1.0 + 0.05 * _kick * _kick) * (1.0 - 0.07 * lean) \
			* (1.0 - _look_zoom * smoothstep(0.0, 1.0, _look))   # Dash: kurz heraus


## Wandelt eine Bildschirm-Richtung (x rechts, y unten) in eine Bodenrichtung um.
func screen_to_ground(dir: Vector2) -> Vector3:
	var right := camera.global_transform.basis.x
	var up := -camera.global_transform.basis.z   # Blickrichtung
	right.y = 0
	up.y = 0
	return (right.normalized() * dir.x - up.normalized() * dir.y)
