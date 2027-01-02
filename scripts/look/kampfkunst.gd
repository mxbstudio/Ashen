## Kampfbewegungen des Helden, ganz aus Code (22.12., Max: „genau solche smoothen Animationen“, zwei Vorbild-Clips):
## lange Ausholpose, Hieb in wenigen Bildern, Körper dreht mit, der Schwung läuft in die nächste Ausholpose weiter.
## Eine Pose sind Zahlen (POSE), ein Angriff sind Schlüsselposen um den Treffmoment. Arme und Beine löst eine
## Zwei-Knochen-IK: Füße stehen fest oder machen Schritte, der Stab beschreibt echte Bögen. Läuft vor Grip und Cloth.
class_name Kampfkunst
extends SkeletonModifier3D

signal struck(name: String)   # Treffmoment eines Angriffs (Einschlag-Effekte)

## Figurraum: +Z vorn, +X links vom Helden, Winkel in Grad (0 = vorn, + = nach links). hand/staff/foot drehen mit turn.
## hand = [Winkel, Abstand, Höhe] um die Körperachse, staff = [Winkel, Steigung], two = linke Hand am Stab (0–1)
const POSE := {"hip": Vector3(0, -0.12, 0), "turn": 0.0, "lean": Vector2(5, 0), "twist": 0.0, "bend": 10.0,
		"hand": Vector3(-20, 0.42, 1.1), "staff": Vector2(20, 10), "two": 1.0,
		"foot_l": Vector3(0.18, 0.1, 0.25), "foot_r": Vector3(-0.2, 0.1, -0.25)}
