## Der Hüter des besten Laufs (31.12., Max: „Der beste letzte Lauf soll immer der Feind sein“): kniet in seiner Ruine (zones/ruin.gd) am
## kalten Feuer. Er kämpft mit den Skills, Karten und Stab-Bewegungen dieses Laufs (Ruin.kit, FormPatterns, Kampfkunst), in der Reihenfolge
## seiner Leiste: Modifikatoren verändern seinen nächsten Angriff wie beim Helden.
## - Jeder Angriff zeigt seine Waben vorher blutrot (HexField mit foe = 1) und trifft nur, wer darin steht, wenn die Front ankommt.
## - stage 1: zwei Skills, 2: vier und eine Rune, 3: alle, dazu die Geister seiner Wachen. Leben und Schaden folgen der Nacht (day).
## - Läuft der Held zu weit weg oder stirbt er, kniet er sich wieder hin und heilt.
class_name Keeper
extends EnemyBase

signal defeated

const Combat := preload("res://scripts/combat.gd")
const SIZE := 1.5
const WINDUP := {"N": 0.8, "F": 1.0, "R": 1.1}
const FORMS := {"trail": "line", "chain": "rain"}     # Karten, die er als andere schlägt (Spur und Sprungkette haben kein festes Feld)
const SOUND := {"bell": "bell", "hook": "chain", "scream": "scream", "ember": "blast", "seeds": "blast", "ashstorm": "blast",
		"bow": "shoot", "lance": "shoot", "purge": "shimmer", "bind": "shimmer"}
const HEAL := ["mend", "vigil", "bloodmoon"]          # Modifikatoren: heilt ihn, wenn der Schlag sitzt
const HARD := ["sacrifice", "pact", "oath"]           # … schlägt härter zu, holt länger aus
const SHIELD := ["ward", "dome"]                      # Segen: Schild; die übrigen heilen oder machen ihn schneller
const FAST := ["rally", "torchbearer"]
const PAUSE := [1.0, 0.7, 0.55]                       # je stärker, desto dichter folgen seine Schläge
const REACH_HIT := 0.35                               # so weit (m) ragt der Held in eine Wabe

enum State { KNEEL, STALK, CAST, BLESS, REST }

var tier := 0                      # für den Lebensbalken (hud.gd)
var mini := 1                      # Beute wie beim Captain (rune_drops.gd)
var boss_name := ""
var home := Vector3.ZERO
var stage := 1
var day := 5
var hits := {}                     # Skill des Helden -> Schaden an ihm (combat.hit)
var _body: Burnt
var _kit := []
var _slot := 0
var _state := State.KNEEL
var _t := 0.0
var _wind := 1.0
var _face := 0.0
var _next := ""                    # nächster Angriff oder Segen
var _mods := []
var _area := {}                    # Feld des Angriffs, den er gerade ausholt
var _field: HexField
var _again := 0                    # Echo, Spiegel: so viele Schläge folgen noch
var _strikes := []                 # laufende Schläge: Zeit, Waben, Ankunft der Front
var _burning := []                 # brennender Boden: bis wann, Waben, Schaden
var _dash := Vector3.ZERO
var _dash_t := 0.0
var _dash_cd := 3.0
var _fast := 0.0
var _side := 1.0
var _met := false
var _rune_cd := 6.0
var _rune := ""
var _rune_t := 0.0
var _warn: MeshInstance3D
var _shades: Array[EnemyBase] = []
var _calls := []                   # bei diesen Lebensanteilen ruft er seine Wachen
var _said := {}


func _build() -> void:
	max_hp = Config.keeper_hp + Config.keeper_hp_day * maxi(day - 5, 0)
	power = 1.0 + Config.keeper_power_day * maxi(day - 5, 0)
	speed = Config.keeper_speed
	hit_radius = 0.8
	xp = Config.xp_boss
	bleeds = 0.0
	siege_marked = true
	boss_name = Ruin.title()
	_kit = Ruin.kit(stage)
	var runes := Ruin.runes()
	if stage > 1:
		_rune = runes[0] if not runes.is_empty() else ["glut", "stein", "hall"][day % 3]
	_calls = [0.75, 0.4] if stage > 2 else [0.5] if _kit.any(SkillData.is_aura) else []
	add_to_group("boss")
	set_meta("tall", 4.0)
	_body = Burnt.new()
	model.add_child(_body)
	_body.dress(Run.rival)
	_body.scale = Vector3.ONE * SIZE
	_body.fig.art.struck.connect(func(_m: String) -> void: ImpactFx.dust(get_parent(), global_position + model.global_basis.z * 1.6, Vector3.UP))
	ground_shadow(1.0)
	add_collision(0.7, 2.6)
	_warn = make_warning()
	_kneel()


