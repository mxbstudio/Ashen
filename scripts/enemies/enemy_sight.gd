## Sicht: Was sieht der Hüter von diesem Gegner? (hängt als Kind an jedem Gegner)
## - VOLL: der Gegner steht im Licht (Feuer, Tag) oder im Kreis der Heldenlaterne
##         – 19.12. (Max, wie bei Diablo): keine Sichtlinie mehr, Bäume/Felsen/Mauern verdecken nichts; wer im
##         Laternenkreis im Schatten steht, wird über der Dunkelheit gezeichnet
## - AUGEN: im Dunkeln, aber ganz nah (Config.eyes_range) -> kurz aufblitzende Augen (dreizehnter Chat)
## - NICHTS: im Dunkeln oder zu weit weg
## - 37. Chat (Max): Wer den Helden trifft, bleibt Config.attacker_reveal s sichtbar – auch hinter ihm und im Dunkeln.
##   39. Chat (Max): ganz normal (keine rote Silhouette mehr) und als Ziel für die Angriffe (combat.nearest_enemies) –
##   gezeichnet mit einer Kopie seiner Materialien, die nach der Dunkelheits-Maske kommt.
## Geprüft wird nur ein paar Mal pro Sekunde (spart Leistung im Browser).
extends Node

enum Seen { NOTHING, EYES, FULL }

const CHECK_INTERVAL := 0.15
static var _front_mats := {}       # Material -> Kopie, die nach der Dunkelheits-Maske gezeichnet wird

var seen := Seen.FULL
var _ghost := false                # nur wegen eines Treffers sichtbar (über der Dunkelheit gezeichnet)
var _hidden := false               # etwas steht davor: Umriss (look/umriss.gd)
var _t := 0.0
var _phase := randf() * 3.0
@onready var enemy: Node3D = get_parent()


func _ready() -> void:
	_t = randf() * CHECK_INTERVAL   # nicht alle Gegner im selben Bild prüfen


func _process(delta: float) -> void:
	if not enemy.is_alive():
		return   # 60. Chat: zerfällt gerade zu Asche – Materialien nicht mehr tauschen
	_t -= delta
	if _t > 0.0:
		return
	_t = CHECK_INTERVAL
	var now := _evaluate()
	var ghost: bool = now != Seen.FULL and enemy.revealed_until > Time.get_ticks_msec() / 1000.0 \
		or now == Seen.FULL and Lights.in_hero_lantern(enemy.global_position) and Lights.light_level(enemy.global_position) <= 0.0
	if ghost:
		now = Seen.FULL
	var hidden: bool = now == Seen.FULL and Umriss.hidden(enemy.global_position)
	if now != seen or ghost != _ghost or hidden != _hidden:
		seen = now
		_hidden = hidden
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
		return Seen.FULL   # im Licht eines Feuers/einer Fackel
	var d := Vector2(pos.x - player.global_position.x, pos.z - player.global_position.z).length()
	if d > Config.sight_range:
		return Seen.NOTHING
	if Lights.hero_can_see(pos, player):
		return Seen.FULL
	# Dunkelheit (dreizehnter Chat): nur ganz nah blitzen kurz die Augen auf
	if d <= Config.eyes_range and _blink():
		return Seen.EYES
	return Seen.NOTHING


## Augen im Dunkeln: mal offen, mal zu (jeder Gegner in eigenem Takt).
func _blink() -> bool:
	return fmod(Time.get_ticks_msec() / 1000.0 + _phase, 2.6) < 1.5


## Körper bzw. nur die Augen zeigen.
func _apply() -> void:
	enemy.set_meta("seen", seen == Seen.FULL)   # darkness.gd: nur um ihn öffnet sich der Nebel
	for c in enemy.model.get_children():
		if c is Node3D:
			var eye: bool = enemy._eye_nodes.has(c)   # die Körper haben eigene glühende Augen, die Kugeln nur fürs Dunkel
			c.visible = seen == (Seen.EYES if eye else Seen.FULL)
	for m in enemy.model.find_children("*", "MeshInstance3D", true, false):
		_front(m, _ghost and Lights.below)   # über Tage hebt ihn die Aschewelt aus dem Nebel
	Umriss.put(enemy.model, Umriss.ENEMY, _hidden, enemy.rim)
	for e in enemy._eye_nodes:
		e.scale = Vector3.ONE * (2.2 if seen == Seen.EYES else 1.0)   # im Dunkeln größer, damit man sie am Handy erkennt
	if seen != Seen.FULL:
		enemy._hp_bar.visible = false
	else:
		enemy._hp_bar.set_fraction(enemy.hp / enemy.max_hp)


## Materialien gegen Kopien tauschen, die nach der Dunkelheits-Maske (MIN + 1) gezeichnet werden – wie die Augen.
## Die eigenen Materialien merkt sich das Mesh (Meta "rv") und bekommt sie danach zurück.
static func _front(m: MeshInstance3D, on: bool) -> void:
	if on == m.has_meta("rv"):
		return
	var n := m.get_surface_override_material_count()
	if not on:
		var orig: Array = m.get_meta("rv")
		m.material_override = orig[0]
		for i in mini(n, orig.size() - 1):   # die Spur eines Stabes hat mal eine Fläche, mal keine
			m.set_surface_override_material(i, orig[i + 1])
		m.remove_meta("rv")
		return
	var orig := [m.material_override]
	for i in n:
		orig.append(m.get_surface_override_material(i))
	m.set_meta("rv", orig)
	if m.material_override:
		m.material_override = _front_mat(m.material_override)
		return
	for i in n:
		var base: Material = orig[i + 1] if orig[i + 1] else m.mesh.surface_get_material(i)
		if base:
			m.set_surface_override_material(i, _front_mat(base))


static func _front_mat(base: Material) -> Material:
	if not base is BaseMaterial3D:
		return base
	if not _front_mats.has(base):
		var d := (base as BaseMaterial3D).duplicate() as BaseMaterial3D
		if d.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		d.render_priority = Material.RENDER_PRIORITY_MIN + 3
		_front_mats[base] = d
	return _front_mats[base]
