## Sicht: Was sieht der Hüter von diesem Gegner? (hängt als Kind an jedem Gegner)
## - VOLL: freie Sicht vom Hüter UND der Gegner steht im Licht (oder ganz nah)
##         – oder er steht im Licht eines Feuers/einer Fackel/Feuerstelle (dort wachen die Bewohner)
## - AUGEN: freie Sicht, im Dunkeln, aber ganz nah (Config.eyes_range) -> kurz aufblitzende Augen (dreizehnter Chat)
## - NICHTS: etwas ist im Weg (Baum, Fels, Mauer) oder er ist zu weit weg
## - 37. Chat (Max): Wer den Helden trifft, bleibt Config.attacker_reveal s sichtbar – auch hinter ihm und im Dunkeln,
##   dann als rote Silhouette über der Dunkelheits-Maske.
## Geprüft wird nur ein paar Mal pro Sekunde (spart Leistung im Browser).
extends Node

enum Seen { NOTHING, EYES, FULL }

const CHECK_INTERVAL := 0.15
static var _ghost_mat: StandardMaterial3D

var seen := Seen.FULL
var _ghost := false                # nur wegen eines Treffers sichtbar (Silhouette über der Dunkelheit)
var _t := 0.0
var _phase := randf() * 3.0
@onready var enemy: Node3D = get_parent()


func _ready() -> void:
	_t = randf() * CHECK_INTERVAL   # nicht alle Gegner im selben Bild prüfen


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = CHECK_INTERVAL
	var now := _evaluate()
	var ghost: bool = now != Seen.FULL and enemy.revealed_until > Time.get_ticks_msec() / 1000.0
	if ghost:
		now = Seen.FULL
	if now != seen or ghost != _ghost:
		seen = now
		_ghost = ghost
		_apply()
	elif seen != Seen.FULL:
		enemy._hp_bar.visible = false   # der Lebensbalken schaltet sich bei Treffern sonst wieder ein


func _evaluate() -> Seen:
	if not Config.sight_enabled or enemy.get("siege_marked"):
		return Seen.FULL   # 23. Chat: die letzten Angreifer einer Belagerung sieht man immer (roter Pfeil führt hin)
	var pos: Vector3 = enemy.global_position
	var player := enemy.player as Node3D
	if player == null or not is_instance_valid(player):
		return Seen.FULL if Lights.fixed_light_at(pos) != null else Seen.NOTHING
	if Lights.fixed_light_at(pos) != null and Lights.hero_can_see(pos, player):
		return Seen.FULL   # im Licht eines Feuers/einer Fackel – aber nur im Blickfeld (vierzehnter Chat)
	var d := Vector2(pos.x - player.global_position.x, pos.z - player.global_position.z).length()
	if d > Config.sight_range:
		return Seen.NOTHING
	if not player.combat.has_line_of_sight(enemy):
		return Seen.NOTHING
	if Lights.hero_can_see(pos, player):
		return Seen.FULL
	# Dunkelheit (dreizehnter Chat): nur ganz nah blitzen kurz die Augen auf – nur im Blickfeld (vierzehnter Chat)
	if d <= Config.eyes_range and _blink() \
			and Lights.in_hero_view(Vector2(pos.x - player.global_position.x, pos.z - player.global_position.z).normalized(), player):
		return Seen.EYES
	return Seen.NOTHING


## Augen im Dunkeln: mal offen, mal zu (jeder Gegner in eigenem Takt).
func _blink() -> bool:
	return fmod(Time.get_ticks_msec() / 1000.0 + _phase, 2.6) < 1.5


## Körper bzw. nur die Augen zeigen.
func _apply() -> void:
	for c in enemy.model.get_children():
		if c is Node3D:
			c.visible = seen == Seen.FULL or (seen == Seen.EYES and enemy._eye_nodes.has(c))
	for m in enemy.model.find_children("*", "MeshInstance3D", true, false):
		m.material_overlay = _ghost_material() if _ghost else null
	for e in enemy._eye_nodes:
		e.scale = Vector3.ONE * (2.2 if seen == Seen.EYES else 1.0)   # im Dunkeln größer, damit man sie am Handy erkennt
	if seen != Seen.FULL:
		enemy._hp_bar.visible = false
	else:
		enemy._hp_bar.set_fraction(enemy.hp / enemy.max_hp)


## Rote Silhouette, nach der Dunkelheits-Maske (MIN + 1) gezeichnet – wie die Augen.
static func _ghost_material() -> StandardMaterial3D:
	if _ghost_mat == null:
		_ghost_mat = StandardMaterial3D.new()
		_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ghost_mat.albedo_color = Color(0.9, 0.2, 0.12, 0.55)
		_ghost_mat.render_priority = Material.RENDER_PRIORITY_MIN + 3
	return _ghost_mat