func _bar_height() -> float:
	return 3.3


func is_engaged() -> bool:
	return _state != State.KNEEL and is_alive()


func _kneel() -> void:
	_state = State.KNEEL
	_body.fig.work("Fixing_Kneeling")
	var to := home - global_position
	_face = atan2(to.x, to.z)


func _physics_process(delta: float) -> void:
	if not is_alive():
		return
	super._physics_process(delta)
	_strike_step(delta)
	_burn_step(delta)
	_rune_step(delta)
	model.rotation.y = lerp_angle(_yaw, _face, 1.0 - exp(-(3.0 if _state == State.CAST else 7.0) * delta))
	_yaw = model.rotation.y
var _yaw := 0.0


func _process(_delta: float) -> void:
	_body.step(velocity.length() / SIZE, _flash if is_alive() else 0.0)


# --- Entscheiden ------------------------------------------------------------------------------------------------

func _think(delta: float) -> Vector3:
	var to_home := (home - global_position) * Vector3(1, 0, 1)
	if not player_available() or (player.global_position - home).length() > Config.keeper_leash:
		return _go_back(delta, to_home)
	var to := flat_to_player()
	var d := to.length()
	_fast -= delta
	_dash_cd -= delta
	if _dash_t > 0.0:
		_dash_t -= delta
		return _dash
	match _state:
		State.KNEEL:
			if d < 12.0:
				_wake()
			return Vector3.ZERO
		State.STALK:
			_face = atan2(to.x, to.z)
			_t -= delta
			var want := _reach(_next)
			if d <= want + 0.4 and _t <= 0.0:
				if SkillData.is_support(_next):
					_bless()
				else:
					_begin()
				return Vector3.ZERO
			if d > want + 3.5 and _dash_cd <= 0.0 and _t < 0.4:   # er ist schneller, als er aussieht
				_dash_cd = 3.5
				_dash_to(to.normalized(), minf(d - want + 0.5, 6.0))
				return _dash
			var pace := speed * (1.3 if _fast > 0.0 else 1.0)
			if d > want:
				return to.normalized() * pace
			var round := to.normalized().rotated(Vector3.UP, PI * 0.5 * _side)   # lauernd im Kreis, dabei auf Abstand
			return (round - to.normalized() * clampf((want - d) / 4.0, 0.0, 0.8)).normalized() * pace * 0.55
		State.CAST:
			_t -= delta
			if is_instance_valid(_field):
				_field.charge(clampf(1.0 - _t / _wind, 0.0, 1.0))
			if _t <= 0.0:
				_land()
		State.BLESS:
			_t -= delta
			if _t <= 0.0:
				_blessed()
		State.REST:
			_t -= delta
			if _t <= 0.0:
				_choose()
	return Vector3.ZERO


## Zurück ans Feuer, hinknien, heilen
func _go_back(delta: float, to_home: Vector3) -> Vector3:
	if _state != State.KNEEL:
		_interrupt()
		_burning.clear()
		_dismiss()
		_calls = [0.75, 0.4] if stage > 2 else _calls
		if to_home.length() > 2.2:
			_state = State.REST
			_t = 0.2
			_face = atan2(to_home.x, to_home.z)
			return to_home.normalized() * speed * 1.4
		_kneel()
	hp = minf(hp + max_hp * 0.15 * delta, max_hp)
	_hp_bar.set_fraction(hp / max_hp)
	return Vector3.ZERO


func _wake() -> void:
	_body.fig.work("")
	_state = State.REST
	_t = 1.0
	var to := flat_to_player()
	_face = atan2(to.x, to.z)
	if not _met:
		_met = true
		get_tree().call_group("moments", "boss", self, _rank())
		_t = 3.0
	_say("wake", "You carry a warm fire. I remember those.")


func _rank() -> String:
	var m: Dictionary = Run.rival["mask"]
	if Run.rival.get("first", false):
		return Ruin.RANK_FIRST
	return "You wear his face" if Run.mask.get("id") == m["id"] else "The best of those who came before you"


