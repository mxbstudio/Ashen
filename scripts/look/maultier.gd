## Das blinde Maultier (26.12.): Figur aus tools/figur/maultier_formen.py mit eigenem Vierbeiner-Skelett. Alle Bewegungen
## entstehen hier: Schritt und Trab nach zurückgelegtem Weg (Hufe rutschen nicht), Atmen, Ohrenspiel, Lauschen, Sterben.
class_name Maultier
extends Node3D

const DIR := "res://assets/look/maultier/"
const LEGS := ["h_l", "f_l", "h_r", "f_r"]
const WALK := [0.0, 0.25, 0.5, 0.75]      # Fußfolge im Schritt (Viertakt), im Trab laufen die Diagonalen zusammen
const TROT := [0.0, 0.5, 0.5, 1.0]

var skeleton := Skeleton3D.new()
var mats: Array[StandardMaterial3D] = []  # Fell, Packzeug, Haar
var fallen := 0.0                         # 0 = steht, 1 = liegt tot
var _rest := {}                           # Knochen → Gelenk in Ruhe
var _id := {}
var _par := {}
var _loads := {}
var _phase := 0.0
var _speed := 0.0
var _t := randf() * 10.0
var _listen := 0.0                        # 0–1: wie aufmerksam
var _yaw := 0.0                           # wohin die Ohren zeigen (rad, 0 = vorn, + = links)
var _flick := Vector2.ZERO                # Zucken je Ohr
var _next_flick := 1.0
var _swing := Vector2.ZERO                # Glocke und Laterne pendeln (x längs, y quer)
var _swing_v := Vector2.ZERO
var _turn := 0.0
var _last_rot := 0.0


func _init() -> void:
	var body: ArrayMesh = load(DIR + "maultier.res")
	for b: Array in body.get_meta("knochen"):
		var i := skeleton.add_bone(b[0])
		_id[b[0]] = i
		_rest[b[0]] = b[2]
		_par[b[0]] = skeleton.get_bone_name(b[1]) if b[1] >= 0 else ""
		skeleton.set_bone_parent(i, b[1])
		skeleton.set_bone_rest(i, Transform3D(Basis(), b[2] - (_rest[_par[b[0]]] if b[1] >= 0 else Vector3.ZERO)))
	skeleton.reset_bone_poses()
	add_child(skeleton)
	mats = [Figur.baked("maultier/maultier"), Figur.baked("maultier/packzeug"), StandardMaterial3D.new()]
	mats[1].emission_energy_multiplier = 1.4
	var hair := mats[2]
	hair.albedo_texture = load(DIR + "haar.png")
	hair.albedo_color = Color(1.9, 1.9, 1.9)
	hair.vertex_color_use_as_albedo = true
	hair.vertex_color_is_srgb = true
	hair.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	hair.alpha_scissor_threshold = 0.35
	hair.cull_mode = BaseMaterial3D.CULL_DISABLED
	hair.roughness = 0.8
	for i in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = [body, load(DIR + "packzeug.res"), load(DIR + "haar.res")][i]
		mi.skin = load(DIR + "skin.res")
		mi.material_override = mats[i]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if i == 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		skeleton.add_child(mi)
		mi.skeleton = NodePath("..")
	var hook := BoneAttachment3D.new()
	hook.bone_name = "chest"
	skeleton.add_child(hook)
	for k in ["last_holz", "last_sack"]:
		var mi := MeshInstance3D.new()
		mi.mesh = load(DIR + k + ".res")
		mi.material_override = Figur.baked("maultier/" + k)
		mi.position = -_rest["chest"]
		mi.visible = false
		hook.add_child(mi)
		_loads[k] = mi


## Was es trägt: Holz auf dem Bock, alles andere in den Körben.
func show_load(wood: bool, sacks: bool) -> void:
	_loads["last_holz"].visible = wood
	_loads["last_sack"].visible = sacks


