## Axthiebe aus Code (23.12., Max: „Details sind mir wichtig“): beidhändig, die Schneide trifft wirklich. Zwei Bewegungen,
## einmal aus wenigen Schlüsselposen auf das Skelett der Puppe gerechnet und von allen Figuren geteilt:
## "Hieb_Seite" = seitlich in den stehenden Stamm, "Hieb_Boden" = von oben ins liegende Holz.
## Figurraum: +Z vorn, +X links, Meter. Die Beine stehen wie in TreeChopping (Ausfallschritt).
class_name Axthieb
extends RefCounted

const LENGTH := 1.1        # s je Hieb
const HIT := 0.5           # s – die Schneide schlägt ein (Figur.tool_hit)
const REACH := 1.05        # m – so weit vor der Figur trifft sie
const GRIP := 0.3          # m – die linke Hand greift so weit hinter der rechten
## Pose: [Zeit, rechte Hand, Stiel (zum Kopf), Schneide, Rumpf drehen (+ = nach links), Rumpf beugen (Grad)]
const POSES := {
	"Hieb_Seite": [
		[0.0, Vector3(-0.42, 1.2, 0.02), Vector3(-0.55, 0.62, -0.5), Vector3(-0.2, 0.55, 0.8), -52.0, 2.0],
		[0.34, Vector3(-0.46, 1.27, -0.04), Vector3(-0.5, 0.66, -0.6), Vector3(-0.3, 0.5, 0.8), -60.0, 0.0],
		[0.43, Vector3(-0.42, 1.08, 0.34), Vector3(-0.72, 0.12, 0.62), Vector3(0.6, -0.3, 0.7), -18.0, 14.0],
		[HIT, Vector3(-0.1, 0.92, 0.5), Vector3(0.04, -0.24, 1.0), Vector3(0.9, -0.4, -0.1), 14.0, 22.0],
		[0.66, Vector3(-0.09, 0.91, 0.5), Vector3(0.05, -0.25, 1.0), Vector3(0.9, -0.4, -0.1), 15.0, 22.0],
		[0.78, Vector3(-0.22, 0.98, 0.36), Vector3(-0.25, 0.0, 1.0), Vector3(0.9, -0.3, 0.2), -8.0, 14.0]],
	"Hieb_Boden": [
		[0.0, Vector3(-0.2, 1.42, 0.12), Vector3(-0.25, 0.75, -0.6), Vector3(0.0, 0.62, 0.78), -22.0, -2.0],
		[0.34, Vector3(-0.17, 1.52, 0.06), Vector3(-0.15, 0.7, -0.7), Vector3(0.0, 0.7, 0.7), -24.0, -8.0],
		[0.43, Vector3(-0.12, 1.2, 0.48), Vector3(-0.05, 0.6, 0.8), Vector3(0.0, -0.8, 0.6), -6.0, 26.0],
		[HIT, Vector3(-0.08, 0.68, 0.52), Vector3(0.05, -0.42, 0.9), Vector3(0.0, -0.9, -0.42), 6.0, 52.0],
		[0.66, Vector3(-0.08, 0.67, 0.52), Vector3(0.05, -0.43, 0.9), Vector3(0.0, -0.9, -0.42), 6.0, 53.0],
		[0.8, Vector3(-0.14, 0.92, 0.42), Vector3(-0.1, 0.1, 1.0), Vector3(0.0, -1.0, 0.1), -6.0, 34.0]],
}
const STEPS := 33          # Bilder je Bewegung
static var _made := {}


## Beide Bewegungen in die Bibliothek der Figur legen (gerechnet wird nur beim allerersten Mal).
static func add_to(lib: AnimationLibrary, sk: Skeleton3D) -> void:
	if _made.is_empty():
		for n: String in POSES:
			_made[n] = _bake(POSES[n], lib.get_animation("TreeChopping"), sk)
	for n: String in _made:
		lib.add_animation(n, _made[n])


