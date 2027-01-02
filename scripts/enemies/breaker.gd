## Brecher (18. Chat): langsam, viel Leben, trägt einen Baumstamm als Ramme. Kennt nur ein Ziel: das Tor
## (macht dort ein Vielfaches des Schadens). Lässt sich vom Helden nicht ablenken. Zählt als 3 Angreifer.
## Gegenmittel: gezielt beschießen, Fußangel/Stachelgrube, der Held.
## 22.12. (Max: „halbwegs realistisch, wie er den Rammbock trägt“): Die Ramme hängt rechts an Ketten an einem Gerüst auf seinem
## Rücken (Carry), links ein Gegengewicht. Gegen den Helden holt er sichtbar aus (roter Streifen), dann stößt er zu.
extends EnemyBase

const REACH := 3.6                 # Ende des Stoßes (m)
const HALF := 0.65                 # halbe Breite der Gefahrenzone (m)

var _carry: Carry
var _warn: Node3D                  # Streifen am Boden: Umriss der Gefahr, eine zweite Fläche füllt ihn bis zum Treffer
var _fill: MeshInstance3D
var _wind := 0.0                   # s bis zum Stoß (0 = holt nicht aus)
var _rest := 0.0                   # s Pause nach dem Stoß
var _yaw := 0.0


func _build() -> void:
	max_hp = Config.hp_breaker
	speed = Config.breaker_speed
	hit_radius = 1.0
	gate_dps = Config.gate_dps_breaker
	_gate_slot = randf_range(-1.0, 1.0)
	xp = Config.xp_breaker
	weight = Config.breaker_weight
	hunts_residents = false
	hunt_damage = 8.0   # wehrt sich nur gegen Bekehrte
	use_figure("brecher", 2.0, 1.45, {"run": "Zombie_Walk_Fwd", "attack": "ram", "hurt": ""})
	_carry = Carry.new()
	_carry.ram = add_part("ramme", Vector3.ZERO)
	for i in 4:
		_carry.chains.append(add_part("kette", Vector3.ZERO))
	_fig.skeleton.add_child(_carry)
	add_collision(0.9, 2.2)
	_warn = Node3D.new()
	_warn.top_level = true
	_warn.visible = false
	add_child(_warn)
	_strip(0.2)
	_fill = _strip(0.32)


func _strip(alpha: float) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.85, 0.06, 0.03, alpha)
	var quad := PlaneMesh.new()
	quad.size = Vector2(HALF * 2.0, 1.0)
	quad.center_offset = Vector3(0, 0, 0.5)   # wächst vom Träger weg
	var mi := add_mesh(quad, m, Vector3.ZERO, _warn)
	mi.scale.z = REACH - 0.6
	return mi


func _bar_height() -> float:
	return 3.2


func _die() -> void:
	_interrupt()
	super._die()


func _interrupt() -> void:
	_warn.visible = false
	_wind = 0.0


## Jeder Stoß (Held oder Tor) schwingt auch die Ramme.
func pose(kind: String, time := 0.0) -> void:
	super.pose(kind, time)
	if kind == "attack":
		_carry.blow(time)


## Der Held lenkt ihn nicht ab: solange das Tor steht, gilt nur das Tor.
func _in_siege_mode() -> bool:
	return siege_gate != null and is_instance_valid(siege_gate) and siege_gate.is_intact()


## Ohne Tor (eingebrochen, oder außerhalb einer Belagerung): stapft auf den Helden zu, holt aus und rammt ihn.
func _think(delta: float) -> Vector3:
	if not player_available():
		_interrupt()
		return Vector3.ZERO
	_rest -= delta
	var to_p := flat_to_player()
	var d := to_p.length()
	if _wind > 0.0:
		_wind -= delta
		model.rotation.y = lerp_angle(model.rotation.y, _yaw, 1.0 - exp(-9.0 * delta))
		_fill.scale.z = (REACH - 0.6) * (1.0 - maxf(_wind, 0.0) / Config.breaker_windup)
		if _wind <= 0.0:
			_strike()
		return Vector3.ZERO
	if _rest > 0.0:
		return Vector3.ZERO
	if d > REACH - 0.7 or shuns(player.global_position):
		return to_p.normalized() * speed
	# die Ramme hängt rechts: so drehen, dass sie (nicht der Körper) auf den Helden zeigt
	_yaw = atan2(to_p.x, to_p.z) + asin(clampf(Carry.SIDE / maxf(d, 0.1), 0.0, 0.7))
	_wind = Config.breaker_windup
	var aim := Basis(Vector3.UP, _yaw)
	_warn.global_transform = Transform3D(aim, global_position + aim * Vector3(-Carry.SIDE, 0.04, 0.6))
	_warn.visible = true
	pose("attack", _wind)
	return Vector3.ZERO


