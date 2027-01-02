## Einer von den Leuten an der Laternenstraße (first_road.gd): ein Bewohner-Körper ohne Dorfleben. Er geht, wohin goal zeigt, tut dort
## pose (Figur.WORK, "" = steht), schaut auf eyes und sagt etwas. stride() bewegt auch echte Bewohner, deren eigenes Leben gerade ruht.
class_name RoadFolk
extends Node3D

var fig: Figur
var goal := Vector3.ZERO
var eyes := Vector3.INF
var pose := ""
var pace := 3.0
var look := ""
var _fall := 0.0


static func make(parent: Node, body: String, at: Vector3, kettle := true) -> RoadFolk:
	var f := RoadFolk.new()
	parent.add_child(f)
	f.global_position = at
	f.goal = at
	f.look = body
	f.fig = Figur.make(f, body)
	if kettle:
		f.fig.attach("hand_l", RoadLamp.kettle())
	return f


func _process(delta: float) -> void:
	if _fall > 0.0:                # der Boden ist fort
		_fall += delta
		position.y -= 3.4 * _fall * delta
		rotation.x -= 0.5 * _fall * delta
		fig.update(0.0)
		if _fall > 2.0:
			queue_free()
		return
	stride(self, fig, goal, pace, pose, eyes, delta)


func say(text: String) -> void:
	Resident.speak(self, text)


func sob() -> void:
	Sfx.play_at("sob", global_position, 0.0, 0.06, 1.1 if look.ends_with("_w") else 0.92)


func drop() -> void:
	_fall = maxf(_fall, 0.01)


## Liegt tot am Weg.
func lie() -> void:
	set_process(false)
	fig.update(0.0)
	rotation.x = -PI / 2.0
	position.y = 0.25


## Einen Schritt zum Ziel; true = angekommen (dann tut er pose und schaut auf eyes).
static func stride(who: Node3D, body: Figur, to: Vector3, speed: float, act: String, see: Vector3, delta: float) -> bool:
	var way := to - who.global_position
	way.y = 0.0
	var there := way.length() < 0.05
	var go := minf(way.length(), speed * delta)
	var face := see - who.global_position if there and see != Vector3.INF else way
	if not there:
		who.global_position += way.normalized() * go
	if Vector2(face.x, face.z).length() > 0.05:
		who.rotation.y = lerp_angle(who.rotation.y, atan2(face.x, face.z), minf(delta * 8.0, 1.0))
	body.work(act if there else "")
	body.update(go / maxf(delta, 0.001))
	return there