static func _bake(poses: Array, base: Animation, sk: Skeleton3D) -> Animation:
	var a := base.duplicate() as Animation
	var tracks := {}
	for i in a.get_track_count():   # alles steht wie beim Treffer von TreeChopping …
		var type := a.track_get_type(i)
		var path := a.track_get_path(i)
		var bone := sk.find_bone(str(path).get_slice(":", 1))
		var v = null
		match type:
			Animation.TYPE_POSITION_3D:
				v = base.position_track_interpolate(i, 0.3)
				sk.set_bone_pose_position(bone, v)
			Animation.TYPE_ROTATION_3D:
				v = base.rotation_track_interpolate(i, 0.3)
				sk.set_bone_pose_rotation(bone, v)
				tracks[bone] = i
			Animation.TYPE_SCALE_3D:
				v = base.scale_track_interpolate(i, 0.3)
		if v != null:
			while a.track_get_key_count(i) > 0:
				a.track_remove_key(i, 0)
			a.track_insert_key(i, 0.0, v)
	a.length = LENGTH
	a.loop_mode = Animation.LOOP_LINEAR
	var moved := {}                 # … nur Rumpf und Arme bewegen sich
	for b in ["spine_01", "spine_02", "spine_03", "neck_01", "clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "clavicle_r", "upperarm_r",
			"lowerarm_r", "hand_r"]:
		var i := sk.find_bone(b)
		moved[i] = sk.get_bone_pose_rotation(i)
		if tracks.has(i):
			a.track_remove_key(tracks[i], 0)
		else:                       # dreht sich in TreeChopping nicht: hat dort keine Spur
			tracks[i] = a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(tracks[i], NodePath("Armature/Skeleton3D:" + b))
	var straight := _facing(sk)
	for k in STEPS:
		var t := LENGTH * k / (STEPS - 1)
		for i in moved:
			sk.set_bone_pose_rotation(i, moved[i])
		_pose(sk, _at(poses, fmod(t, LENGTH)), straight)
		for i in moved:
			a.rotation_track_insert_key(tracks[i], t, sk.get_bone_pose_rotation(i))
	sk.reset_bone_poses()
	return a


## Wohin die Schultern in der Grundpose zeigen (Grad), damit die Posen von „geradeaus“ zählen.
static func _facing(sk: Skeleton3D) -> float:
	var side := sk.get_bone_global_pose(sk.find_bone("upperarm_l")).origin - sk.get_bone_global_pose(sk.find_bone("upperarm_r")).origin
	return rad_to_deg(atan2(-side.z, side.x))


## Pose zur Zeit t: zwischen den Schlüsseln weich, in den Treffer hinein immer schneller.
static func _at(poses: Array, t: float) -> Array:
	var i := poses.size() - 1
	while poses[i][0] > t:
		i -= 1
	var p: Array = poses[i]
	var q: Array = poses[(i + 1) % poses.size()]
	var end: float = q[0] if i + 1 < poses.size() else LENGTH
	var w := inverse_lerp(p[0], end, t)
	if q[0] == 0.43:
		w = w * w
	elif q[0] != HIT:
		w = smoothstep(0.0, 1.0, w)
	return [t, p[1].lerp(q[1], w), p[2].normalized().slerp(q[2].normalized(), w), p[3].lerp(q[3], w), lerpf(p[4], q[4], w), lerpf(p[5], q[5], w)]


static func _pose(sk: Skeleton3D, p: Array, straight: float) -> void:
	for b in ["spine_01", "spine_02", "spine_03"]:   # Rumpf: auf drei Wirbel verteilt
		var i := sk.find_bone(b)
		var g := sk.get_bone_global_pose(i)
		var turn := Basis(Vector3.RIGHT, deg_to_rad(p[5] / 3.0)) * Basis(Vector3.UP, deg_to_rad((p[4] - straight) / 3.0))
		sk.set_bone_global_pose(i, Transform3D(turn * g.basis, g.origin))
	var neck := sk.find_bone("neck_01")   # der Blick bleibt am Ziel
	var n := sk.get_bone_global_pose(neck)
	sk.set_bone_global_pose(neck, Transform3D(Basis(Vector3.UP, deg_to_rad(-p[4] * 0.6)) * Basis(Vector3.RIGHT, deg_to_rad(-p[5] * 0.35)) * n.basis, n.origin))
	var z: Vector3 = p[2]
	var x: Vector3 = p[3].cross(z).normalized()
	var hold := Basis(x, z.cross(x), z)   # Stiel = Hand-Z, Schneide = Hand-Y (Figur._make_tool)
	Figur.reach(sk, "_r", p[1])
	_turn_hand(sk, "hand_r", hold)
	Figur.reach(sk, "_l", p[1] - z * GRIP)
	_turn_hand(sk, "hand_l", Basis(-x, z.cross(x), -z))


static func _turn_hand(sk: Skeleton3D, bone: String, b: Basis) -> void:
	var i := sk.find_bone(bone)
	sk.set_bone_global_pose(i, Transform3D(b, sk.get_bone_global_pose(i).origin))