## Angriff → Schlüsselposen [Sekunden relativ zum Treffer, Beschleunigung (0 = weich auslaufend, sonst Hochzahl), Abweichung
## von POSE]. Die erste ist die Ausholpose, die letzte klingt aus.
const MOVES := {
	"sweep_a": [
		[-0.08, 0, {"hip": Vector3(-0.1, -0.24, -0.14), "turn": -38.0, "twist": -42.0, "bend": 16.0, "hand": Vector3(-95, 0.46, 1.12),
			"staff": Vector2(-165, 14), "two": 0.0, "foot_l": Vector3(0.2, 0.1, 0.3), "foot_r": Vector3(-0.3, 0.1, -0.3)}],
		[0.04, 2.2, {"hip": Vector3(0, -0.26, 0.14), "turn": 8.0, "twist": 14.0, "bend": 20.0, "hand": Vector3(5, 0.6, 1.0),
			"staff": Vector2(-10, -4), "two": 0.0, "foot_l": Vector3(0.2, 0.1, 0.42), "foot_r": Vector3(-0.28, 0.1, -0.34)}],
		[0.14, 0, {"hip": Vector3(0.08, -0.3, 0.2), "turn": 36.0, "twist": 42.0, "bend": 24.0, "hand": Vector3(82, 0.5, 1.02),
			"staff": Vector2(128, 2), "two": 0.0, "foot_l": Vector3(0.24, 0.1, 0.42), "foot_r": Vector3(-0.3, 0.14, -0.4)}],
		[0.4, 0, {"hip": Vector3(0.09, -0.32, 0.18), "turn": 42.0, "twist": 46.0, "bend": 25.0, "hand": Vector3(90, 0.48, 1.05),
			"staff": Vector2(146, 8), "two": 0.0, "foot_l": Vector3(0.24, 0.1, 0.42), "foot_r": Vector3(-0.3, 0.14, -0.4)}]],
	"sweep_b": [
		[-0.08, 0, {"hip": Vector3(0.08, -0.34, -0.08), "turn": 52.0, "twist": 48.0, "bend": 24.0, "hand": Vector3(98, 0.42, 1.15),
			"staff": Vector2(172, 18), "two": 0.0, "foot_l": Vector3(0.3, 0.1, 0.3), "foot_r": Vector3(-0.28, 0.1, -0.34)}],
		[0.04, 2.2, {"hip": Vector3(0, -0.24, 0.16), "turn": -4.0, "twist": -8.0, "bend": 16.0, "hand": Vector3(-5, 0.62, 1.08),
			"staff": Vector2(10, 0), "two": 0.0, "foot_l": Vector3(0.26, 0.1, -0.2), "foot_r": Vector3(-0.2, 0.1, 0.42)}],
		[0.14, 0, {"hip": Vector3(-0.08, -0.26, 0.18), "turn": -40.0, "twist": -36.0, "bend": 12.0, "hand": Vector3(-88, 0.62, 1.2),
			"staff": Vector2(-126, 14), "two": 0.0, "foot_l": Vector3(0.3, 0.14, -0.36), "foot_r": Vector3(-0.2, 0.1, 0.42)}],
		[0.4, 0, {"hip": Vector3(-0.09, -0.29, 0.16), "turn": -46.0, "twist": -40.0, "bend": 12.0, "hand": Vector3(-96, 0.6, 1.24),
			"staff": Vector2(-142, 22), "two": 0.0, "foot_l": Vector3(0.3, 0.14, -0.36), "foot_r": Vector3(-0.2, 0.1, 0.42)}]],
	"spin": [
		[-0.24, 0, {"hip": Vector3(-0.05, -0.36, -0.1), "turn": -60.0, "twist": -48.0, "bend": 26.0, "hand": Vector3(-95, 0.44, 1.05),
			"staff": Vector2(-160, 4), "two": 0.0, "foot_l": Vector3(0.24, 0.1, 0.3), "foot_r": Vector3(-0.3, 0.1, -0.26)}],
		[-0.1, 2.0, {"hip": Vector3(0, 0.26, 0.05), "turn": 80.0, "twist": -20.0, "bend": 14.0, "lean": Vector2(8, 12), "hand": Vector3(-70, 0.62, 1.12),
			"staff": Vector2(-84, 2), "two": 0.0, "foot_l": Vector3(0.12, 0.42, 0.05), "foot_r": Vector3(-0.3, 0.78, -0.4)}],
		[0.1, 1.0, {"hip": Vector3(0, 0.2, 0.12), "turn": 340.0, "twist": 6.0, "bend": 14.0, "lean": Vector2(8, 10), "hand": Vector3(-20, 0.64, 1.08),
			"staff": Vector2(-30, 0), "two": 0.0, "foot_l": Vector3(0.14, 0.34, 0.12), "foot_r": Vector3(-0.32, 0.66, -0.36)}],
		[0.26, 0, {"hip": Vector3(0.05, -0.36, 0.14), "turn": 405.0, "twist": 38.0, "bend": 26.0, "hand": Vector3(75, 0.5, 1.0),
			"staff": Vector2(120, 4), "two": 0.0, "foot_l": Vector3(0.24, 0.1, 0.4), "foot_r": Vector3(-0.34, 0.1, -0.36)}],
		[0.55, 0, {"hip": Vector3(0.05, -0.39, 0.12), "turn": 410.0, "twist": 42.0, "bend": 27.0, "hand": Vector3(84, 0.48, 1.03),
			"staff": Vector2(138, 10), "two": 0.0, "foot_l": Vector3(0.24, 0.1, 0.4), "foot_r": Vector3(-0.34, 0.1, -0.36)}]],
	"slam": [
		[-0.46, 0, {"hip": Vector3(0, -0.4, -0.12), "turn": -30.0, "twist": -30.0, "bend": 34.0, "hand": Vector3(-80, 0.42, 0.95),
			"staff": Vector2(-150, -8), "two": 0.3, "foot_l": Vector3(0.2, 0.1, 0.28), "foot_r": Vector3(-0.24, 0.1, -0.26)}],
		[-0.15, 0, {"hip": Vector3(0, 0.72, 0.12), "turn": 360.0, "twist": 0.0, "bend": -20.0, "lean": Vector2(-8, 0), "hand": Vector3(0, 0.1, 1.8),
			"staff": Vector2(0, 142), "foot_l": Vector3(0.16, 1.08, -0.02), "foot_r": Vector3(-0.16, 0.86, -0.34)}],
		[-0.08, 1.0, {"hip": Vector3(0, 0.76, 0.18), "turn": 360.0, "twist": 0.0, "bend": -24.0, "lean": Vector2(-8, 0), "hand": Vector3(0, 0.08, 1.82),
			"staff": Vector2(0, 150), "foot_l": Vector3(0.16, 1.14, 0.04), "foot_r": Vector3(-0.16, 0.9, -0.36)}],
		[0.0, 1.8, {"hip": Vector3(0, -0.42, 0.26), "turn": 360.0, "twist": 6.0, "bend": 48.0, "lean": Vector2(14, 0), "hand": Vector3(0, 0.6, 0.86),
			"staff": Vector2(0, -16), "foot_l": Vector3(0.24, 0.1, 0.46), "foot_r": Vector3(-0.26, 0.1, -0.2)}],
		[0.1, 0, {"hip": Vector3(0, -0.47, 0.26), "turn": 360.0, "twist": 6.0, "bend": 54.0, "lean": Vector2(16, 0), "hand": Vector3(0, 0.6, 0.8),
			"staff": Vector2(0, -18), "foot_l": Vector3(0.24, 0.1, 0.46), "foot_r": Vector3(-0.26, 0.1, -0.2)}],
		[0.6, 0, {"hip": Vector3(0, -0.42, 0.22), "turn": 360.0, "twist": 2.0, "bend": 46.0, "lean": Vector2(12, 0), "hand": Vector3(0, 0.58, 0.86),
			"staff": Vector2(0, -14), "foot_l": Vector3(0.24, 0.1, 0.46), "foot_r": Vector3(-0.26, 0.1, -0.2)}]],
	"rise": [
		[-0.11, 0, {"hip": Vector3(-0.08, -0.42, -0.12), "turn": -45.0, "twist": -36.0, "bend": 32.0, "hand": Vector3(-88, 0.42, 0.9),
			"staff": Vector2(-150, -12), "two": 0.0, "foot_l": Vector3(0.22, 0.1, 0.3), "foot_r": Vector3(-0.3, 0.1, -0.3)}],
		[0.0, 2.2, {"hip": Vector3(0, -0.2, 0.14), "turn": 10.0, "twist": 10.0, "bend": 4.0, "hand": Vector3(5, 0.6, 1.15),
			"staff": Vector2(-12, 6), "two": 0.0, "foot_l": Vector3(0.2, 0.1, 0.42), "foot_r": Vector3(-0.26, 0.14, -0.34)}],
		[0.1, 0, {"hip": Vector3(0.04, -0.06, 0.2), "turn": 40.0, "twist": 30.0, "bend": -14.0, "hand": Vector3(40, 0.44, 1.72),
			"staff": Vector2(80, 58), "two": 0.0, "foot_l": Vector3(0.2, 0.1, 0.42), "foot_r": Vector3(-0.2, 0.2, -0.26)}],
		[0.42, 0, {"hip": Vector3(0.04, -0.09, 0.18), "turn": 45.0, "twist": 33.0, "bend": -16.0, "hand": Vector3(48, 0.42, 1.74),
			"staff": Vector2(105, 66), "two": 0.0, "foot_l": Vector3(0.2, 0.1, 0.42), "foot_r": Vector3(-0.2, 0.2, -0.26)}]],
	"thrust": [
		[-0.09, 0, {"hip": Vector3(-0.04, -0.26, -0.24), "turn": -55.0, "twist": -28.0, "bend": 10.0, "hand": Vector3(-80, 0.44, 1.18),
			"staff": Vector2(55, 2), "foot_l": Vector3(0.3, 0.1, 0.26), "foot_r": Vector3(-0.28, 0.1, -0.2)}],
		[0.0, 2.4, {"hip": Vector3(0, -0.34, 0.3), "turn": 22.0, "twist": 30.0, "bend": 20.0, "hand": Vector3(-20, 0.7, 1.22),
			"staff": Vector2(-22, 0), "two": 0.0, "foot_l": Vector3(0.2, 0.1, 0.62), "foot_r": Vector3(-0.2, 0.15, -0.36)}],
		[0.35, 0, {"hip": Vector3(0, -0.38, 0.33), "turn": 25.0, "twist": 34.0, "bend": 24.0, "hand": Vector3(-23, 0.72, 1.22),
			"staff": Vector2(-25, 0), "two": 0.0, "foot_l": Vector3(0.2, 0.1, 0.62), "foot_r": Vector3(-0.2, 0.15, -0.36)}]],
	"throw": [
		[-0.11, 0, {"hip": Vector3(-0.06, -0.2, -0.2), "turn": -48.0, "twist": -34.0, "bend": -8.0, "hand": Vector3(-85, 0.42, 1.55),
			"staff": Vector2(-140, 38), "two": 0.0, "foot_l": Vector3(0.24, 0.16, 0.3), "foot_r": Vector3(-0.26, 0.1, -0.24)}],
		[0.0, 2.2, {"hip": Vector3(0, -0.24, 0.2), "turn": 14.0, "twist": 20.0, "bend": 20.0, "hand": Vector3(0, 0.62, 1.32),
			"staff": Vector2(-14, 24), "two": 0.0, "foot_l": Vector3(0.2, 0.1, 0.5), "foot_r": Vector3(-0.24, 0.14, -0.32)}],
		[0.09, 0, {"hip": Vector3(0.05, -0.32, 0.26), "turn": 34.0, "twist": 34.0, "bend": 32.0, "hand": Vector3(48, 0.56, 0.95),
			"staff": Vector2(68, -12), "two": 0.0, "foot_l": Vector3(0.2, 0.1, 0.5), "foot_r": Vector3(-0.24, 0.16, -0.34)}],
		[0.4, 0, {"hip": Vector3(0.05, -0.34, 0.24), "turn": 38.0, "twist": 36.0, "bend": 32.0, "hand": Vector3(56, 0.54, 0.95),
			"staff": Vector2(84, -8), "two": 0.0, "foot_l": Vector3(0.2, 0.1, 0.5), "foot_r": Vector3(-0.24, 0.16, -0.34)}]],
	"plant": [
		[-0.12, 0, {"hip": Vector3(0, 0.0, 0), "bend": -10.0, "lean": Vector2.ZERO, "hand": Vector3(-14, 0.4, 1.62), "staff": Vector2(0, 84),
			"foot_l": Vector3(0.14, 0.14, 0.12), "foot_r": Vector3(-0.16, 0.14, -0.1)}],
		[0.0, 2.2, {"hip": Vector3(0, -0.36, 0.04), "bend": 26.0, "hand": Vector3(-10, 0.44, 0.94), "staff": Vector2(0, 88),
			"foot_l": Vector3(0.28, 0.1, 0.2), "foot_r": Vector3(-0.28, 0.1, -0.16)}],
		[0.5, 0, {"hip": Vector3(0, -0.26, 0.04), "bend": 14.0, "hand": Vector3(-10, 0.44, 0.88), "staff": Vector2(0, 88),
			"foot_l": Vector3(0.28, 0.1, 0.2), "foot_r": Vector3(-0.28, 0.1, -0.16)}]],
}
## Skill → Bewegungen, die sich abwechseln (Kette); alles andere rammt den Stab in den Boden.
const SKILLS := {
	"sickle": ["sweep_a", "sweep_b", "spin"], "scythe": ["spin"], "ashstorm": ["spin"], "bell": ["slam"], "rift": ["rise"],
	"lance": ["thrust"], "bow": ["thrust"], "hook": ["thrust"], "bind": ["throw"], "ember": ["throw"], "seeds": ["throw"],
}
const REST := 0.12          # s, die der Hieb nach dem Treffer mindestens ausklingt …
const REST_SHARE := 0.3     # … höchstens dieser Anteil des nächsten Ausholens
const OUT := 0.32           # s zurück in Stehen/Gehen
const TIP := 1.35           # m bis zur Spitze