func _strike() -> void:
	_warn.visible = false
	_rest = 1.5
	Sfx.play_at("slam", global_position, -6.0)
	var p := _warn.global_transform.affine_inverse() * player.global_position
	if absf(p.x) < HALF + 0.15 and p.z > -0.6 and p.z < REACH - 0.6 and not shuns(player.global_position):
		hurt_player(Config.breaker_damage)


## Traggerüst: Die Ramme pendelt an vier Ketten unter den zwei Bügeln des Gerüsts (HANG in gegner_formen.py), die rechte Hand
## führt sie am Griff, die linke hält die Kette des Gegengewichts. Läuft nach der Animation.
class Carry extends SkeletonModifier3D:
	const SIDE := 0.67             # Ramme so weit rechts der Körpermitte (m)
	const HANG := [Vector3(-0.455, 1.70, 0.47), Vector3(-0.46, 1.56, -0.47)]   # Ruhehaltung der Figur
	const EYES := [1.25, -0.1]     # Ösen der Ramme entlang z (vorn, hinten)
	const HANDLE := Vector3(0, 0.33, 0.47)
	const LEFT := Vector3(0.70, 1.40, -0.06)
	const DROP := 0.95             # Kettenlänge (m)
	const BACK := -0.62            # so weit zieht er sie zurück …
	const FORTH := 0.95            # … und so weit stößt er sie vor (m)
	const SNAP := 0.12             # Dauer des Stoßes (s)
	var ram: MeshInstance3D
	var chains: Array[MeshInstance3D] = []
	var _s := 0.0                  # Auslenkung nach vorn (m)
	var _v := 0.0
	var _t := 0.0                  # s bis zum Treffer
	var _from := 0.0
	var _len := 1.0
	var _y := 0.0

	func blow(time: float) -> void:
		_t = maxf(time, SNAP)
		_len = _t
		_from = _s

	func _process_modification_with_delta(delta: float) -> void:
		var sk := get_skeleton()
		var k := sk.get_parent_node_3d().get_parent_node_3d().scale.x   # Figur → Meter
		if _t > 0.0:
			_t -= delta
			if _t > SNAP:
				_s = lerpf(_from, BACK, smoothstep(0.0, 1.0, (_len - _t) / maxf(_len - SNAP, 0.01)))
			else:
				_s = lerpf(BACK if _len > SNAP else _from, FORTH, pow(1.0 - maxf(_t, 0.0) / SNAP, 1.6))
			_v = 0.0
		else:   # schwingt aus
			_v += (-9.8 / DROP * _s - 2.2 * _v) * delta
			_s += _v * delta
		var chest := sk.find_bone("spine_03")
		var pose := sk.get_bone_global_pose(chest) * sk.get_bone_global_rest(chest).affine_inverse()
		var hooks := HANG.map(func(h): return pose * h * k)
		var mid: Vector3 = (hooks[0] + hooks[1]) / 2.0
		var y: float = mid.y - sqrt(DROP * DROP - _s * _s)
		_y = y if _y == 0.0 else lerpf(_y, y, 1.0 - exp(-12.0 * delta))   # träge: wippt dem Schritt hinterher
		var pitch := clampf((hooks[1].y - hooks[0].y) * 0.25, -0.12, 0.12)
		var at := Transform3D(Basis(Vector3.RIGHT, pitch), Vector3(mid.x, _y, mid.z + _s))
		at.origin -= at.basis.z * (EYES[0] + EYES[1]) / 2.0
		ram.transform = at
		for i in 4:   # Kette vom Bügel zur Öse: gedreht und auf Länge gezogen
			var a: Vector3 = hooks[i / 2]
			var b: Vector3 = at * Vector3(0.25 if i % 2 else -0.25, 0.09, EYES[i / 2])
			var up := a - b
			var x := up.normalized().cross(Vector3.BACK).normalized()
			chains[i].transform = Transform3D(Basis(x, up, x.cross(up.normalized())), a)
		_hold(sk, "_r", at * HANDLE / k, at.basis.z, Vector3(-1.0, 0.3, -0.5))
		_hold(sk, "_l", pose * LEFT, Vector3.UP, Vector3(0.8, -1.0, -0.3))

	## Faust um eine Stange bei p (Richtung axis): Hand liegt entlang ihrer z-Achse darum.
	func _hold(sk: Skeleton3D, side: String, p: Vector3, axis: Vector3, pole: Vector3) -> void:
		var hand := sk.find_bone("hand" + side)
		var from := sk.get_bone_global_pose(sk.find_bone("upperarm" + side)).origin
		var y := (p - from).slide(axis).normalized()
		Figur.reach(sk, side, p - y * 0.1, pole)
		sk.set_bone_global_pose(hand, Transform3D(Basis(y.cross(axis), y, axis), sk.get_bone_global_pose(hand).origin))