## Der Reihe nach durch seine Leiste: Modifikatoren sammeln, bis ein Angriff oder Segen kommt.
func _choose() -> void:
	_mods = []
	for i in _kit.size() * 2:
		var id: String = _kit[_slot % _kit.size()]
		_slot += 1
		if SkillData.is_modifier(id):
			_mods.append(id)
		elif not SkillData.is_aura(id):
			_next = id
			break
	_state = State.STALK
	_t = Config.keeper_pause * PAUSE[stage - 1] * (0.6 if _fast > 0.0 else 1.0) * randf_range(0.8, 1.2)
	_side = 1.0 if randf() < 0.5 else -1.0


func _form(id: String) -> String:
	var f: String = Run.rival["hero"]["forms"].get(id, SkillData.base_form(id))
	f = FORMS.get(f, f)
	return f if FormPatterns.CELLS.has(f) else SkillData.base_form(id)


func _level(f: String) -> int:
	return clampi(int(Run.rival["hero"]["run_forms"].get(f, 1)), 1, 3)


## So nah will er heran, bevor er ausholt
func _reach(id: String) -> float:
	if not SkillData.is_attack(id):
		return 7.0
	if SkillData.KIND[id] == "F":
		return 7.5
	var far := 0
	for c in FormPatterns.CELLS[_form(id)][_level(_form(id)) - 1]:
		far = maxi(far, -c[1] - c[0] / 2)
	return clampf(far * 1.5, 2.6, 6.0)


# --- Angreifen ------------------------------------------------------------------------------------------------------

func _begin() -> void:
	var id := _next
	var kind: String = SkillData.KIND[id]
	var f := _form(id)
	var lv := _level(f)
	var pat: Array = FormPatterns.CELLS[f][lv - 1]
	_wind = Config.keeper_windup * WINDUP[kind] + minf(pat.size() * 0.012, 0.4) - 0.1 * (stage - 1)
	var aim: Vector3 = player.global_position + (player.velocity * Vector3(1, 0, 1)).limit_length(5.0) * _wind * 0.6   # zielt dorthin, wohin der Held läuft
	var dir := Combat.snap_dir((aim - global_position) * Vector3(1, 0, 1))
	var from := Hex.center(global_position)
	var mid := Vector2i.ZERO
	if f == "far":
		from = Hex.center(aim)
		mid = Vector2i(FormPatterns.FAR_MID[lv - 1][0], FormPatterns.FAR_MID[lv - 1][1])
	elif f == "rain" or kind == "F" and f in ["ring", "star", "outer", "ripple"]:   # wie beim Helden: Rundum-Karten eines Fernkampf-Skills liegen auf dem Ziel
		from = Hex.center(aim)
	_area = Combat.place(pat, from, dir, mid)
	if f == "rain" or "splinter" in _mods:   # Regen trifft auch genau, Splitter schlagen ringsum ein
		for i in 4 if "splinter" in _mods else 1:
			var c := Hex.center(aim + (Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + randf()) / 3.0) * 4.0 if i else Vector3.ZERO))
			if not c in _area["cells"]:
				_area["cells"].append(c)
				_area["tiers"].append(1)
	_face = atan2(dir.x, dir.z)
	for m in _mods:
		if m == "haste":
			_wind *= 0.75
		elif m in HARD:
			_wind *= 1.12
	_again = _mods.count("echo") + _mods.count("mirror")
	_charge(id, f)


func _charge(id: String, f: String) -> void:
	_state = State.CAST
	_t = _wind
	_field = HexField.make(get_parent(), _area, _clock(id, f), Color(1.0, 0.16, 0.14), 1.0)
	_field.set_foe()
	_body.fig.art.windup(id, _wind)
	_body.heat = 1.0


func _clock(id: String, f: String) -> Dictionary:
	var c := AshFx.clock(id, f, _area)
	c["pale"] = 1.0
	return c