var run := 0.0              # 0 = steht (ganzer Körper), 1 = läuft (nur Oberkörper)
var weight := 0.0           # Anteil dieser Posen an der Figur
var trail: StaffTrail
var _now := 0.0
var _keys := []             # laufende Bewegung: [Zeit, Hochzahl, Pose]; vorn steht die Pose, aus der sie kommt
var _hold := 0.0            # s Trefferstopp, die noch laufen
var _still := 0.0           # s, die er noch in der Ausholpose verharrt
var _lag := 0.0             # so weit (s) hinkt die Bewegung danach hinterher
var _spin := false
var _hit_at := INF
var move := ""              # laufende Bewegung (Schlüssel in MOVES)
var _open := false          # der Treffmoment steht noch aus
var _next := []             # [Startzeit, Skill, Treffzeit]
var _count := {}
var _off := Vector3.ZERO
var _world := Transform3D()
var _look := 0.0            # Kopf-Drehung (Grad)
var _b := {}                # Knochenname → Nummer
var _rest := {}             # Knochenname → Ruhelage im Figurraum


func _ready() -> void:
	var sk := get_skeleton()
	for n in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r",
			"lowerarm_l", "lowerarm_r", "hand_l", "hand_r", "thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r"]:
		_b[n] = sk.find_bone(n)
		_rest[n] = sk.get_bone_global_rest(_b[n])
	trail = StaffTrail.new()
	add_child(trail)


