## Boss: der verwandelte Hauptmann. Groß, langsam, viel Leben.
## - Nahkampfschlag mit kurzer Vorwarnung
## - Flächenangriff: roter Kreis an der Stelle des Hüters, nach 1,4 s schlägt es dort ein
## Wartet in seiner Arena. Entfernt sich der Hüter zu weit (oder stirbt), kehrt er zurück und heilt.
##
## Nacht-Bosse (Wunsch Max 2.12.): Mit `configure(tier)` wird daraus ein Boss, der mit der Belagerung ans Tor kommt
## (tier 1–4 reihum alle 7 Nächte, tier 5 = Avatar der Dunkelheit alle 20 Nächte, jedes Mal stärker). Er schlägt aufs Tor ein,
## bis der Held näher als Config.siege_boss_engage kommt – dann kämpft er gegen ihn. Fällt das Tor, dringt er mit ein.
extends EnemyBase

signal defeated

## Aussehen und Fähigkeiten der Nacht-Bosse: Name, Farbton der Rüstung, Größe, Tempo-Faktor, Flächenangriff alle … s,
## Kriecher rufen alle … s (0 = nie; der Avatar nutzt Config.avatar_summon_interval).
const TIERS := {
	1: ["The Gatebreaker", Color(1.15, 0.95, 0.75), 1.1, 1.0, 6.0, 0.0],
	2: ["The Shadow Mother", Color(0.95, 0.75, 1.2), 1.15, 1.1, 6.0, 16.0],
	3: ["The Bone Lord", Color(1.9, 1.75, 1.45), 1.2, 1.4, 4.5, 0.0],
	4: ["The Lord of Night", Color(1.35, 0.6, 0.55), 1.3, 1.25, 4.5, 14.0],
	5: ["Avatar of Darkness", Color(0.65, 0.5, 0.95), 1.7, 1.15, 4.0, 1.0],
}

var tier := 0                      # 0 = der Hauptmann in seiner Arena
var boss_name := "The Transformed Captain"
var _k := 1.0                      # Größe
var _area_every := 0.0
var _summon_every := 0.0
var _summon_t := 6.0
var _engaged_once := false         # Auftritt (18.12.) schon gezeigt


## Vor dem Hinzufügen aufrufen: macht aus dem Hauptmann einen Nacht-Boss (1–4) oder den Avatar (5).
func configure(t: int, mini_nr := 0, n := 1) -> void:
	night = n
	tier = clampi(t, 1, 5)
	boss_name = TIERS[tier][0]
	mini = mini_nr
	if mini > 0:
		boss_name = "The Pack Leader"


var night := 1                     # Nacht, in der er kommt
var mini := 0                      # > 0: kleiner Boss (jede 5. Belagerung), die wievielte er ist

enum State { IDLE, CHASE, MELEE, AREA, RECOVER }

var home := Vector3.ZERO
var _state := State.IDLE
var _t := 0.0
var _area_cd := 3.0
var _warn: MeshInstance3D
var _strike_pos := Vector3.ZERO
var _strike_radius := 1.0
var _strike_damage := 0.0
var _windup := 1.0


