## Die Gefallenen (31.12., Bonereach: „The fire eats the dead“). Wo Run.treeless() gilt, zerfallen erschlagene Gegner nicht zu
## Asche, sondern bleiben liegen – als Brennstoff statt Holz (Ware "holz", heißt dort „Bone“). Der Held nimmt sie wie eine
## Fundstelle auf (Gruppe "resources"), freie Bewohner holen sie wie Pfeilhaufen (transport.gd). Wer beim nächsten Läuten
## noch draußen liegt, steht wieder auf (siege._wake_step); The Bone Lord weckt sie mitten im Kampf (siege.wake).
## Wer nah beieinander fällt, gehört zu einem Haufen. Die Bilder malt tools/look/tote_malen.gd, sie liegen flach am Boden.
class_name Remains
extends Node3D

## Gegnerart (Run.foe_kind) → [Körper in assets/look/tote, Anteil an Config.remains_fuel]
const BODIES := {"crawler": ["crawler", 1.0], "slinger": ["schleuderin", 1.0], "wiedergaenger": ["wiedergaenger", 1.0],
	"shieldbearer": ["schild", 1.5], "lost": ["koloss", 2.5], "breaker": ["brecher", 3.0], "boss": ["boss", 10.0]}
const VIEWS := 3                   # so viele Drehungen je Körper, gespiegelt doppelt so viele
const PPM := 96.0                  # Bildpunkte je Meter (tote_malen.gd)
const HEAP := 2.6                  # m – näher Gefallene kommen zum selben Haufen
const MOST := 90                   # so viele Haufen höchstens, dann verweht der fernste
static var _looks := {}            # Bild → [Mesh, Material]

var kind := "wood"                 # für den Helden: wie Holz in die Trage
var zone_id := "remains"           # keine Arbeitszone der Bewohner
var output := {"holz": 0.0}
var reserved := {}
var workers: Array = []
var _dead: Array = []              # [Gegnerart, Brennstoff, Bild], der Reihe nach


## Ein Gegner ist gefallen: zu einem Haufen in der Nähe oder ein neuer. yaw = wohin er schaute.
static func lay(parent: Node, pos: Vector3, foe: String, yaw := randf() * TAU) -> void:
	var tree := parent.get_tree()
	var all := tree.get_nodes_in_group("remains")
	var to: Remains = null
	for r: Remains in all:
		if not r.is_queued_for_deletion() and r.global_position.distance_to(pos) < HEAP and is_inside(r.global_position) == is_inside(pos):
			to = r
			break
	if to == null:
		if all.size() >= MOST:
			all.sort_custom(func(a, b): return a.global_position.length_squared() > b.global_position.length_squared())
			all[0].queue_free()
		to = Remains.new()
		parent.add_child(to)
		to.global_position = Vector3(pos.x, 0.0, pos.z)
	to._add(foe, pos, yaw)


static func is_inside(pos: Vector3) -> bool:
	return pos.z > -12.0


func _init() -> void:
	add_to_group("remains")
	add_to_group("resources")


func _add(foe: String, pos: Vector3, yaw: float) -> void:
	# das Bild, dessen Drehung am nächsten liegt; gespiegelt schaut es zur anderen Seite der Kamera
	var best := 0
	var off := INF
	for i in VIEWS * 2:
		var a := TAU * (i % VIEWS) / VIEWS + 0.5
		var d := absf(angle_difference(yaw, a if i < VIEWS else PI / 2.0 - a))
		if d < off:
			off = d
			best = i
	var file := "%s_%d" % [BODIES[foe][0], best % VIEWS]
	var body := _picture(file, best >= VIEWS)
	add_child(body)
	body.global_position = Vector3(pos.x, 0.05 + 0.004 * (_dead.size() % 8), pos.z)
	var fuel := roundi(BODIES[foe][1] * Config.remains_fuel)
	_dead.append([foe, fuel, body, yaw])
	output["holz"] += fuel


static func _picture(file: String, flip: bool) -> MeshInstance3D:
	var key := file + str(flip)
	if not _looks.has(key):
		var tex: Texture2D = load("res://assets/look/tote/%s.png" % file)
		var w := tex.get_width() / PPM
		var h := tex.get_height() / PPM
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/tote.gdshader")
		m.render_priority = Material.RENDER_PRIORITY_MIN + 2   # auf die fertige Asche, wie das Blut
		var u := {"tex": tex, "noise_tex": preload("res://shaders/smoke_noise.png"), "size_m": Vector2(w, h),
				"cam_right": LookProp.CAM.x, "cam_up": LookProp.CAM.y, "flip": -1.0 if flip else 1.0}
		for k in u:
			m.set_shader_parameter(k, u[k])
		var q := PlaneMesh.new()   # so groß, dass das Bild aus der Kamera ganz darauf passt
		q.size = Vector2.ONE * (w + h / sin(deg_to_rad(35.264))) * 0.75
		_looks[key] = [q, m]
	var mi := MeshInstance3D.new()
	mi.mesh = _looks[key][0]
	mi.material_override = _looks[key][1]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.sorting_offset = 5001.0   # über den Blutlachen
	return mi


# --- Aufnehmen: Held (wie resource_node.gd) und Träger (wie gear_drop.gd) --------------------------------------------

func is_available() -> bool:
	return output_free("holz") >= 1.0


## Der Held packt den Nächsten auf die Trage, höchstens room. Gibt zurück, wie viel.
func take(room: int) -> int:
	if _dead.is_empty():
		return 0
	var n := mini(mini(_dead[0][1], room), int(output_free("holz")))
	output["holz"] -= n
	update_label()
	return n


func output_free(g: String) -> float:
	return output.get(g, 0.0) - reserved.get(g, 0.0)


func output_cap() -> float:
	return 9999.0


func drop_spot(rng: RandomNumberGenerator) -> Vector3:
	return global_position + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))


## So viele liegen da, wie noch Brennstoff übrig ist. Leer (und keiner unterwegs) → der Haufen ist weg.
func update_label() -> void:
	var rest := 0
	for d in _dead:
		rest += d[1]
	while not _dead.is_empty() and output["holz"] <= rest - _dead[0][1]:
		rest -= _dead[0][1]
		_dead.pop_front()[2].queue_free()
	if _dead.is_empty() and reserved.get("holz", 0.0) <= 0.0:
		queue_free()


# --- Wiederkehr ------------------------------------------------------------------------------------------------------

func count() -> int:
	return _dead.size()


## Der Älteste steht auf: gibt [Gegnerart, Ort] zurück, [] = keiner mehr da.
func rise_one() -> Array:
	if _dead.is_empty() or is_queued_for_deletion():
		return []
	var out := [_dead[0][0], _dead[0][2].global_position]
	output["holz"] = maxf(output["holz"] - _dead[0][1], 0.0)
	_dead.pop_front()[2].queue_free()
	update_label()
	return out


# --- Spielstand ------------------------------------------------------------------------------------------------------

func save_data() -> Array:
	return _dead.map(func(d): return [d[0], d[2].global_position.x, d[2].global_position.z, d[3]])


static func load_all(parent: Node, list: Array) -> void:
	for r in parent.get_tree().get_nodes_in_group("remains"):
		r.queue_free()
		r.remove_from_group("remains")
	for d in list:
		if BODIES.has(str(d[0])):
			lay(parent, Vector3(float(d[1]), 0, float(d[2])), str(d[0]), float(d[3]))