## Jedes Bild. speed in m/s; heard = Punkt in der Welt, aus dem es etwas hört (Vector3.INF = nichts).
func update(delta: float, speed: float, heard := Vector3.INF) -> void:
	_t += delta
	_speed = lerpf(_speed, speed, 1.0 - exp(-8.0 * delta))
	var trot := smoothstep(1.8, 3.2, _speed)
	var stride := lerpf(0.9, 1.25, clampf(_speed / 1.8, 0.0, 1.0)) if _speed < 1.8 else lerpf(1.25, 2.5, clampf((_speed - 1.8) / 4.0, 0.0, 1.0))
	_phase = fposmod(_phase + _speed * delta / stride, 1.0)
	var alert := heard != Vector3.INF
	_listen = move_toward(_listen, 1.0 if alert else 0.0, delta * (4.0 if alert else 0.8))
	if alert:
		var to := global_transform.affine_inverse() * heard
		_yaw = lerp_angle(_yaw, atan2(to.x, to.z), 1.0 - exp(-7.0 * delta))
	_next_flick -= delta
	if _next_flick < 0.0:
		_next_flick = randf_range(0.6, 3.5)
		_flick = Vector2(randf_range(-0.7, 0.7), randf_range(-0.7, 0.7)) * (1.0 - _listen)
	_flick *= exp(-3.5 * delta)
	var turn := wrapf(global_rotation.y - _last_rot, -PI, PI) / maxf(delta, 0.001)
	_last_rot = global_rotation.y
	_turn = lerpf(_turn, clampf(turn * 0.14, -0.35, 0.35), 1.0 - exp(-6.0 * delta))
	var go := clampf(_speed / 0.5, 0.0, 1.0)
	_pose(trot, stride, go)
	# Glocke und Laterne: gedämpftes Pendel, vom Schritt angestoßen; beim Lauschen schlägt es die Glocke selbst an
	var push := Vector2(sin(_phase * TAU * 2.0) * 9.0 * go * (1.0 + trot), sin(_phase * TAU) * 7.0 * go + turn * 1.5)
	push += Vector2(26.0 * sin(_t * 10.5), 8.0 * sin(_t * 7.0)) * _listen * (1.0 - go)
	_swing_v += (push - _swing * 90.0 - _swing_v * 5.0) * delta
	_swing += _swing_v * delta
	_bend("bell", Vector3(_swing.x, 0, _swing.y) * 1.6)
	_bend("lamp", Vector3(_swing.x, 0, _swing.y))


func _pose(trot: float, stride: float, go: float) -> void:
	var life := 1.0 - smoothstep(0.55, 0.9, fallen)
	var sink := smoothstep(0.0, 0.5, fallen)
	var roll := smoothstep(0.35, 1.0, fallen)
	roll *= roll
	var br := sin(_t * 1.7) * life
	var bob := lerpf(cos(_phase * TAU * 2.0) * 0.012, cos(_phase * TAU * 2.0 + 0.6) * 0.035, trot) * go
	var sway := sin(_phase * TAU) * go * (1.0 - trot)
	var ease := sin(_t * 0.35) * (1.0 - go)          # verlagert im Stehen das Gewicht
	# Becken trägt alles; beim Sterben sacken erst die Beine weg, dann kippt es auf die Seite
	var y: float = _rest["pelvis"].y + bob + br * 0.002 - sink * 0.42 - roll * 0.32
	skeleton.set_bone_pose_position(_id["pelvis"], Vector3(sway * 0.018 + ease * 0.012 + roll * 0.35, y, _rest["pelvis"].z))
	_bend("pelvis", Vector3(sink * (1.0 - roll) * 0.16 + sin(_phase * TAU * 2.0 + 1.0) * 0.015 * go, sway * 0.03, sway * 0.03 + ease * 0.02 - roll * 1.36))
	_bend("chest", Vector3(-sin(_phase * TAU * 2.0 + 1.6) * 0.018 * go, _turn * 0.5 - sway * 0.04, -sway * 0.035))
	# Kopf: nickt im Schritt mit, hängt im Stehen, hebt sich zum Lauschen und dreht sich zum Geräusch
	var nod := sin(_phase * TAU * 2.0 + 0.4) * lerpf(0.055, 0.02, trot) * go
	var droop := 0.24 * (1.0 - go) * (1.0 - _listen) + br * 0.012 + sin(_t * 0.23) * 0.05 * (1.0 - go) * (1.0 - _listen)
	var up := -0.16 * _listen - 0.10 * trot * go
	var look := clampf(_yaw, -1.5, 1.5) * _listen * 0.30 + _turn * 0.5
	var limp := smoothstep(0.3, 1.0, fallen)
	_bend("neck1", Vector3((nod + droop + up) * (1.0 - limp) + limp * 0.35, look, 0))
	_bend("neck2", Vector3((nod * 0.6 + droop * 0.7 + up) * (1.0 - limp) + limp * 0.25, look, 0))
	_bend("head", Vector3((-nod - droop * 0.9 - up * 0.9) * (1.0 - limp), look * 1.1, sin(_t * 0.31) * 0.03 * life))
	for s in ["_l", "_r"]:
		var k := 1.0 if s == "_l" else -1.0
		var fl: float = _flick.x if s == "_l" else _flick.y
		var rest_yaw := k * (0.35 + 0.25 * go) + fl
		var hear := clampf(wrapf(_yaw - look * 3.1, -PI, PI), -2.4, 2.4) - k * 0.25
		var back := -0.30 * go - 0.55 * trot * go - 0.35 * (1.0 - go) * (1.0 - _listen) - limp * 0.6
		var lean := k * (-0.10 - 0.30 * (1.0 - _listen) * (1.0 - trot * go) * life) - fl * 0.25
		var e := Basis.from_euler(Vector3(lerpf(back, 0.18, _listen), 0, lean)) * Basis(Vector3(k * 0.17, 0.98, -0.05).normalized(), lerpf(rest_yaw, hear, _listen))
		skeleton.set_bone_pose_rotation(_id["ear" + s], e.get_rotation_quaternion())
	var tail := (sin(_t * 1.3) * 0.12 + maxf(0.0, sin(_t * 0.7)) * sin(_t * 5.0) * 0.25) * life + sway * 0.12
	for i in 3:
		_bend("tail%d" % (i + 1), Vector3(0.10 * trot * go * (3 - i), 0, tail * (0.6 + i * 0.4) + roll * 0.3))
	var duty := lerpf(0.64, 0.40, trot)
	for i in 4:
		_leg(LEGS[i], fposmod(_phase + lerpf(WALK[i], TROT[i], trot), 1.0), stride * duty * 0.5 * go, duty, lerpf(0.09, 0.17, trot) * go, roll)