func _build() -> void:
	max_hp = Config.hp_boss
	speed = Config.boss_speed
	_area_every = Config.boss_area_interval
	var tint := Color.WHITE
	if tier > 0:
		var d: Array = TIERS[tier]
		tint = d[1]
		_k = d[2]
		speed *= d[3]
		_area_every = d[4]
		_summon_every = Config.avatar_summon_interval if tier == 5 else Config.bonelord_wake if tier == 3 and Run.treeless() else d[5]
		if tier == 5:
			max_hp = Config.avatar_hp * maxi(night / Config.avatar_every, 1)
			power = Config.avatar_damage
		else:
			var nr := clampi(night / Config.boss_night_every, 1, 4)
			max_hp = Config.siege_boss_hp + Config.siege_boss_hp_step * (nr - 1)
			power = 1.0 + Config.siege_boss_damage_step * nr
		gate_dps = Config.siege_boss_gate_dps * (1.5 if tier == 1 else 1.0)
		if mini > 0:
			# kleiner Boss (Wunsch Max, achter Chat): kleiner, schwächer, ruft niemanden, rostrot
			tint = Color(1.3, 0.8, 0.6)
			_k = 0.8
			_summon_every = 0.0
			max_hp = Config.miniboss_hp + Config.miniboss_hp_step * (mini - 1)
			power = 1.0 + Config.miniboss_damage_step * mini
			gate_dps = Config.siege_boss_gate_dps * 0.6
		if night > Config.avatar_every:   # danach wachsen Bosse so schnell wie ihr Gefolge
			var now := power_on_day(night, 1.0)
			var then := power_on_day(Config.avatar_every, 1.0)
			max_hp *= life_at(now) / life_at(then)
			power *= now / then
		hunts_residents = true
		hunt_damage = Config.boss_melee_damage * 0.6
		xp = Config.xp_boss * (1 + tier) if mini == 0 else Config.xp_boss
		_state = State.CHASE
	hit_radius = 1.3 * _k
	if tier == 0:
		xp = Config.xp_boss
	add_to_group("boss")
	# 22.12.: der verwandelte Hauptmann – Prunkrüstung, von innerer Glut gesprengt, Hornkrone, Großschwert; Farbton je Boss
	use_figure("boss", 2.2, 2.1, {"idle": "Sword_Idle", "walk": "Walk", "run": "Jog_Fwd", "attack": "sweep", "windup": "sweep", "area": "slam"})
	_base_colors[0] = tint
	_fig.mat.albedo_color = tint
	model.scale = Vector3.ONE * _k
	add_collision(1.2 * _k, 3.6 * _k)
	if tier == 5:
		# der Avatar trägt sein eigenes, violettes Zwielicht mit sich
		var glow := OmniLight3D.new()
		glow.light_color = Color(0.55, 0.2, 0.9)
		glow.light_energy = 1.4
		glow.omni_range = 9.0
		glow.shadow_enabled = false
		glow.position = Vector3(0, 4.0, 0)
		add_child(glow)
	_warn = make_warning()


func _bar_height() -> float:
	return 4.4 * _k


func is_engaged() -> bool:
	if tier > 0:
		return is_alive()   # Nacht-Bosse zeigen ihren Balken, solange sie leben
	return _state != State.IDLE and is_alive()


func _die() -> void:
	_interrupt()
	super._die()
	if tier > 0:
		get_tree().call_group("hud", "toast", "%s has fallen!" % boss_name, 4.0)
		Sfx.play("bell", 0.0, 0.0)
	defeated.emit()


## Nacht-Boss: bleibt am Tor, bis der Held nah genug herankommt (weiter als normale Angreifer).
func _in_siege_mode() -> bool:
	if tier == 0 or siege_gate == null or not is_instance_valid(siege_gate) or not siege_gate.is_intact():
		return false
	if player_available() and flat_to_player().length() < Config.siege_boss_engage:
		return false
	return true


## Im Lager: ein Boss plündert nicht und flieht nicht mit Beute – er geht auf den Held los
## (lebt der nicht, jagt er Bewohner wie die anderen Eindringlinge).
func _raid_fights() -> bool:
	return tier > 0 and player_available()


func _raid_think(delta: float) -> Vector3:
	_loot = 0
	return super._raid_think(delta)


## 18.12. (Max, Reel „Make bosses juicy“): Auftritt, sobald der Held ihm zum ersten Mal nahe kommt – Licht zieht sich
## zusammen (hud), Stampfen mit Aschewelle und schwerem Kamerastoß, Brüllen mit zweiter Welle, Namenstafel mit Rang,
## die Lebensleiste füllt sich (hud). Nichts friert ein.
const RANKS := {0: "Warden of the Old Pass", 1: "First Lord of Night", 2: "Second Lord of Night",
		3: "Third Lord of Night", 4: "Fourth Lord of Night", 5: "The End of All Light"}


func _intro() -> void:
	if _engaged_once:
		return
	_engaged_once = true
	get_tree().call_group("hud", "boss_intro", boss_name, "Herald of the Horde" if mini > 0 else RANKS[tier])
	var p := global_position
	ImpactFx.shockwave(get_parent(), p + Vector3(0, 0.2, 0), 0.8)
	ImpactFx.dust(get_parent(), p, Vector3.UP)
	Sfx.play("slam", 0.0, 0.0)
	get_tree().call_group("camera", "impact", 0.9)
	var tw := create_tween()   # hängt am Boss: stirbt er vorher, fällt das Brüllen weg
	tw.tween_interval(0.45)
	tw.tween_callback(func() -> void:
		Sfx.play("roar", 2.0, 0.0)
		ImpactFx.shockwave(get_parent(), global_position + Vector3(0, 0.3, 0), 1.0)
		get_tree().call_group("camera", "impact", 0.6))