func _land() -> void:
	var id := _next
	var f := _form(id)
	var clock := _clock(id, f)
	if is_instance_valid(_field):
		_field.strike()
	_field = null
	AshFx.strike(get_parent(), self, id, f, _area, clock)
	Sfx.play_at(SOUND.get(id, "swing"), global_position, 2.0, 0.1, 0.8)
	Sfx.play_at("slam", global_position, -6.0, 0.1)
	var list := []
	for i in _area["cells"].size():
		list.append([_area["cells"][i], HexField.arrive(clock, _area["cells"][i], i), _area["tiers"][i] if i < _area["tiers"].size() else 1])
	_strikes.append({"t": 0.0, "cells": list, "id": id, "mods": _mods})
	if f == "charge":
		_dash_to(_area["dir"], 5.0)
	if id == "ashstorm" or id == "seeds" or id == "ember" or "kindle" in _mods:
		_burning.append([3.0, _area["cells"].duplicate(), 0.0])
	if _again > 0:
		_again -= 1
		if "mirror" in _mods:   # der Spiegel zielt neu, das Echo trifft dieselbe Stelle
			var n := _again
			_begin()
			_again = n
		_wind = maxf(_wind * 0.7, 0.6)
		if is_instance_valid(_field):
			_t = _wind
			_body.fig.art.windup(id, _wind)
		else:
			_charge(id, f)
		return
	_state = State.REST
	_t = 0.55


## Die Front läuft über die Waben: Es trifft, wer gerade dort steht, einmal je Schlag.
func _strike_step(delta: float) -> void:
	for s in _strikes.duplicate():
		s["t"] += delta
		var over := true
		for c in s["cells"]:
			if s["t"] < c[1] + 0.07:
				over = false
				if s["t"] >= c[1] and _inside(c[0]):
					_hurt(s, c[2])
					_strikes.erase(s)
					break
		if over:
			_strikes.erase(s)


func _inside(cell: Vector3) -> bool:
	return player_available() and Vector2(player.global_position.x - cell.x, player.global_position.z - cell.z).length() < Hex.height() * 0.5 + REACH_HIT


func _hurt(s: Dictionary, t: int) -> void:
	var id: String = s["id"]
	var dmg: float = Config.keeper_damage * lerpf(0.6, 1.0, SkillData.TIER_DAMAGE[t]) * (1.0 + 0.06 * (int(Run.rival["hero"]["levels"].get(id, 1)) - 1))
	for m in s["mods"]:
		if m in HARD:
			dmg *= 1.25
		elif m in HEAL:
			ally_heal(max_hp * 0.04)
	var had: float = player.health
	hurt_player(dmg)
	if player.health >= had:
		return                     # ausgewichen oder vom Schild gehalten: dann packt ihn auch nichts
	var away := flat_to_player().normalized()
	match id:
		"bell": player.drag_to(player.global_position + away * 3.0)
		"hook": player.drag_to(global_position + away * 2.0)
		"scream", "scythe": player.madness.add(6.0)
		"rift": ally_heal(max_hp * 0.03)
		"purge", "lance", "bind": player.lantern.fuel *= 0.85   # sein Licht frisst deins
	if not player.is_alive():
		_say("won", "Kneel, then. The ash is patient.")


## Boden, der weiterbrennt (Glut, Saat, Sturm, Lunte)
func _burn_step(delta: float) -> void:
	for b in _burning.duplicate():
		b[0] -= delta
		b[2] -= delta
		if b[0] <= 0.0:
			_burning.erase(b)
		elif b[2] <= 0.0:
			b[2] = 0.6
			for c in b[1]:
				if randf() < 0.5:
					ImpactFx.sparks(get_parent(), c + Vector3(0, 0.2, 0), 3)
			Lights.cold_flash(b[1].pick_random(), 3.0, Ruin.COLD, 0.9)
			if b[1].any(_inside):
				hurt_player(Config.keeper_damage * 0.16)


func _dash_to(dir: Vector3, dist: float) -> void:
	_dash_t = dist / 17.0
	_dash = dir * 17.0
	ImpactFx.dust(get_parent(), global_position, dir)
	Sfx.play_at("dash", global_position, 2.0, 0.1, 0.7)


# --- Segen, Rune, Wachen ----------------------------------------------------------------------------------------------

func _bless() -> void:
	_state = State.BLESS
	_t = 1.1
	_body.fig.art.windup(_next, _t)
	_body.heat = 1.0
	RuneFx.seal(get_parent(), global_position, "morgen", 2.0, 1.4)


func _blessed() -> void:
	if _next in SHIELD:
		ally_shield(max_hp * 0.07, 8.0, 0.0)
	elif _next in FAST:
		_fast = 7.0
	else:
		ally_heal(max_hp * 0.06)
	Lights.cold_flash(global_position, 6.0, Ruin.COLD, 1.4)
	Sfx.play_at("shimmer", global_position, 0.0, 0.1, 0.7)
	_state = State.REST
	_t = 0.4