## Angriff ansagen: er trifft in `time` s. Der laufende Hieb klingt erst kurz aus.
func windup(id: String, time: float) -> void:
	var wait := 0.0
	if not _keys.is_empty() and _hit_at < INF:
		wait = clampf(_hit_at + REST - _now, 0.0, time * REST_SHARE)
	_next = [_now + wait, id, _now + time + _lag]


## Trefferstopp: der Hieb bleibt `time` s im Gegner stecken, danach holt die Bewegung die Zeit wieder auf.
func hold(time: float) -> void:
	_hold = maxf(_hold, time)


## s zwischen Ausholpose und Treffer der laufenden Bewegung.
func lead() -> float:
	return _hit_at - _keys[1][0] if _open and _keys.size() > 1 else 0.1


## In der Ausholpose verharren (jeden Takt neu rufen), bis jemand in Reichweite kommt.
func wait(time: float) -> void:
	_still = time


## Niemand mehr da: die Ausholpose loslassen. Ein Hieb, der schon getroffen hat, schwingt zu Ende.
func release() -> void:
	_next = []
	if _open:
		var p := _pose(_now)
		_keys = [[_now, 0, p], [_now, 0, p]]
	_open = false


func _begin() -> void:
	var id: String = _next[1]
	var hit: float = _next[2]
	var from: Dictionary = _pose(_now) if weight > 0.01 else _full({"turn": 0.0})
	var list: Array = SKILLS.get(id, ["plant"])
	move = list[_count.get(id, 0) % list.size()]
	_count[id] = _count.get(id, 0) + 1
	_spin = move == "spin"
	var src: Array = MOVES[move]
	var first := _full(src[0][2])
	from["turn"] = _near(from["turn"], first["turn"])   # volle Drehungen vergessen
	from["hand"].x = _near(from["hand"].x, first["hand"].x)
	from["staff"].x = _near(from["staff"].x, first["staff"].x)
	_keys = [[_now, 0, from]]
	var fit := minf((hit - _now) * 0.62 / -src[0][0], 1.0)   # knappe Zeit: Hieb staucht sich, Ausholen bleibt lesbar
	for k in src:
		_keys.append([hit + k[0] * (fit if k[0] < 0.0 else 1.0), k[1], _full(k[2])])
	_hit_at = hit
	_open = true
	_next = []


