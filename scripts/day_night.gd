## Tag und Nacht sichtbar machen (v0.5).
## Liest die Uhr der Festung (fortress.night(): 0 = Tag, 1 = Nacht), meldet den Nacht-Anteil an Lights.night
## (Gegner, Nachschub, Wahnsinn richten sich danach) und blendet Umgebungslicht, Mond/Sonne und Hintergrund über.
## Der Tag bleibt ein fahler Aschetag – Feuer und Laterne sollen weiter zählen.
extends Node

@export var fortress: Node3D
@export var environment: Environment
@export var sky_light: DirectionalLight3D

# Tag: fahles, warmgraues Licht durch die Asche
const DAY_AMBIENT := Color(0.58, 0.55, 0.5)
const DAY_AMBIENT_ENERGY := 0.6
const DAY_SUN := Color(0.95, 0.86, 0.72)
const DAY_SUN_ENERGY := 0.55
const DAY_BG := Color(0.07, 0.065, 0.06)
# Dämmerung: ein Hauch Glut am Himmel (stärkste Tönung bei halber Nacht)
const DUSK_TINT := Color(0.75, 0.45, 0.35)
# Nacht: dunkler als bisher, kaltes Mondlicht
const NIGHT_AMBIENT := Color(0.25, 0.28, 0.45)
const NIGHT_AMBIENT_ENERGY := 0.2
const NIGHT_MOON := Color(0.5, 0.56, 0.82)
const NIGHT_MOON_ENERGY := 0.1
const NIGHT_BG := Color(0.005, 0.005, 0.01)

const READABLE_LIGHT := 1.8   # 39. Chat: Grundlicht mal so viel, wenn „lesbar“ an ist

var _lit_t := 0.0   # 45. Chat: Fenster/Laternen alle 0,5 s prüfen
var _shown := -1.0   # angezeigter Nacht-Anteil (gleitet weich nach, z. B. nach dem Zeitsprung beim Tod)


func _process(delta: float) -> void:
	if fortress == null:
		return
	var target: float = fortress.night()
	if _shown < 0.0:
		_shown = target
	else:
		_shown = move_toward(_shown, target, delta * 0.5)   # höchstens ganz Tag → Nacht in 2 s
	Lights.night = target
	_apply(_shown)
	_lit_t -= delta
	if _lit_t <= 0.0:
		_lit_t = 0.5
		_update_lit()


## 45. Chat (Max): Fenster, Laternen und Feuer der Gebäude leuchten, wenn es dunkel ist und jemand drin ist – also ein
## Bewohner am Gebäude stillsteht (arbeitet, betet, isst, schläft vor seinem Haus). Vorbeigehende zählen nicht.
func _update_lit() -> void:
	Lights.glows.assign(Lights.glows.filter(is_instance_valid))   # abgerissene/umgebaute Gebäude
	var here: Array[Vector3] = []
	if Lights.night > 0.35:
		for r in get_tree().get_nodes_in_group("residents"):
			if r._path.is_empty():
				here.append(r.global_position)
	for b in get_tree().get_nodes_in_group("buildings") + get_tree().get_nodes_in_group("huts"):
		var look = b.get("look")
		if not is_instance_valid(look) or not look.has_meta("lit_r"):
			continue
		var c: Vector3 = look.global_position
		var rr: float = look.get_meta("lit_r") * look.global_basis.x.length()
		LookProp.set_lit(look, here.any(func(p): return Vector2(p.x - c.x, p.z - c.z).length() < rr))


func _apply(n: float) -> void:
	var dusk := 1.0 - absf(n - 0.5) * 2.0   # 0 am Tag und in der Nacht, 1 mitten in der Dämmerung
	# 39. Chat (Max: „lesbarer“): mehr Grundlicht, nachts kühl-blau statt fast schwarz; Randlicht an den Figuren
	var r: bool = Config.readable
	Lights.rim_material().set_shader_parameter("strength", Config.readable_rim * (1.0 + 0.4 * n) if r else 0.0)
	if environment:
		var amb := DAY_AMBIENT.lerp(NIGHT_AMBIENT, n)
		environment.ambient_light_color = amb.lerp(amb * DUSK_TINT * 1.4, dusk * 0.5)
		environment.ambient_light_energy = lerpf(DAY_AMBIENT_ENERGY, NIGHT_AMBIENT_ENERGY, n) * (READABLE_LIGHT if r else 1.0)
		environment.background_color = DAY_BG.lerp(NIGHT_BG, n).lerp(Color(0.09, 0.04, 0.03), dusk * 0.6)
	if sky_light:
		sky_light.light_color = DAY_SUN.lerp(NIGHT_MOON, n).lerp(Color(1.0, 0.55, 0.35), dusk * 0.6)
		sky_light.light_energy = lerpf(DAY_SUN_ENERGY, NIGHT_MOON_ENERGY * (3.0 if r else 1.0), n) * (1.25 if r else 1.0)
