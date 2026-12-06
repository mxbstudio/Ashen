## Stilprobe Grafik (26. Chat): Modelle aus den freien KayKit-Paketen (Kay Lousberg, CC0) laden und animieren.
## Liegen in res://assets/kaykit/ (gekürzt: nur die Animationen, die das Spiel braucht).
## An/aus im Werte-Menü „Ansicht → Grafik: KayKit-Stilprobe“ (Config.kaykit). Gegner nehmen die Einstellung beim
## Erscheinen, der Held sofort.
class_name KayKit
extends RefCounted

const DIR := "res://assets/kaykit/"
## Animationen, die in Schleife laufen (die übrigen spielen einmal und gehen dann zurück).
const LOOPS := ["Idle", "Idle_Combat", "Running_A", "Walking_A", "Walking_D_Skeletons", "Blocking"]
## Aschen-Look: Farben der Pakete gedämpft (KayKit ist von Haus aus recht bunt).
const ASH_TINT := Color(0.78, 0.74, 0.7)

static var _cache := {}

var root: Node3D
var player: AnimationPlayer
var skeleton: Skeleton3D
var mats: Array[StandardMaterial3D] = []   # eigene Kopien (Gegner färben sie bei Treffern/Brennen um)
var _loop := ""
var _action_t := 0.0


static func scene(file: String) -> PackedScene:
	if not _cache.has(file):
		_cache[file] = load(DIR + file + ".glb")
	return _cache[file]


## Ein Modell unter `parent` hängen. own_mats: Materialien kopieren (für Umfärben pro Figur).
static func make(parent: Node3D, file: String, scale: float, own_mats := false, tint := ASH_TINT) -> KayKit:
	var k := KayKit.new()
	k.root = scene(file).instantiate()
	k.root.scale = Vector3.ONE * scale
	parent.add_child(k.root)
	for mi in k.root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(s) as StandardMaterial3D
			if src == null:
				continue
			var mat: StandardMaterial3D = src.duplicate() if own_mats else _tinted(src, tint)
			if own_mats:
				mat.albedo_color = tint
				mat.roughness = 1.0
				mat.metallic_specular = 0.2
				mat.emission_enabled = true          # Aufblitzen bei Treffern, Glühen beim Brennen
				mat.emission = Color.BLACK
				k.mats.append(mat)
			m.set_surface_override_material(s, mat)
	var aps := k.root.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		k.player = aps[0]
		for n in LOOPS:
			if k.player.has_animation(n):
				k.player.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	var sks := k.root.find_children("*", "Skeleton3D", true, false)
	if sks.size() > 0:
		k.skeleton = sks[0]
	return k


## Gemeinsame, abgedunkelte Materialkopie (eine pro Ursprungsmaterial – spart Zeichenaufrufe).
static var _tint_cache := {}
static func _tinted(src: StandardMaterial3D, tint: Color) -> StandardMaterial3D:
	var key := [src.get_instance_id(), tint]
	if not _tint_cache.has(key):
		var m := src.duplicate() as StandardMaterial3D
		m.albedo_color = tint
		m.roughness = 1.0
		m.metallic_specular = 0.2
		_tint_cache[key] = m
	return _tint_cache[key]


## Ein Teil (Waffe, Schild) an einen Knochen hängen, z. B. "handslot.r".
func attach(file: String, bone: String, scale := 1.0) -> Node3D:
	if skeleton == null:
		return null
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skeleton.add_child(ba)
	var part := KayKit.make(ba, file, scale, not mats.is_empty())
	mats.append_array(part.mats)
	return part.root


## Dauer-Animation (Laufen, Stehen). Läuft gerade eine einmalige (Schlag), wird danach hierhin gewechselt.
func loop(anim: String, speed := 1.0) -> void:
	if player == null or not player.has_animation(anim):
		return
	if _action_t > 0.0:
		_loop = anim
		return
	if _loop != anim or player.current_animation != anim:
		_loop = anim
		player.play(anim, 0.15)
	player.speed_scale = speed


## Einmalige Animation (Schlag, Wurf, Treffer). Danach geht es mit der Dauer-Animation weiter.
func action(anim: String, speed := 1.0) -> void:
	if player == null or not player.has_animation(anim):
		return
	player.play(anim, 0.08)
	player.speed_scale = speed
	_action_t = player.get_animation(anim).length / maxf(speed, 0.01)


## Jedes Bild aufrufen: Laufen/Stehen nach Tempo wählen.
func update(delta: float, move_speed: float, walk: String, run: String, idle: String, run_from := 3.0, anim_speed_ref := 0.0) -> void:
	if player == null:
		return
	if _action_t > 0.0:
		_action_t -= delta
		if _action_t > 0.0:
			return
		player.speed_scale = 1.0
		var back := _loop if _loop != "" else idle
		_loop = ""
		loop(back)
		return
	if move_speed < 0.3:
		loop(idle)
	elif move_speed >= run_from or walk == "":
		loop(run, clampf(move_speed / anim_speed_ref, 0.6, 1.8) if anim_speed_ref > 0.0 else 1.0)
	else:
		loop(walk, clampf(move_speed / (run_from * 0.6), 0.6, 1.6))


func busy() -> bool:
	return _action_t > 0.0