static func _near(a: float, to: float) -> float:
	return a - 360.0 * roundf((a - to) / 360.0)


static func _full(p: Dictionary) -> Dictionary:
	return p.merged(POSE)


## Pose zur Zeit t. Füße, die ihren Platz wechseln, heben dabei ab.
func _pose(t: float) -> Dictionary:
	var i := 1
	while i < _keys.size() - 1 and t > _keys[i][0]:
		i += 1
	var a: Array = _keys[i - 1]
	var b: Array = _keys[i]
	var u := clampf((t - a[0]) / maxf(b[0] - a[0], 0.001), 0.0, 1.0)
	var e := 1.0 - pow(1.0 - u, 3.0) if b[1] == 0 else pow(u, b[1])
	if i == 1:   # aus dem Stand heraus weich anlaufen, dann langsam in die Ausholpose sinken
		e = lerpf(smoothstep(0.0, 1.0, u), e, u)
	var p := {}
	for k in POSE:
		p[k] = lerp(a[2][k], b[2][k], e)
	for f in ["foot_l", "foot_r"]:
		var way := Vector2(b[2][f].x - a[2][f].x, b[2][f].z - a[2][f].z).length()
		p[f].y += minf(way * 0.4, 0.16) * sin(PI * e)
	return p


func _process_modification_with_delta(delta: float) -> void:
	var before := _now
	var step := delta
	if _hold > 0.0:
		_hold -= delta
		step = delta * 0.1
	elif _lag > 0.0:
		step = delta + minf(_lag, delta * 0.6)
	_lag += delta - step
	if _still > 0.0:
		_still -= delta
		step = 0.0
	_now += step
	if not _next.is_empty() and _now >= _next[0]:
		_begin()
	if _keys.is_empty():
		return
	if _open and _now >= _hit_at:
		struck.emit(move)
		_open = false
	var over: bool = _now > _keys[-1][0] and _next.is_empty()
	weight = move_toward(weight, 0.0 if over else 1.0, delta / (OUT if over else 0.14))
	if weight <= 0.0:
		_keys = []
		return
	var p := _pose(_now)
	_apply(p, delta)
	# Spur: Zwischenschritte, damit der Bogen auch bei 30 Bildern/s rund ist. off = so weit trägt die Grund-Animation (Laufen,
	# Überblenden) den Griff von der gerechneten Stelle weg.
	var sk := get_skeleton()
	var world := sk.global_transform
	var off: Vector3 = sk.get_bone_global_pose(_b["hand_r"]) * Figur.STAFF_XF.origin - _body(p)["grip"]
	if weight < 0.2:
		_off = off
		_world = world
	var n := clampi(ceili(delta * 300.0), 2, 12)
	for i in range(1, n + 1):
		var k := float(i) / n
		var t := lerpf(before, _now, k)
		var b := _body(_pose(t))
		var grip: Vector3 = b["grip"] + _off.lerp(off, k)
		var xf := _world.interpolate_with(world, k)
		trail.add(xf * (grip + b["dir"] * TIP * 0.62), xf * (grip + b["dir"] * (TIP + 0.04)), t, weight)
	_off = off
	_world = world
	trail.draw(_now)