## Seine Rune: ein Kreis unter dem Helden, dann bricht sie auf. Läuft neben den Angriffen her.
func _rune_step(delta: float) -> void:
	if _rune == "" or not is_engaged():
		_warn.visible = false
		_rune_t = 0.0
		return
	if _rune_t > 0.0:
		_rune_t -= delta
		show_warning(_warn, 2.4, 1.0 - _rune_t / 1.3)
		if _rune_t <= 0.0:
			_warn.visible = false
			_rune_burst(_warn.global_position)
		return
	_rune_cd -= delta
	if _rune_cd <= 0.0 and player_available() and Moments.safe <= 0.0:
		_rune_cd = 10.0
		_rune_t = 1.3
		_warn.global_position = player.global_position * Vector3(1, 0, 1) + Vector3(0, 0.05, 0)
		_warn.visible = true
		RuneFx.seal(get_parent(), _warn.global_position, _rune, 2.4, 1.7)


func _rune_burst(p: Vector3) -> void:
	match _rune:
		"glut", "schwur": RuneFx.fire(get_parent(), p, 2.4)
		"stein", "dorn", "kette": RuneFx.spikes(get_parent(), p, 2.4)
		"docht": RuneFx.pillar(get_parent(), p, 2.4)
		"morgen": RuneFx.sunburst(get_parent(), p, 2.4)
		_: RuneFx.burst(get_parent(), p, 2.4)
	Sfx.play_at("slam", p, -2.0)
	if Vector2(player.global_position.x - p.x, player.global_position.z - p.z).length() < 2.4 + 0.2:
		hurt_player(Config.keeper_damage * 0.9)


## Die Geister seiner Wachen steigen aus der Asche.
func _call_shades() -> void:
	Sfx.play("horn", -6.0, 0.0, 0.7)
	_say("call", "To the gate. One more night.")
	for i in 2:
		var p := global_position + model.global_basis.x * (3.0 if i else -3.0)
		var e: EnemyBase = preload("res://scripts/enemies/shade.gd").new()
		e.player = player
		get_parent().add_child(e)
		e.global_position = Vector3(p.x, 0, p.z)
		e.rise()
		ImpactFx.ash(get_parent(), e.global_position, 1.4)
		_shades.append(e)


func _dismiss() -> void:
	for e in _shades:
		if is_instance_valid(e) and e.is_alive():
			e.fade()
	_shades.clear()


# --- Schaden, Tod ---------------------------------------------------------------------------------------------------------

func take_damage(amount: float, from: Node3D = null) -> void:
	if _state == State.KNEEL and is_alive() and player_available() and flat_to_player().length() < Config.keeper_leash:
		_wake()
	super.take_damage(amount, from)
	if not is_alive():
		return
	var k := hp / max_hp
	while not _calls.is_empty() and k < _calls[0]:
		_calls.pop_front()
		_call_shades()
	if k < 0.55:
		_say("half", "I held longer than this.")
	if k < 0.2:
		_say("low", "Is it morning?")


func _say(key: String, line: String) -> void:
	if not _said.has(key):
		_said[key] = true
		get_tree().call_group("hud", "toast", "\u201c%s\u201d" % line, 4.0)


func _interrupt() -> void:
	if is_instance_valid(_field):
		_field.release()
	_field = null
	if _state == State.CAST or _state == State.BLESS:
		_body.fig.art.release()
		_state = State.REST
		_t = 0.4


## Er sinkt vor seinem Feuer auf die Knie und zerfällt.
func _die() -> void:
	_interrupt()
	_warn.visible = false
	_strikes.clear()
	_dismiss()
	super._die()
	Sfx.play("toll", -2.0, 0.0)
	_say("dead", "Then keep it. Keep all of it.")
	_body.fig.work("Fixing_Kneeling")
	_body.crumble()
	defeated.emit()
	get_tree().create_timer(5.0, false).timeout.connect(queue_free)