## Ein Bein: Huf nach Gangphase auf die Bahn setzen, Schulter/Hüfte schwingt vor, Knie bzw. Sprunggelenk beugt sich dazu.
func _leg(leg: String, ph: float, half: float, duty: float, lift: float, limp: float) -> void:
	var front := leg[0] == "f"
	var n := func(k: String) -> String: return leg[0] + k + leg.substr(1)
	var up: String = n.call("a")
	var body := skeleton.get_bone_global_pose(_id[_par[up]])
	var a: Vector3 = _rest[n.call("a")]
	var b: Vector3 = _rest[n.call("b")]
	var c: Vector3 = _rest[n.call("c")]
	var d: Vector3 = _rest[n.call("d")]
	var hoof := Vector3(d.x, 0.03, 0.385 if front else -0.575)
	var z: float
	var h := 0.0
	var toe: float                         # Fessel: + = Hufspitze nach hinten geklappt
	if ph < duty:
		var q := ph / duty
		z = lerpf(half, -half, q)
		toe = smoothstep(0.75, 1.0, q) * 0.55 - (1.0 - smoothstep(0.0, 0.2, q)) * 0.12
		h = smoothstep(0.8, 1.0, q) * 0.02
	else:
		var q := (ph - duty) / (1.0 - duty)
		z = lerpf(-half, half, smoothstep(0.0, 1.0, q))
		h = sin(q * PI) * lift + (1.0 - q) * 0.02
		toe = lerpf(0.55, -0.12, smoothstep(0.35, 1.0, q)) + sin(q * PI) * 0.7
	toe *= clampf(half / 0.25, 0.0, 1.0)
	# in den Raum des Rumpfs gerechnet: so kippen die Beine mit, wenn er fällt
	var inv := body.affine_inverse()
	var joint: Vector3 = _rest[_par[up]]
	var home := d - joint
	var fet := hoof + Vector3(0, h, z) - (hoof - d).rotated(Vector3.RIGHT, toe)
	var fl := (inv * fet).lerp(home + Vector3(0, 0.16, -0.16 if front else 0.22), limp)
	var swing := clampf((home.z - fl.z) * (0.55 if front else 0.75), -0.45, 0.45) + maxf(0.0, fl.y - home.y) * (0.66 if front else -0.9)
	var e := a - joint + (b - a).rotated(Vector3.RIGHT, swing)
	var l1 := Vector2(c.z - b.z, c.y - b.y).length()
	var l2 := Vector2(d.z - c.z, d.y - c.y).length()
	var to := Vector2(fl.z - e.z, fl.y - e.y)
	var reach := clampf(to.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.9995)
	var bend := acos(clampf((l1 * l1 + reach * reach - l2 * l2) / (2.0 * l1 * reach), -1.0, 1.0)) * (1.0 if front else -1.0)
	var u := to.normalized().rotated(bend)      # Ebene (z, y): + dreht vorn nach oben
	var knee := Vector2(e.z, e.y) + u * l1
	var v := (Vector2(e.z, e.y) + to.normalized() * reach - knee).normalized()
	var r1 := _angle(Vector2(c.z - b.z, c.y - b.y), u)
	var r2 := _angle(Vector2(d.z - c.z, d.y - c.y), v)
	var r3: float = toe * (1.0 - limp) - body.basis.get_euler().x * (1.0 - limp) + limp * 0.7
	_bend(up, Vector3(swing, 0, 0))
	_bend(n.call("b"), Vector3(r1 - swing, 0, 0))
	_bend(n.call("c"), Vector3(r2 - r1, 0, 0))
	_bend(n.call("d"), Vector3(r3 - r2, 0, 0))


## Drehung um die Querachse, die in der Ebene (z, y) von a nach b führt.
static func _angle(a: Vector2, b: Vector2) -> float:
	return -a.angle_to(b)


func _bend(bone: String, euler: Vector3) -> void:
	skeleton.set_bone_pose_rotation(_id[bone], Quaternion.from_euler(euler))