## Rumpf und Stab einer Pose: Drehungen (Abweichung von der Ruhelage) je Knochen, Stab-Griff und -Richtung.
func _body(p: Dictionary) -> Dictionary:
	var turn: float = p["turn"]
	var twist: float = p["twist"]
	var side := 0.0
	if not _spin:   # beim Laufen zeigen die Beine in Laufrichtung, die Drehung sitzt ganz im Rücken
		side = _near(turn, 0.0) * run
		turn -= side
		twist += side
	var yaw := Basis(Vector3.UP, deg_to_rad(turn))
	var pel := yaw * Basis.from_euler(Vector3(deg_to_rad(p["lean"].x), 0, deg_to_rad(p["lean"].y)))
	var hip: Vector3 = p["hip"]
	hip = _rest["pelvis"].origin + yaw * Vector3(hip.x, 0, hip.z) + Vector3(0, hip.y, 0)
	var feet := {}
	for s in ["l", "r"]:   # nicht höher stehen, als die Beine reichen
		var f: Vector3 = yaw * p["foot_" + s]
		var joint: Vector3 = pel * (_rest["thigh_" + s].origin - _rest["pelvis"].origin)
		var flat := Vector2(f.x - hip.x - joint.x, f.z - hip.z - joint.z).length()
		if f.y < 0.25:
			hip.y = minf(hip.y, f.y + sqrt(maxf(0.82 * 0.82 - flat * flat, 0.09)) - joint.y)
		feet[s] = f
	var spine := {}
	var d := pel
	var at := hip
	var last := "pelvis"
	for i in 3:
		var n := "spine_0%d" % (i + 1)
		at += d * (_rest[n].origin - _rest[last].origin)
		d = d * Basis(Vector3.UP, deg_to_rad(twist / 3.0)) * Basis(Vector3.RIGHT, deg_to_rad(p["bend"] / 3.0))
		spine[n] = d
		last = n
	var frame := Basis(Vector3.UP, deg_to_rad(turn + side))
	var h: Vector3 = p["hand"]
	var a := deg_to_rad(h.x)
	var drop: float = hip.y - _rest["pelvis"].origin.y
	var hand := frame * Vector3(sin(a) * h.y, 0, cos(a) * h.y) + Vector3(hip.x, h.z + drop, hip.z)
	var shoulder: Vector3 = at + d * (_rest["upperarm_r"].origin - _rest["spine_03"].origin)
	hand = shoulder + (hand - shoulder).limit_length(0.53)
	var el := deg_to_rad(p["staff"].y)
	el = maxf(el, -asin(clampf((hand.y - 0.05) / TIP, -1.0, 1.0)))   # die Spitze bleibt über dem Boden
	var az := deg_to_rad(p["staff"].x)
	var dir := frame * Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el))
	return {"pel": pel, "hip": hip, "feet": feet, "yaw": yaw, "spine": spine, "chest": d, "chest_at": at, "grip": hand, "dir": dir, "facing": turn + twist}


