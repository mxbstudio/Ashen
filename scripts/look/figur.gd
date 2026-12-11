## 42. Chat (Max: Bewegungsketten wie Riven): Figur mit Skelett und echten Animationen.
## Quelle: Quaternius „Universal Animation Library 2“ (CC0), Gliederpuppe; nur benötigte Animationen behalten
## (tools/look/figur_kuerzen.py). Gehen/Laufen/Rolle aus Teil 1 der Bibliothek (bewegung.glb, ohne Mesh – die Spuren
## werden beim Laden aufs Skelett der Puppe umgehängt). Schwerthiebe A → B → C als Kette: Eingabe während eines Hiebs wird gemerkt (ein Platz),
## der nächste Hieb schließt nahtlos an. Ohne Folge-Eingabe spielt der Ausklang (…_Rec), währenddessen geht die Kette
## noch weiter; danach beginnt sie wieder bei A.
class_name Figur
extends RefCounted

signal struck(stage: int)          # ein Hieb beginnt (1–3) – hier setzt der Held nach

const HITS := ["Sword_Regular_A", "Sword_Regular_B", "Sword_Regular_C"]
const RECS := ["Sword_Regular_A_Rec", "Sword_Regular_B_Rec", ""]   # C hat den Ausklang schon drin
const BLEND := 0.08

var root: Node3D
var anim: AnimationPlayer
var stage := 0                     # zuletzt gespielter Hieb (0 = keine Kette)
var _left := 0.0                   # s bis der laufende Hieb/Ausklang endet
var _in_hit := false
var _queued := false


static func make(parent: Node3D) -> Figur:
	var f := Figur.new()
	f.root = (load("res://assets/look/figur/puppe.glb") as PackedScene).instantiate()
	parent.add_child(f.root)
	f.anim = f.root.find_children("*", "AnimationPlayer", true, false)[0]
	var lib := f.anim.get_animation_library("")
	var more := (load("res://assets/look/figur/bewegung.glb") as PackedScene).instantiate()
	var ap: AnimationPlayer = more.find_children("*", "AnimationPlayer", true, false)[0]
	for n in ap.get_animation_list():
		var a := ap.get_animation(n).duplicate() as Animation
		for i in a.get_track_count():   # „Armature/root/pelvis/…/hand_r“ → „Armature/Skeleton3D:hand_r“
			var path := str(a.track_get_path(i))
			a.track_set_path(i, NodePath("Armature/Skeleton3D:" + path.get_slice("/", path.get_slice_count("/") - 1)))
		lib.add_animation(n, a)
	more.free()
	f.anim.play("Idle_Lantern")
	return f


## Angriff gedrückt: startet die Kette oder merkt den nächsten Hieb vor.
func strike() -> void:
	if _in_hit:
		_queued = true
	else:
		_next()


func _next() -> void:
	stage = stage % 3 + 1
	_queued = false
	_in_hit = true
	anim.play(HITS[stage - 1], BLEND)
	_left = anim.current_animation_length - BLEND   # nächster Hieb blendet schon über das Ende (fließend)
	struck.emit(stage)


## speed: aktuelles Tempo (m/s) – ohne laufenden Hieb: Stehen, Gehen oder Laufen.
func update(delta: float, speed: float) -> void:
	if _left > 0.0 and not _in_hit and speed >= 0.3:
		_left = 0.0   # Loslaufen bricht den Ausklang ab, die Kette beginnt wieder bei A
		stage = 0
	if _left <= 0.0:
		var want := "Idle_Lantern" if speed < 0.3 else ("Walk" if speed < 2.5 else "Jog_Fwd")
		if anim.current_animation != want:
			anim.play(want, 0.15)
		if want != "Idle_Lantern":
			anim.speed_scale = speed / (1.6 if want == "Walk" else 4.0)   # Füße rutschen nicht
		else:
			anim.speed_scale = 1.0
		return
	anim.speed_scale = 1.0
	_left -= delta
	if _left > 0.0:
		return
	if _in_hit and _queued:
		_next()
	elif _in_hit and RECS[stage - 1] != "":
		_in_hit = false
		anim.play(RECS[stage - 1], BLEND)
		_left = anim.current_animation_length
	else:
		_in_hit = false
		stage = 0


func attacking() -> bool:
	return _in_hit
