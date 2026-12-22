## 27. Chat (Wunsch Max): Modelle aus Blender (tools/blender, assets/models/*.glb) – aus starren Teilen
## (Rumpf, Kopf, ArmL/ArmR, BeinL/BeinR, Waffe, Laterne …), die hier im Code bewegt werden: Pendeln beim Laufen,
## Ausholen/Zuschlagen, Zucken bei Treffern. Kein Skelett – einfacher und schneller am Handy.
class_name BlenderModel
extends RefCounted

var root: Node3D
var parts := {}                    # Name -> MeshInstance3D
var _rest := {}                    # Name -> Basis (Ruhelage)
var mats: Array[StandardMaterial3D] = []
var _phase := 0.0
var _act := ""
var _act_t := 0.0
var _act_len := 1.0
var _hit_t := 0.0
var _move := 0.0                   # 0 … 1: wie stark gerade gelaufen wird (geglättet)

static var _cache := {}


## Lädt assets/models/<file>.glb unter `parent`. carry: Teil -> Arm, an den es gehängt wird (bewegt sich mit).
static func make(parent: Node3D, file: String, scale := 1.0, carry := {}) -> BlenderModel:
	var bm := BlenderModel.new()
	if not _cache.has(file):
		_cache[file] = load("res://assets/models/%s.glb" % file)
	var ps: PackedScene = _cache[file]
	bm.root = ps.instantiate()
	bm.root.scale = Vector3.ONE * scale
	parent.add_child(bm.root)
	for n in bm.root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var key := String(mi.name).get_slice(".", 0).get_slice("_", 0)
		bm.parts[key] = mi
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m is StandardMaterial3D:
				var d := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				d.vertex_color_use_as_albedo = not d.emission_enabled   # Schmutz/Asche aus Blender; Glut bleibt rein
				if d.emission_enabled:   # Blender rechnet Glut viel heller – hier nur glimmen lassen
					d.emission_energy_multiplier = minf(d.emission_energy_multiplier, 1.0) * 0.8
				mi.set_surface_override_material(i, d)
				bm.mats.append(d)
	for k in carry:
		if bm.parts.has(k) and bm.parts.has(carry[k]):
			bm.parts[k].reparent(bm.parts[carry[k]], true)
	for k in bm.parts:
		bm._rest[k] = bm.parts[k].transform.basis
	return bm


## Einmalige Bewegung: "attack" (rechter Arm schlägt), "smash" (beide Arme), "cast" (linker Arm hoch).
func action(kind: String, length := 0.45) -> void:
	_act = kind
	_act_len = maxf(length, 0.05)
	_act_t = _act_len


## Treffer: kurzes Zurückzucken.
func hit() -> void:
	_hit_t = 0.22


## Jedes Bild: speed = aktuelle Geschwindigkeit (m/s), full = Tempo, bei dem voll ausgeschritten wird.
func update(delta: float, speed: float, full: float) -> void:
	_move = move_toward(_move, clampf(speed / maxf(full, 0.1), 0.0, 1.0), delta * 4.0)
	_phase += delta * (2.0 + 7.0 * _move)
	var swing := sin(_phase) * 0.55 * _move
	_pose("BeinL", swing)
	_pose("BeinR", -swing)
	var al := -swing * 0.6
	var ar := swing * 0.6
	if _act_t > 0.0:
		_act_t -= delta
		var k := 1.0 - _act_t / _act_len            # 0 … 1
		var up := sin(k * PI)                         # hoch und wieder runter
		match _act:
			"attack": ar = -2.0 * up
			"smash":
				al = -2.4 * up
				ar = -2.4 * up
			"cast": al = -0.6 * up
			"windup":                                   # Verlorener holt aus und bleibt oben
				al = -2.7 * (1.0 - pow(1.0 - k, 3.0))   # schnell hoch, dann langsam sinkend halten
				ar = al
	_pose("ArmL", al)
	_pose("ArmR", ar)
	# Rumpf/Kopf: leichtes Atmen, beim Gehen ein wenig Wippen, bei Treffern Zucken
	var breath := sin(_phase * 0.35) * 0.02
	var flinch := 0.0
	if _hit_t > 0.0:
		_hit_t -= delta
		flinch = -0.25 * sin((1.0 - _hit_t / 0.22) * PI)
	root.rotation.x = flinch + absf(swing) * 0.05
	if parts.has("Kopf"):
		_pose("Kopf", breath * 2.0)


func windup_end() -> void:
	if _act == "windup":
		_act = "smash"
		_act_len = 0.35
		_act_t = 0.35 * 0.5   # direkt aus der Höhe herunter


func _pose(part: String, ang: float) -> void:
	if parts.has(part):
		parts[part].transform.basis = _rest[part] * Basis(Vector3.RIGHT, ang)


static var _crate: ArrayMesh = null
static var _crate_wood := -1


## 27. Chat: Kiste „verkohlt“ als ein einzelnes Mesh (für MultiMesh am Lagerplatz und die Last der Träger).
## Die Bretter (Fläche crate_wood()) bekommen die Farbe des Guts, Kohle/Eisen/Glut bleiben, wie sie sind.
## Maße: 0,74 × 0,55 × 0,52 m, Ursprung unten in der Mitte.
static func crate_mesh() -> ArrayMesh:
	if _crate:
		return _crate
	var ps: PackedScene = load("res://assets/models/kiste_b.glb")
	var inst := ps.instantiate()
	var mi := inst.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	_crate = mi.mesh.duplicate() as ArrayMesh
	for i in _crate.get_surface_count():
		var m := _crate.surface_get_material(i)
		if not m is StandardMaterial3D:
			continue
		var d := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
		if d.resource_name.contains("Holz"):
			_crate_wood = i
			d.vertex_color_use_as_albedo = true   # Farbe des Guts (MultiMesh-Farbe) × Schmutz
			d.albedo_color = Color(0.6, 0.6, 0.6)
		else:
			d.vertex_color_use_as_albedo = false  # sonst würde die Gut-Farbe auch Kohle und Eisen färben
			if d.emission_enabled:
				d.emission = Color(1.0, 0.25, 0.04)
				d.emission_energy_multiplier = 0.3   # glimmt nur – viele Kisten nebeneinander
		_crate.surface_set_material(i, d)
	inst.free()
	return _crate


static func crate_wood() -> int:
	crate_mesh()
	return _crate_wood