func _apply(p: Dictionary, delta: float) -> void:
	var sk := get_skeleton()
	var b := _body(p)
	var g := {}   # Knochen → neue Lage im Figurraum
	var legs := weight * (1.0 - run)
	g["pelvis"] = Transform3D(b["pel"] * _rest["pelvis"].basis, b["hip"])
	var above := "pelvis"
	for n in ["spine_01", "spine_02", "spine_03"]:
		g[n] = Transform3D(b["spine"][n] * _rest[n].basis, g[above] * (_rest[above].affine_inverse() * _rest[n].origin))
		above = n
	# Kopf bleibt beim Gegner; beim Wirbel reißt er wie bei einem Tänzer herum
	var want := clampf(-_near(b["facing"], 0.0), -65.0, 65.0)
	_look = lerpf(_look, want, 1.0 - exp(-22.0 * delta))
	var nod := deg_to_rad(-p["bend"] * 0.35)
	for n in ["neck_01", "Head"]:
		var turned: Basis = b["chest"] * Basis(Vector3.UP, deg_to_rad(_look * (0.4 if n == "neck_01" else 1.0))) * Basis(Vector3.RIGHT, nod * (1.0 if n == "neck_01" else 2.0))
		g[n] = Transform3D(turned * _rest[n].basis, g[above] * (_rest[above].affine_inverse() * _rest[n].origin))
		above = n
	for s in ["l", "r"]:
		var out := 1.0 if s == "l" else -1.0
		g["clavicle_" + s] = g["spine_03"] * (_rest["spine_03"].affine_inverse() * _rest["clavicle_" + s])
		var arm: Vector3 = g["clavicle_" + s] * (_rest["clavicle_" + s].affine_inverse() * _rest["upperarm_" + s].origin)
		var dir: Vector3 = b["dir"]
		var fore: Vector3 = b["grip"]
		var hold := dir
		if s == "l":   # linke Hand: am Stab oder als Gegengewicht auf der anderen Seite ausgestreckt
			var across: Vector3 = fore - b["chest_at"]
			var free: Vector3 = b["chest_at"] + b["chest"] * Vector3(0.42, -0.22, 0.05) - Vector3(across.x, 0, across.z) * 0.35
			fore = free.lerp(fore + dir * Figur.STAFF_GRIP, p["two"])
			hold = (b["chest"] * Vector3(0, 0.3, 1.0)).normalized().slerp(dir, p["two"])
		var pole: Vector3 = b["chest"] * Vector3(out * 0.7, -0.7, -0.35)
		var reach := (fore - arm).normalized()
		var palm := (reach - hold * reach.dot(hold) + pole * -0.15).slide(hold).normalized()
		_limb(g, ["upperarm_" + s, "lowerarm_" + s, "hand_" + s], arm, fore - palm * 0.09, pole)
		g["hand_" + s] = Transform3D(Basis(palm.cross(hold), palm, hold), g["hand_" + s].origin)
		var foot: Vector3 = b["feet"][s]
		var hip: Vector3 = g["pelvis"] * (_rest["pelvis"].affine_inverse() * _rest["thigh_" + s].origin)
		var toe: Basis = b["yaw"] * Basis(Vector3.UP, deg_to_rad(18.0 * out))
		_limb(g, ["thigh_" + s, "calf_" + s, "foot_" + s], hip, foot, toe * Vector3(0, 0.15, 1))
		var lift := clampf((foot.y - 0.1) * 260.0, 0.0, 55.0)   # angehoben: Ferse hoch, Zehen nach unten
		g["foot_" + s] = Transform3D(toe * Basis(Vector3.RIGHT, deg_to_rad(lift)) * _rest["foot_" + s].basis, g["foot_" + s].origin)
	for n in g:
		var i: int = _b[n]
		var par := sk.get_bone_parent(i)
		var up: Basis = sk.get_bone_global_rest(par).basis
		for q in g:
			if _b[q] == par:
				up = g[q].basis
		if n == "spine_01":   # der Rumpf hält seine Richtung, auch wenn das Becken beim Laufen wippt
			up = sk.get_bone_global_pose(par).basis
		var w := weight
		if n in ["pelvis", "thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r"]:
			w = legs
		var now := sk.get_bone_pose_rotation(i)
		if n == "pelvis":
			var spun := now
			if _spin and run > 0.0:   # Wirbel im Laufen: Beine drehen mit
				spun = (up.inverse() * Basis(Vector3.UP, deg_to_rad(p["turn"])) * up).get_rotation_quaternion() * now
				now = now.slerp(spun, weight)
			var to: Vector3 = sk.get_bone_global_rest(par).affine_inverse() * g[n].origin
			sk.set_bone_pose_position(i, sk.get_bone_pose_position(i).lerp(to, w))
		sk.set_bone_pose_rotation(i, now.slerp((up.inverse() * g[n].basis).get_rotation_quaternion(), w))