func _process(delta: float) -> void:
	if tier > 0 and not _engaged_once and is_alive() and player_available() \
			and flat_to_player().length() < Config.boss_aggro_range:
		_intro()
	if tier == 0 or not is_alive() or _summon_every <= 0.0:
		return
	_summon_t -= delta
	if _summon_t <= 0.0:
		_summon_t = _summon_every
		var n := 3 if tier == 5 else 2
		if tier == 3:   # The Bone Lord ruft niemanden, er weckt, was liegt
			get_tree().call_group("siege", "wake", global_position)
		else:
			get_tree().call_group("siege", "summon", global_position, n)
		Sfx.play_at("roar", global_position, 0.0, 0.1)   # 25. Chat (vorher Grollen)


func _think(delta: float) -> Vector3:
	var to_home := home - global_position
	to_home.y = 0
	var have_player := player_available()
	var to_p := flat_to_player() if have_player else Vector3.ZERO
	var d := to_p.length()
	if tier > 0 and not have_player:
		_warn.visible = false
		return Vector3.ZERO
	# Leine: zu weit weg oder Hüter tot -> zurück und heilen (nur der Hauptmann in seiner Arena)
	if tier == 0 and (not have_player or (player.global_position - home).length() > Config.boss_leash):
		_warn.visible = false
		_state = State.IDLE
		if to_home.length() > 0.5:
			return to_home.normalized() * speed * 1.5
		hp = minf(hp + max_hp * 0.2 * delta, max_hp)
		_hp_bar.set_fraction(hp / max_hp)
		return Vector3.ZERO

	match _state:
		State.IDLE:
			if d < Config.boss_aggro_range:
				_state = State.CHASE
				_intro()
			return Vector3.ZERO
		State.CHASE:
			_area_cd -= delta
			if _area_cd <= 0.0:
				_area_cd = _area_every
				_begin_strike(player.global_position, Config.boss_area_radius * (1.3 if tier == 5 else 1.0),
						Config.boss_area_damage, Config.boss_area_windup, "area")
				_state = State.AREA
				return Vector3.ZERO
			if d < Config.boss_melee_reach * _k:
				_begin_strike(global_position + to_p.normalized() * 2.0 * _k, 2.0 * _k,
						Config.boss_melee_damage, Config.boss_melee_windup)
				_state = State.MELEE
				return Vector3.ZERO
			return to_p.normalized() * speed
		State.MELEE, State.AREA:
			_t -= delta
			var k := 1.0 - _t / _windup
			_warn.global_position = _strike_pos + Vector3(0, 0.04, 0)
			show_warning(_warn, _strike_radius, k)
			model.rotation.x = -0.2 * k
			if _t <= 0.0:
				_strike()
				_state = State.RECOVER
				_t = 0.9
			return Vector3.ZERO
		State.RECOVER:
			_t -= delta
			model.rotation.x = lerpf(model.rotation.x, 0.0, 0.1)
			if _t <= 0.0:
				_state = State.CHASE
			return Vector3.ZERO
	return Vector3.ZERO


func _interrupt() -> void:
	_warn.visible = false
	if _state == State.MELEE or _state == State.AREA:
		_state = State.CHASE
		model.rotation.x = 0.0


func _begin_strike(pos: Vector3, radius: float, damage: float, windup: float, act := "windup") -> void:
	_strike_pos = Vector3(pos.x, 0, pos.z)
	_strike_radius = radius
	_strike_damage = damage
	_windup = windup
	_t = windup
	_warn.visible = true
	pose(act, windup)


func _strike() -> void:
	_warn.visible = false
	Sfx.play_at("slam", global_position, 2.0)
	model.rotation.x = 0.35
	var pd := Vector2(player.global_position.x - _strike_pos.x, player.global_position.z - _strike_pos.z).length()
	if pd < _strike_radius:
		hurt_player(_strike_damage)