## Der Leib: die Figur des Helden, verkohlt. Die Kutte hängt in Fetzen, in den Rissen kaltes Licht, an der Schulter sind Splitter
## seines Tores in ihn hineingebrannt, am Gürtel hängt die erloschene Laterne. Rüstung und Maske sind die seines Laufs.
class Burnt extends Node3D:
	var fig: Figur
	var heat := 0.0                # 1 = holt gerade aus: die Risse leuchten auf
	var _mats: Array[ShaderMaterial] = []
	var _face: ShaderMaterial
	var _flakes: CPUParticles3D
	var _ash := -1.0

	func dress(run: Dictionary) -> void:
		fig = Figur.make(self)
		var rims := fig.body.material_override
		Lights.rims.erase(rims)
		fig.body.material_override = _burn(rims, false)
		fig.wear_armor(run["hero"].get("armor", {}))
		for shell in fig.armor_mats:
			Lights.rims.erase(fig.armor_mats[shell])
			_mats.append(fig.armor_mats[shell])
		fig.hang_lantern(Node3D.new())
		_splinters()
		var staff := _burn(null, true)
		for mi: MeshInstance3D in fig.root.find_children("*", "MeshInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if not mi is Kampfkunst.StaffTrail and mi.skin == null:
				mi.material_override = staff
		fig.art.trail.material_override.set_shader_parameter("hot_color", Ruin.COLD)
		_face = AncestorFigure.wear(fig, run["mask"])
		_face.render_priority = 0
		_flakes = CPUParticles3D.new()
		_flakes.amount = Config.eco(40, 18)
		_flakes.lifetime = 2.0
		_flakes.local_coords = false
		_flakes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_flakes.emission_box_extents = Vector3(0.35, 0.6, 0.35)
		_flakes.position.y = 0.8
		_flakes.gravity = Vector3(0.25, 0.3, 0)
		_flakes.initial_velocity_max = 0.4
		_flakes.scale_amount_min = 0.4
		var q := QuadMesh.new()
		q.size = Vector2.ONE * 0.07
		q.material = ImpactFx.dot_material()
		_flakes.mesh = q
		var g := Gradient.new()
		g.set_color(0, Color(0.3, 0.32, 0.36, 0.7))
		g.set_color(1, Color(0.1, 0.1, 0.12, 0.0))
		_flakes.color_ramp = g
		add_child(_flakes)

	func _burn(from: ShaderMaterial, plain: bool) -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/hueter.gdshader")
		m.set_shader_parameter("noise_tex", preload("res://assets/look/rausch.png"))
		m.set_shader_parameter("plain", plain)
		if from:
			for k in ["farbe", "relief", "orm"]:
				m.set_shader_parameter(k, from.get_shader_parameter(k))
		_mats.append(m)
		return m

	## Verkohlte Balkensplitter im Rücken und auf der linken Schulter
	func _splinters() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 14
		for i in 11:
			var mi := MeshInstance3D.new()
			mi.mesh = AshFx._spike_mesh()
			var up := i < 7
			var side := rng.randf_range(-0.2, 0.2) if up else rng.randf_range(0.0, 0.1)
			mi.position = Vector3(side, rng.randf_range(-0.05, 0.16), -0.1) if up else Vector3(side, 0.04, 0.0)
			mi.rotation = Vector3(rng.randf_range(-1.0, -0.35), 0, -side * 3.0 + rng.randf_range(-0.25, 0.25)) if up \
					else Vector3(rng.randf_range(-0.5, 0.3), 0, rng.randf_range(-1.0, -0.4))
			mi.scale = Vector3(0.045, rng.randf_range(0.28, 0.62) if up else rng.randf_range(0.18, 0.32), 0.045)
			fig.attach("spine_03" if up else "clavicle_l", mi)

	func crumble() -> void:
		_ash = 0.0

	func step(speed: float, flash: float) -> void:
		var delta := get_process_delta_time()
		fig.update(speed)
		heat = move_toward(heat, 0.0, delta * 0.9)
		if _ash >= 0.0:
			_ash += delta
		for m in _mats:
			m.set_shader_parameter("heat", heat)
			m.set_shader_parameter("flash", clampf(flash / EnemyBase.FLASH_TIME, 0.0, 1.0))
			m.set_shader_parameter("ash", smoothstep(1.2, 3.8, _ash))
			m.set_shader_parameter("ground", global_position.y)
		_face.set_shader_parameter("bright", 0.8 + 0.4 * heat)
		_face.set_shader_parameter("form", 1.0 if _ash < 3.0 else 0.0)
		_flakes.emitting = _ash < 3.6