## Zwei-Knochen-IK: von `from` nach `to`, das Gelenk zeigt zu `pole`. Alle Glieder beugen sich zur eigenen +Z-Seite.
func _limb(g: Dictionary, names: Array, from: Vector3, to: Vector3, pole: Vector3) -> void:
	var l1: float = _rest[names[0]].origin.distance_to(_rest[names[1]].origin)
	var l2: float = _rest[names[1]].origin.distance_to(_rest[names[2]].origin)
	var d := clampf(from.distance_to(to), 0.12, (l1 + l2) * 0.995)
	var dir := (to - from).normalized()
	var side := pole.slide(dir).normalized()
	var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var joint := from + dir * x + side * sqrt(maxf(l1 * l1 - x * x, 0.0))
	var end := from + dir * d
	for k in 2:
		var a := from if k == 0 else joint
		var y := ((joint if k == 0 else end) - a).normalized()
		var z := (-side).slide(y).normalized()
		g[names[k]] = Transform3D(Basis(y.cross(z), y, z), a)
	g[names[2]] = Transform3D(Basis(), end)


## Schmierspur der Stabspitze (beide Vorbilder): gezackte Sichel aus Asche mit heißer Vorderkante, nur bei schnellen Hieben.
class StaffTrail extends MeshInstance3D:
	const LIFE := 0.1
	const FAST := 11.0   # m/s, ab da zieht die Spitze eine Spur
	var _pts := []       # [innen, außen, Zeit, Stärke]
	var _im := ImmediateMesh.new()

	func _ready() -> void:
		top_level = true
		mesh = _im
		material_override = AshFx.material(preload("res://shaders/stab_spur.gdshader"), 2)
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func add(inner: Vector3, outer: Vector3, t: float, power: float) -> void:
		var s := 0.0
		if not _pts.is_empty():
			s = _pts[-1][1].distance_to(outer) / maxf(t - _pts[-1][2], 0.001)
		_pts.append([inner, outer, t, smoothstep(FAST, FAST * 1.8, s) * power])

	func draw(t: float) -> void:
		while not _pts.is_empty() and t - _pts[0][2] > LIFE:
			_pts.pop_front()
		_im.clear_surfaces()
		global_transform = Transform3D()
		if _pts.size() < 3 or _pts.all(func(p: Array) -> bool: return p[3] < 0.02):
			return
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for p in _pts:
			var age: float = (t - p[2]) / LIFE
			for v in 2:
				_im.surface_set_uv(Vector2(age, v))
				_im.surface_set_color(Color(1, 1, 1, p[3]))
				_im.surface_add_vertex(p[v])
		_im.surface_end()
