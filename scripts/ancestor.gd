## Der Geist des Ahnen (23.12., Max): in der Schicksalsnacht der getragenen Maske (Run.fate_night) tritt er aus der Asche,
## schwebt neben dem Helden und schlägt mit seinem Lieblings-Skill zu, bis der Morgen graut. Er hat kein Leben und keinen
## Körper: Gegner beachten ihn nicht, Mauern halten ihn nicht auf. Er trifft nur, was der Held auch sieht.
class_name Ancestor
extends Node3D

const Combat := preload("res://scripts/combat.gd")
const SWAP := {"ashstorm": "scythe", "seeds": "ember"}   # Sturm und Saat wirken über den Held-Kampf, er nimmt Verwandtes
const REACH := {"N": 2.0, "R": 2.0, "F": 5.0}            # m bis zum Ziel, je Art des Skills (SkillData.KIND)
const SEEK := 9.0                 # m um den Helden, in denen er Gegner sucht
const LOST := 18.0                # m: so weit zurück, dann erscheint er neu beim Helden
const WINDUP := 0.55

var player: Node3D
var fortress: Node
var skill := "sickle"
var mask := {}
var _look: AncestorFigure
var _form := 0.0
var _side := 1.0
var _cd := 2.0
var _hit := -1.0                  # s bis der Schlag trifft, < 0: keiner unterwegs
var _aim: Node3D


static func appear(parent: Node, fort: Node) -> void:
	var hero: Node3D = parent.get_tree().get_first_node_in_group("player")
	if hero == null or parent.get_tree().get_first_node_in_group("ancestor"):
		return
	var a := Ancestor.new()
	a.add_to_group("ancestor")
	a.player = hero
	a.fortress = fort
	a.mask = Run.mask if not Run.mask.is_empty() else {"id": 1.0 + Run.world_seed % 997, "skill": Run._top("kills")}   # von den Stelen (unmaking.gd): ein Namenloser
	a.skill = a.mask.get("skill", "sickle")
	a.skill = SWAP.get(a.skill, a.skill)
	if not SkillData.SKILL_FORMS.has(a.skill):
		a.skill = "sickle"
	parent.add_child(a)
	a._look = AncestorFigure.make(a, a.mask)
	a._place()


func _place() -> void:
	global_position = _beside()
	rotation.y = atan2(player.facing.x, player.facing.z)
	_form = 0.0
	_hit = -1.0
	_look.set_form(0.0, global_position.y)
	Sfx.play_at("omen", global_position, -8.0, 0.1)


## Sein Platz: schräg hinter dem Helden
func _beside() -> Vector3:
	var back: Vector3 = -player.facing
	return player.global_position + back.rotated(Vector3.UP, 1.1 * _side) * 1.9


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		queue_free()
		return
	var stay: bool = fortress.phase() == "night"
	_form = move_toward(_form, 1.0 if stay else 0.0, delta / 1.4)
	if not stay and _form <= 0.0:
		queue_free()
		return
	if _flat(player.global_position - global_position).length() > LOST:
		_side = -_side
		_place()
	var foe := _aim if _hit >= 0.0 and _alive(_aim) else _seek()
	var to := _flat(foe.global_position - global_position) if foe else Vector3.ZERO
	var goal := _beside()
	if foe:   # auf Schlagweite heran, sonst bleibt er stehen
		var near: float = REACH[SkillData.KIND[skill]] + foe.hit_radius
		goal = global_position if to.length() <= near else foe.global_position - to.normalized() * (near - 0.3)
	var way := _flat(goal - global_position)
	var pace := clampf(way.length() * 2.5, 0.0, Config.player_speed * 1.15) * (0.2 if _hit >= 0.0 else 1.0)
	if way.length() > 0.15:
		global_position += way.normalized() * minf(pace * delta, way.length())
	global_position.y = lerpf(global_position.y, player.global_position.y, 1.0 - exp(-6.0 * delta))
	var turn: Vector3 = to if foe else (way if way.length() > 0.6 else player.facing)
	rotation.y = lerp_angle(rotation.y, atan2(turn.x, turn.z), 1.0 - exp(-9.0 * delta))
	_strike_step(delta, foe, to.length())


func _process(_delta: float) -> void:
	_look.set_form(smoothstep(0.0, 1.0, _form), global_position.y)
	_look.position.y = 0.14 + 0.05 * sin(Time.get_ticks_msec() * 0.0019)
	_look.fig.update(0.0)   # er schwebt, die Beine gehen nicht


func _strike_step(delta: float, foe: Node3D, dist: float) -> void:
	_cd -= delta
	if _hit >= 0.0:
		_hit -= delta
		if _hit < 0.0:
			_strike()
	elif foe and _cd <= 0.0 and _form >= 1.0 and dist <= REACH[SkillData.KIND[skill]] + foe.hit_radius + 0.3:
		_aim = foe
		_hit = WINDUP
		_cd = Config.ancestor_interval
		_look.fig.art.windup(skill, WINDUP)


## Trifft die Waben der Grundform seines Skills (Karte I) wie ein Schlag des Helden, nur fahl und schwächer.
func _strike() -> void:
	var f := SkillData.base_form(skill)
	var pat: Array = FormPatterns.CELLS[f][0]
	var dir := Combat.snap_dir(_flat(_aim.global_position - global_position) if _alive(_aim) else global_basis.z)
	var at := Hex.center(global_position)
	var mid := Vector2i.ZERO
	if f == "far":
		if not _alive(_aim):
			return
		at = Hex.center(_aim.global_position)
		mid = Vector2i(FormPatterns.FAR_MID[0][0], FormPatterns.FAR_MID[0][1])
	var area: Dictionary = Combat.place(pat, at, dir, mid)
	var clock := AshFx.clock(skill, f, area)
	clock["pale"] = 1.0
	AshFx.strike(get_parent(), self, skill, f, area, clock)
	Sfx.play_at("swing", global_position, -8.0, 0.15)
	if clock["hit"] > 0.0:   # Salve fällt erst vom Himmel
		await get_tree().create_timer(clock["hit"], false).timeout
	if not is_instance_valid(player):
		return
	var combat: Node = player.combat
	var hits: Dictionary = combat._in_cells(area["cells"], area["tiers"], true)
	for e: Node3D in hits:
		var dmg: float = combat._form_damage(skill) * _strength() * SkillData.TIER_DAMAGE[hits[e]]
		if Run.foe_kind(e) == mask.get("killer", "-"):
			dmg *= 1.0 + Config.mask_vengeance
		e.take_damage(dmg, self)
		if _alive(e):
			combat._form_effect(skill, e, global_position)


## Er wächst mit dem Helden: dessen höchste Angriffsstufe zählt, davon Config.ancestor_damage.
func _strength() -> float:
	var lv := 1
	for id in SkillData.SKILL_FORMS:
		lv = maxi(lv, player.skill_bar.level_of(id))
	return Config.ancestor_damage * (1.0 + Config.skill_damage_per_level * (lv - 1))


func _seek() -> Node3D:
	var best: Node3D = null
	for e: Node3D in player.combat.nearest_enemies(SEEK, 99):
		if e.has_method("is_converted") and e.is_converted():
			continue
		if best == null or _flat(e.global_position - global_position).length() < _flat(best.global_position - global_position).length():
			best = e
	return best


static func _alive(e: Variant) -> bool:
	return is_instance_valid(e) and e.is_alive()


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
