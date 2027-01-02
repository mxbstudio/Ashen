## Grundlage für alle Gegner: Leben, Schaden nehmen/austeilen, Rückstoß, Sterben.
## Die einzelnen Gegnerarten (Kriecher, Lichtfresser, Verlorener) bauen darauf auf
## und entscheiden in _think(), wohin sie wollen.
class_name EnemyBase
extends CharacterBody3D

signal died(enemy: EnemyBase)
signal convert_ended(enemy: EnemyBase)   # Bekehrter ist fort (erschlagen oder zu Asche zerfallen)

const DamageNumber := preload("res://scripts/damage_number.gd")
const HpBar := preload("res://scripts/hp_bar.gd")
const SightScript := preload("res://scripts/enemies/enemy_sight.gd")

var player: Node3D                 # wird vom Spawner gesetzt
var max_hp := 10.0
var hp := 10.0
var speed := 3.0
var hit_radius := 0.5              # Körperradius (für Treffer)
var xp := 1
var model: Node3D                  # dreht sich in Laufrichtung

# Belagerung: Gegner mit gesetztem siege_gate laufen zum Tor und beschädigen es
var siege_gate: Node3D = null
var gate_dps := 1.0
var _gate_slot := 0.0              # wo am Tor (seitlich) er angreift
# Einbruch (Balancing 30.11.): Ist das Tor gefallen, dringen die Angreifer ins Lager ein, jagen Bewohner
# und plündern den Lagerplatz – bis der Held sie erschlägt oder die Zeit des Einbruchs um ist.
var raider := false
var _raid_target: Node3D = null
var _raid_check := 0.0
var _plunders := randf() < 0.34     # raubt lieber den Lagerplatz aus, statt das Feuer auszutreten
var _raid_cd := 0.0
var _raid_best := INF
var _raid_stuck := 0.0
var _raid_side := 0.0
var _loot := 0                     # so viel hat er schon geraubt – ist er voll, flieht er damit
# Stärke (Balancing 30.11.): Gegner werden mit jedem Tag stärker (Leben und Schaden)
var power := 1.0
var revealed_until := 0.0          # 37. Chat: hat den Helden getroffen – bis dahin sichtbar (enemy_sight)

# Bewohner draußen jagen (v0.2): Kriecher und Verlorene greifen Bewohner vor der Mauer an
var hunts_residents := false
var hunt_damage := 0.0
var hunt_interval := 1.5           # s zwischen zwei Schlägen gegen einen Bewohner
var hunt_avoids_light := false     # Kriecher: beim Einbruch ins Lager sind Bewohner im Licht des Feuers/einer Fackel sicher
var _prey: Node3D = null
var _prey_check := 0.0
var _hunt_cd := 0.0

var _knock := Vector3.ZERO
var rim := true                    # Randlicht (enemy_sight); an dünnen Federn flimmert es nur
var shake := 0.3                   # Kamerastoß bei seinem Tod
var bleeds := 1.0                  # 22.12.: so viel Blut verliert er (0 = keins: Stein)
var _wound := Vector3.ZERO         # Richtung des letzten Treffers (dorthin spritzt es)
var _stop := 0.0                   # s Trefferstopp: nur dieser Gegner steht, die Welt läuft weiter
var _fling := Vector3.ZERO         # Flug beim Tod (m/s)
static var tally := false          # dieser Schlag zählt seinen Schaden selbst zusammen (HitTally): keine Einzelzahlen
var _flash := 0.0
const HIT_GLOW := Color(1.0, 0.42, 0.12)   # Treffer glühen kurz auf statt weiß zu blitzen (24.12.)
const FLASH_TIME := 0.08           # 17.12. (Reel „punchy hits“): grell aufleuchten, auch im Dunkeln
const SQUASH_TIME := 0.14
var _squash := 0.0                 # 17.12.: federt beim Treffer kurz zusammen (Restzeit)
var _squash_k := 1.0               # Stärke (schwere Treffer stärker)
var _base_scale := Vector3.ONE
var _base_emission: Array[Color] = []   # eigene Glut der Blender-Modelle bleibt erhalten
var _dying := -1.0
var _rise := -1.0                  # > 0: steigt gerade aus dem Boden (Restzeit), steht still
const DISSOLVE_TIME := 0.7         # 60. Chat: Zerfall zu Asche
const FALL_TIME := 1.0             # Bonereach: so lange sackt er zusammen, dann liegt er da (remains.gd)
var _stays := false                # … bleibt liegen, statt zu zerfallen
const RISE_UP := 0.55              # 18.12.: so lange steigt er aus dem Boden (SpawnRift) …
const RISE_TIME := 0.95            # … danach glühen die Augen auf, dann erst geht er los
var _mats: Array[StandardMaterial3D] = []
var _base_colors: Array[Color] = []
var _eye_mats: Array[StandardMaterial3D] = []
var _eye_nodes: Array[Node3D] = []     # Augen bleiben im Dunkeln sichtbar (siehe enemy_sight.gd)
var _hp_bar: Node3D
var _burn_time := 0.0
var _burn_dps := 0.0
var _burn_tick := 0.0
var _stagger_t := 0.0              # erschüttert (Glockenschlag): langsam, Sichel macht doppelt Schaden
var siege_marked := false          # 23. Chat: einer der letzten Angreifer – auch im Dunkeln sichtbar
var _mark_t := 0.0                 # markiert (Bogen „Markieren“): nimmt mehr Schaden von allem
var _fear_t := 0.0                 # Furcht (Leerenschrei): flieht vor dem Hüter
# Lichtscheu (Wunsch Max, dreizehnter Chat): Gegner trauen sich nicht in feste Lichtkreise (Fackel, Feuerstelle,
# Turm-Fackel, Feuer …) und greifen niemanden an, der darin steht – außer sie sind gereizt (getroffen worden, oder ein
# Nachbar wurde getroffen), belagern das Tor oder sind eingedrungen. Der Lichtfresser ist nicht lichtscheu.
var light_shy := true
var _provoked_t := 0.0
# 18. Chat (neue Gegner und Angriffsformen, siehe siege.gd):
var hp_scale := 1.0                # Leben × (Schwarm: schwächere Kriecher) – vor add_child setzen
var weight := 1                    # zählt als so viele Angreifer (Brecher 3)
var flying := false                # Krähen: fliegen über Mauer und Fallen hinweg
var _slow_t := 0.0                 # verlangsamt (Skills)
var casting := 0.0                 # s, die ein Runenträger für seine Zusatzkraft stehen bleibt (elite.gd)
var _root_t := 0.0                 # gefesselt (Skills)
# 24. Chat: Trupp (siehe squad.gd) – marschiert in Reih und Glied heran, bis der Trupp losstürmt (dann null)
var squad = null
var squad_offset := Vector3.ZERO
var _march_far := 0.0
var _fig: Figur = null             # 16.12.: Figur mit Skelett (use_figure())
var _sight: Node                   # enemy_sight.gd (sieht der Hüter ihn gerade?)


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4            # Ebene 3: Gegner
	collision_mask = 1 | 4 | 16    # stoßen an Welt, aneinander und ans Tor, nicht am Hüter
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	model = Node3D.new()
	add_child(model)
	_build()
	_base_scale = model.scale
	for m in _mats:   # Leuchten schon jetzt einschalten (schwarz), sonst ruckelt der erste Treffer beim Shader-Bau
		_base_emission.append(m.emission if m.emission_enabled else Color.BLACK)
		m.emission_enabled = true
		m.emission = _base_emission[-1]
	if not is_in_group("boss"):
		power = power_on_day(_current_day(), Config.crypt_power_share if has_meta("gruft") else 1.0)
		max_hp *= life_at(power)
	max_hp *= hp_scale
	hp = max_hp
	_hp_bar = Node3D.new()
	_hp_bar.set_script(HpBar)
	add_child(_hp_bar)
	_hp_bar.setup(clampf(hit_radius * 1.6, 0.7, 2.0))
	_hp_bar.position.y = _bar_height()
	_sight = Node.new()
	_sight.set_script(SightScript)
	add_child(_sight)


## Stärke der Gegner an Tag `day`: Leben und Schaden × (1 + enemy_power_per_day × (Tag − 1)), nach Tag enemy_late_from steiler;
## `share` = Anteil am Zuwachs.
static func power_on_day(day: int, share: float) -> float:
	return 1.0 + share * (Config.enemy_power_per_day * maxf(day - 1, 0)
			+ Config.enemy_late_per_day * maxf(day - Config.enemy_late_from, 0))


## Leben wächst langsamer als der Schaden (29.12.): sonst werden starke Gegner spät zu zäh.
static func life_at(strength: float) -> float:
	return 1.0 + (strength - 1.0) * Config.enemy_life_share


func _current_day() -> int:
	var f := get_tree().get_first_node_in_group("fortress") if is_inside_tree() else null
	return int(f.day) if f else 1


## Von Unterklassen überschrieben: Aussehen bauen (Meshes in `model`, Kollisionsform).
func _build() -> void:
	pass


## Von Unterklassen überschrieben: gewünschte Bewegung (Geschwindigkeit) zurückgeben.
func _think(_delta: float) -> Vector3:
	return Vector3.ZERO


func _bar_height() -> float:
	return 1.6


func is_alive() -> bool:
	return hp > 0.0 and _dying < 0.0


func take_damage(amount: float, _from: Node3D = null) -> void:
	if _from and _from.is_in_group("residents") and player and global_position.distance_to(player.global_position) < 10.0:
		player.runes.fire.call_deferred("wacht", self)
	if amount >= 3.0 and not is_in_group("boss"):   # zuckt zurück (wer gerade ausholt, bleibt dabei)
		if _fig and is_alive() and not _fig.acting():
			pose("hurt")
	if not is_alive():
		return
	if _convert_t > 0.0:
		if _from == null or not is_instance_valid(_from) or not _from.is_in_group("enemies"):
			return   # Bekehrte verletzen nur noch Gegner
	if _shield > 0.0:   # Segen auf Bekehrten, Aschekuppel eines Runenträgers (elite.gd)
		var a := minf(_shield, amount)
		_shield -= a
		amount -= a
		if _shield_thorns > 0.0 and _from:
			_from.take_damage(a * _shield_thorns, self)
		if amount <= 0.0:
			return
	if _mark_t > 0.0:
		amount *= 1.0 + Config.mark_bonus
	provoke()
	hp -= amount
	_flash = FLASH_TIME
	_shown = _effect_free()
	if _from and is_instance_valid(_from):
		_wound = global_position - _from.global_position
		if hp > 0.0 and _shown:
			Blood.hit(get_parent(), _chest(), _wound, clampf(amount / max_hp * 2.0, 0.15, 1.0) * bleeds, _seen())
	Sfx.play_at("hit", global_position, -6.0)
	var heavy := amount >= max_hp * 0.25   # 60. Chat (Wucht): schwere Treffer größer, mit Stoß
	if _from and _from.is_in_group("player"):
		_feel_hit(_from, heavy)
	if _shown and not tally:
		var num := Label3D.new()
		num.set_script(DamageNumber)
		num.setup(amount, Color(1, 0.9, 0.6), false, heavy)
		get_parent().add_child(num)
		num.global_position = global_position + Vector3(randf_range(-0.3, 0.3), _bar_height() + 0.4, 0)
	_show_hp()
	if hp <= 0.0 and has_meta("dream"):   # nur eine Vision (zones/vision.gd)
		_die()
	elif hp <= 0.0:
		if _from and _from.is_in_group("player"):
			get_tree().call_group("residents", "keeper_killed", self)
		elif _from and _from.is_in_group("residents") and _from.state == Resident.State.DEFEND:
			_from._fort().hearth.fire("wacht", _from.global_position)
		get_tree().call_group("hearth", "slay")
		_die()


## 28.12. (Horde): Trifft ein Schlag Dutzende auf einmal, zeigen nur die ersten je Bild Zahl, Funken und Blut.
static var _fx_frame := -1
static var _fx_count := 0
var _shown := true                 # der letzte Treffer war einer davon

static func _effect_free() -> bool:
	if Engine.get_process_frames() != _fx_frame:
		_fx_frame = Engine.get_process_frames()
		_fx_count = 0
	_fx_count += 1
	return _fx_count <= Config.eco(12, 7)


func _show_hp() -> void:
	_hp_bar.set_fraction(hp / max_hp)


## 60. Chat (Wucht): Treffer des Helden – Glutfunken, kleiner Rückstoß, bei schweren Treffern Kamerastoß.
func _feel_hit(from: Node3D, heavy: bool) -> void:
	var away := global_position - from.global_position
	away.y = 0.0
	away = away.normalized()
	if not is_in_group("boss"):
		var light := 0.5 / maxf(hit_radius, 0.4)   # Kolosse rücken kaum, Kriecher fliegen
		knockback(away * Config.impact * light * (Config.hit_push * (1.4 if heavy else 1.0)))
		_stop = Config.hit_stop * (1.7 if heavy else 1.0) * minf(Config.impact, 1.5)
		if hp <= 0.0:
			_fling = away * Config.kill_fling * light * minf(Config.impact, 1.5)
	if _shown:
		ImpactFx.sparks(get_parent(), global_position + Vector3(0, _bar_height() * 0.6, 0) - away * hit_radius,
				10 if heavy else 5)
	_squash = SQUASH_TIME
	_squash_k = (1.6 if heavy else 1.0) * minf(Config.impact, 1.5)
	if heavy:
		get_tree().call_group("camera", "impact", 0.22)
		Sfx.play_at("slam", global_position, -14.0, 0.15)


func _chest() -> Vector3:
	return global_position + Vector3(0, _bar_height() * 0.55, 0)


func _seen() -> bool:
	return _sight == null or _sight.seen == SightScript.Seen.FULL


## 17.12.: Stauchen (breiter, flacher) und zurückfedern; s = 0 → 1 → 0 über SQUASH_TIME.
func _squash_scale(s: float, k: float) -> Vector3:
	return _base_scale * Vector3(1.0 + 0.14 * s * k, 1.0 - 0.18 * s * k, 1.0 + 0.14 * s * k)


## In Brand setzen (Glutwurf): Schaden über Zeit.
func ignite(dps: float, duration: float) -> void:
	_burn_dps = maxf(_burn_dps if _burn_time > 0.0 else 0.0, dps)
	_burn_time = maxf(_burn_time, duration)


func knockback(impulse: Vector3) -> void:
	_knock += impulse


# --- Zustände (v0.3) -------------------------------------------------------------

func is_burning() -> bool:
	return _burn_time > 0.0


## Restlicher Brandschaden (für die Kombo „Entfachen“).
func burn_left() -> float:
	return _burn_dps * clampf(_burn_time, 0.0, 10.0)   # wer brennt, bis er fällt, zählt wie 10 s


func extinguish() -> void:
	_burn_time = 0.0


func is_staggered() -> bool:
	return _stagger_t > 0.0


func stagger(t: float) -> void:
	_stagger_t = maxf(_stagger_t, t)


func mark(t: float) -> void:
	_mark_t = maxf(_mark_t, t)


## Gereizt: traut sich jetzt auch ins Licht und greift dort an – die Nachbarn ringsum ebenso.
func provoke() -> void:
	if _provoked_t > 0.5 or not is_inside_tree():
		_provoked_t = maxf(_provoked_t, Config.enemy_provoke_time)
		return
	_provoked_t = Config.enemy_provoke_time
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and e is EnemyBase and e.global_position.distance_to(global_position) < Config.enemy_provoke_spread:
			e._provoked_t = maxf(e._provoked_t, Config.enemy_provoke_time)


## Darf er ins Licht und dort angreifen? (gereizt, Belagerung/Einbruch, Boss, oder gar nicht lichtscheu)
func is_provoked() -> bool:
	return _provoked_t > 0.0 or not light_shy or siege_gate != null or raider or is_in_group("boss")


## Steht die Stelle im Kreis einer festen Lichtquelle, in den er sich (ungereizt) nicht traut?
func shuns(pos: Vector3) -> bool:
	return not is_provoked() and Lights.fixed_source_at(pos) != null


## Lenkt die gewünschte Bewegung am Lichtkreis vorbei: nicht hinein, und wer drin steht, geht hinaus.
func _avoid_light(desired: Vector3) -> Vector3:
	var ahead := global_position
	if desired.length() > 0.05:
		ahead += desired.normalized() * (0.8 + hit_radius)
	var src := Lights.fixed_source_at(ahead, 0.3)
	if src == null:
		src = Lights.fixed_source_at(global_position, 0.3)
	if src == null:
		return desired
	var out := global_position - src.global_position
	out.y = 0
	if out.length() < 0.05:
		out = Vector3(1, 0, 0)
	var n := out.normalized()
	var inward := -desired.dot(n)
	if inward > 0.0:
		desired += n * inward   # nur den Teil Richtung Licht wegnehmen: er gleitet am Rand entlang
		var side := Vector3(-n.z, 0, n.x)
		if desired.length() < speed * 0.3:
			desired += side * speed * 0.6 * (1.0 if side.dot(desired) >= 0.0 else -1.0)
	var d := Vector2(global_position.x - src.global_position.x, global_position.z - src.global_position.z).length()
	if d < src.get_light_radius():
		desired += n * speed * 0.9   # steht schon im Licht: hinaus
	return desired.limit_length(speed)


## Merkt ein Bewohner bei `pos`, dass dieser Gegner etwas vorhat? (Wunsch Max, dreizehnter Chat)
## Erst dann wehren sich Bewohner, Turmwachen und Türme – nicht schon, wenn er nur am Rand des Lichts lauert.
## Ja bei: Belagerung/Einbruch, er jagt gerade einen Bewohner, er ist im Kampf (gereizt) und nah,
## er kommt in der Nähe auf `pos` zu, oder ein Lichtfresser frisst an einem Licht in der Nähe.
func threatens(pos: Vector3) -> bool:
	if siege_gate != null or raider:
		return true
	if _prey != null and is_instance_valid(_prey) and _prey.is_in_group("residents"):
		return true
	var to := pos - global_position
	to.y = 0.0
	var d := to.length()
	if _provoked_t > 0.0 and d < Config.threat_range * 1.5:
		return true
	if d < Config.threat_range and d > 0.01:
		var v := velocity
		v.y = 0.0
		if v.length() > 0.5 and v.normalized().dot(to / d) > 0.6:
			return true   # kommt auf ihn zu
	var tt = get("torch_target")
	if tt is Node3D and is_instance_valid(tt) and get("_sucking") == true \
			and Vector2(tt.global_position.x - pos.x, tt.global_position.z - pos.z).length() < Config.threat_range * 1.5:
		return true   # frisst an „unserem“ Licht
	return false


func frighten(t: float) -> void:
	if is_in_group("boss"):
		t *= 0.3   # der Hauptmann lässt sich kaum erschrecken
	_fear_t = maxf(_fear_t, t)


func _die() -> void:
	_stays = Run.treeless() and not Lights.below and _convert_t <= 0.0 and Remains.BODIES.has(Run.foe_kind(self))
	_dying = FALL_TIME if _stays else DISSOLVE_TIME
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 0
	if not _stays:
		Sfx.play_at("dust", global_position, 4.0, 0.15)   # 25. Chat: zerfällt zu Asche
	Sfx.play_at("hit", global_position, -4.0, 0.0)   # 60. Chat: dumpfer Schlag darunter
	_crumble()
	if _shown and not _stays:
		ImpactFx.ash(get_parent(), global_position + Vector3(0, _bar_height() * 0.5, 0), clampf(hit_radius * 2.0, 0.8, 3.0))
	if hp <= 0.0 and _shown:
		Blood.burst(get_parent(), _chest(), _wound, clampf(hit_radius * 1.9, 0.75, 1.9) * bleeds, _seen())
	var boss := is_in_group("boss")
	get_tree().call_group("camera", "impact", 0.6 if boss else shake)
	if _convert_t > 0.0:
		_end_convert()
		return   # Bekehrte geben keine EP
	if player and player.has_method("gain_xp"):
		var thief = get_tree().get_first_node_in_group("siege").thief()
		if thief == null:
			player.gain_xp(xp)
			get_tree().call_group("hud", "xp_sent", xp)
		else:
			thief.hoard(xp)
		if xp > 0 or not FirstNight.on():
			EmberStream.release(player, global_position + Vector3(0, _bar_height() * 0.5, 0), xp, _wound, thief.goal() if thief else player)
		LanternRoad.render(self)
		player.combat.on_enemy_died(self, _burn_time > 0.0)
	if Lights.below:
		get_tree().call_group("gruft", "ember", global_position)   # seine Glut bleibt am Boden liegen und leuchtet
	died.emit(self)


## 60. Chat (Wucht): zerfällt zu Asche statt zu schrumpfen – eigene Farben (nicht die Sicht-Kopien), blendet
## den Körper von glühend über grau bis weg; Ascheflocken steigen auf; kurzer Stopp und Kamerastoß.
func _crumble() -> void:
	_hp_bar.visible = false
	for m in model.find_children("*", "MeshInstance3D", true, false):
		SightScript._front(m, false)
	if _fig:
		_fig.enemy_act("die", FALL_TIME if _stays else DISSOLVE_TIME * 1.6)   # sackt zusammen, während er zu Asche zerfällt
	if _stays:
		return
	for m in _mats:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		m.vertex_color_use_as_albedo = false   # sonst bleibt der dunkle Blender-Schmutz und die Glut ist nicht zu sehen


## Steht dieser Gegner gerade im Dunkeln? Dann teilt er mehr Schaden aus.
func in_darkness() -> bool:
	return not Lights.is_lit(global_position)


## Schaden am Hüter – im Dunkeln um den Dunkelheits-Bonus erhöht.
func hurt_player(base_damage: float) -> void:
	var amount := base_damage * power * Lights.by_time(Config.enemy_damage_day, Config.enemy_damage_night)
	if in_darkness():
		amount *= 1.0 + Config.dark_damage_bonus
	if _fig and not _fig.acting():
		pose("attack")
	player.take_damage(amount, self)


func flat_to_player() -> Vector3:
	var v := player.global_position - global_position
	v.y = 0
	return v


func player_available() -> bool:
	return is_instance_valid(player) and player.is_alive() and (player.runes.hidden <= 0.0 or is_in_group("boss"))   # Hush


## Erscheinen (18.12.): aus dem Boden steigen (gestreckt), dann glühen die Augen auf.
func rise() -> void:
	_rise = RISE_TIME
	model.position.y = -2.0


func _rise_step(delta: float) -> void:
	_rise -= delta
	var t := RISE_TIME - maxf(_rise, 0.0)
	var up := minf(t / RISE_UP, 1.0)
	model.position.y = -2.0 * pow(1.0 - up, 3.0)   # schnell heraus, setzt sanft auf
	var st := sin(PI * up) * 0.25                  # gestreckt beim Aufsteigen …
	var land := maxf(1.0 - (t - RISE_UP) / 0.15, 0.0) * 0.12 if t > RISE_UP else 0.0   # … gestaucht beim Aufsetzen
	model.scale = _base_scale * Vector3(1.0 - st * 0.5 + land, 1.0 + st - land, 1.0 - st * 0.5 + land)
	var wake := clampf((t - RISE_UP) / 0.12, 0.0, 1.0)   # Augen glühen auf, kurz grell
	var flare := 1.0 + 0.8 * maxf(1.0 - (t - RISE_UP - 0.12) / 0.25, 0.0) * wake
	for m in _eye_mats:
		m.albedo_color = Color(1.0, 0.15 * flare, 0.1, wake)
	for n in _eye_nodes:
		n.scale = Vector3.ONE * (0.4 + 0.6 * wake) * flare
	if _fig:
		_fig.set_glow((0.15 + 0.85 * wake) * flare)
		_fig.anim.advance(delta)
	if _rise <= 0.0:
		model.position.y = 0.0
		model.scale = _base_scale
		for n in _eye_nodes:
			n.scale = Vector3.ONE
		if _fig:
			_fig.set_glow(1.0)


func _physics_process(delta: float) -> void:
	if _rise > 0.0:
		_rise_step(delta)
		return
	if _stop > 0.0:   # Trefferstopp: steht einen Moment in der Trefferhaltung, dann reißt es ihn weg
		_stop -= delta
		if _dying < 0.0:
			_update_visuals(0.0)
		else:
			for i in _base_emission.size():
				_mats[i].emission = _base_emission[i].lerp(HIT_GLOW, 0.8)
		return
	if _dying >= 0.0:
		_dying -= delta
		if _fling != Vector3.ZERO:
			global_position += _fling * delta
			_fling *= exp(-4.5 * delta)
		if _stays:
			for i in _base_emission.size():
				_mats[i].emission = _base_emission[i].lerp(HIT_GLOW, 0.7 * maxf(1.0 - (FALL_TIME - _dying) / 0.15, 0.0))
			if _fig:
				_fig.set_glow(maxf(_dying / FALL_TIME, 0.0))
				_fig.anim.advance(delta)
			if _dying <= 0.0:
				Remains.lay(get_parent(), global_position, Run.foe_kind(self), model.global_rotation.y)
				queue_free()
			return
		var k := 1.0 - maxf(_dying, 0.0) / DISSOLVE_TIME   # 0 → 1
		# 17.12. (Probe „platzen“): in den ersten ~85 ms kurz anschwellen, dann zerfallen
		model.scale = _base_scale * (1.0 + 0.16 * sin(PI * minf(k / 0.12, 1.0)))
		for i in _base_emission.size():   # Todesblitz klingt mit dem Anschwellen ab
			_mats[i].emission = _base_emission[i].lerp(HIT_GLOW, 0.7 * maxf(1.0 - k / 0.15, 0.0))
		for i in _mats.size():
			var glow := Color(1.0, 0.45, 0.1).lerp(Color(0.42, 0.4, 0.38), minf(k * 3.0, 1.0))   # glüht kurz auf, dann grau
			var c: Color = _base_colors[i].lerp(glow, minf(k * 4.0, 1.0))
			c.a = 1.0 - k
			_mats[i].albedo_color = c
		for m in _eye_mats:
			m.albedo_color.a = 1.0 - minf(k * 2.0, 1.0)
		if _fig:
			_fig.set_glow(1.0 - k)
		model.position.y -= delta * (0.15 if _fig else 0.4)
		if _fig:
			_fig.anim.advance(delta)
		if _dying <= 0.0:
			queue_free()
		return
	if _burn_time > 0.0:
		_burn_time -= delta
		_burn_tick += delta
		if _burn_tick >= 0.5:
			_burn_tick = 0.0
			take_damage(_burn_dps * 0.5)
			if not is_alive():
				return
	_stagger_t -= delta
	_mark_t -= delta
	_provoked_t -= delta
	_slow_t -= delta
	_root_t -= delta
	_shield_t -= delta
	if _shield_t <= 0.0:
		_shield = 0.0
	var desired: Vector3
	var thinking := false
	if _convert_t > 0.0:
		_convert_t -= delta
		_rally_t -= delta
		if _convert_t <= 0.0:
			_convert_t = 0.001
			_die()   # zerfällt zu Asche
			return
		desired = _convert_think(delta)
	elif _fear_t > 0.0 and player_available():
		_fear_t -= delta
		desired = -flat_to_player().normalized() * speed * 1.2
		if has_method("_set_sucking"):
			call("_set_sucking", false)   # Lichtfresser lässt los
	elif day_calm():
		desired = _calm_think(delta)   # 33. Chat: am Tag zurückweichen statt angreifen
	elif _update_convert_prey(delta):
		desired = _hunt_think(delta)   # einen Bekehrten in der Nähe angreifen
	elif squad != null and _in_siege_mode():
		desired = _march_think(delta)   # 24. Chat: im Trupp anrücken
	elif _in_siege_mode():
		desired = _siege_think(delta)
	elif raider:
		desired = _raid_think(delta)
		thinking = _raid_fights()
	elif _update_prey(delta):
		desired = _hunt_think(delta)
		if not is_provoked():
			desired = _avoid_light(desired)
	else:
		desired = _think(delta)
		thinking = true
		if not is_provoked():
			desired = _avoid_light(desired)
	if not thinking:
		_interrupt()   # 19.12. (Max): Angst, Bekehren, Beute jagen … bricht ein Ausholen ab, kein roter Kreis bleibt
	if _stagger_t > 0.0:
		desired *= Config.stagger_slow
	if _slow_t > 0.0:
		desired *= Config.slow_factor
	casting -= delta
	if _root_t > 0.0 or casting > 0.0:
		desired = Vector3.ZERO
	desired = _detour(desired, delta)
	velocity = desired + _knock
	_knock = _knock.move_toward(Vector3.ZERO, 25.0 * delta)
	move_and_slide()
	_note_obstacles(desired)
	global_position.y = 0.0
	if desired.length() > 0.2:
		var a := atan2(desired.x, desired.z)
		model.rotation.y = lerp_angle(model.rotation.y, a, 1.0 - exp(-12.0 * delta))
	_update_visuals(delta)
	if _fig:
		_fig_step(delta)


# --- Ausweichen (28. Chat, Max: „Monster bleiben an Bäumen, Feuerstellen, Steinen hängen“) ----------------
# Läuft ein Gegner frontal gegen ein Hindernis (Baum, Feuerstelle, Fels, Haus …), rutscht er von selbst nicht
# seitlich ab. Dann läuft er eine kurze Zeit seitlich daran entlang, bis der Weg wieder frei ist. Die Seite
# behält er bei, bis er vorbei ist (sonst pendelt er); kommt er 2 s lang kaum vom Fleck, versucht er die andere Seite.
# Nicht an der Mauer, am Tor, am Kartenrand und an anderen Gegnern (Gruppe "no_detour" bzw. Ebene „Gegner“).
var _detour_n := Vector3.ZERO      # Richtung vom Hindernis weg (waagerecht)
var _detour_t := 0.0               # so lange noch ausweichen
var _detour_side := 0.0            # +1 / −1: links oder rechts herum
var _detour_total := 0.0           # s ausgewichen (kurze Pausen zählen mit)
var _detour_idle := 0.0            # s ohne Ausweichen
var _detour_from := Vector3.ZERO   # hier begann das Ausweichen (kommt er davon nicht weg: andere Seite)


func _detour(desired: Vector3, delta: float) -> Vector3:
	if _detour_t <= 0.0:
		_detour_idle += delta
		if _detour_idle > 1.0:
			_detour_total = 0.0
		return desired
	_detour_t -= delta
	var spd := desired.length()
	if spd < 0.2 or desired.dot(_detour_n) > -0.15 * spd:
		return desired   # will gar nicht (mehr) in das Hindernis hinein
	if _detour_total == 0.0:
		_detour_from = global_position
	_detour_idle = 0.0
	_detour_total += delta
	if _detour_total > 2.0:
		var moved := Vector2(global_position.x - _detour_from.x, global_position.z - _detour_from.z).length()
		if moved < 1.5:
			_detour_side = -_detour_side   # kommt so nicht vorbei (Ecke, Sackgasse): andere Seite
		_detour_total = 0.0
	var tangent := _detour_n.cross(Vector3.UP) * _detour_side
	return (tangent + _detour_n * 0.25).normalized() * spd


func _note_obstacles(desired: Vector3) -> void:
	var spd := desired.length()
	if spd < 0.2:
		return
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		if absf(n.y) > 0.5:
			continue   # Boden
		var body := c.get_collider()
		if body == null or not (body is StaticBody3D) or body.is_in_group("no_detour") or body.is_in_group("gate"):
			continue
		n.y = 0.0
		n = n.normalized()
		if desired.dot(n) > -0.3 * spd:
			continue   # streift nur – das Rutschen genügt
		_detour_n = n
		_detour_t = 0.4
		if _detour_total == 0.0 or _detour_side == 0.0:   # neues Hindernis: Seite wählen, dann beibehalten
			var t := n.cross(Vector3.UP)
			var s := t.dot(desired)
			if absf(s) < 0.05 * spd:
				s = 1.0 if get_instance_id() % 2 == 0 else -1.0   # genau mittig: je nach Gegner
			_detour_side = signf(s)
		return


func _update_visuals(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
	var white := _flash > 0.0
	if _squash > 0.0:
		_squash = maxf(_squash - delta, 0.0)
		model.scale = _squash_scale(sin(PI * (1.0 - _squash / SQUASH_TIME)), _squash_k)
	var f := maxf(_flash, 0.0) / FLASH_TIME
	for i in _base_emission.size():
		_mats[i].emission = _base_emission[i].lerp(HIT_GLOW, f * 0.7)
	var burn := _burn_time > 0.0
	for i in _mats.size():
		if white:
			_mats[i].albedo_color = _base_colors[i].lerp(Color(1.0, 0.8, 0.6), 0.45)
		elif burn:
			_mats[i].albedo_color = _base_colors[i].lerp(Color(1, 0.4, 0.05), 0.5 + 0.2 * sin(_burn_time * 20.0))
		elif _mark_t > 0.0:
			_mats[i].albedo_color = _base_colors[i].lerp(Color(0.9, 0.3, 1.0), 0.45)
		elif _stagger_t > 0.0:
			_mats[i].albedo_color = _base_colors[i].lerp(Color(0.6, 0.8, 1.0), 0.45)
		elif _root_t > 0.0:
			_mats[i].albedo_color = _base_colors[i].lerp(Color(1.0, 0.92, 0.55), 0.55)   # gefesselt: goldenes Licht
		elif _slow_t > 0.0:
			_mats[i].albedo_color = _base_colors[i].lerp(Color(0.45, 0.42, 0.4), 0.45)   # verlangsamt: aschgrau
		else:
			_mats[i].albedo_color = _base_colors[i]
	# Augen: im Dunkeln grell rot (= stärker), im Licht matter
	if _convert_t > 0.0:
		var glow := Color(1.0, 0.3, 0.1) if is_inf(_convert_t) else Color(0.55, 0.95, 0.85)   # Auferstandene glimmen
		for i in _mats.size():
			if not white:
				_mats[i].albedo_color = _base_colors[i].lerp(glow, 0.55)
		for m in _eye_mats:
			m.albedo_color = Color(0.8, 1.0, 0.95)
		return
	var dark := in_darkness()
	for m in _eye_mats:
		m.albedo_color = Color(1.0, 0.15, 0.1) if dark else Color(0.7, 0.35, 0.2)


# --- Hilfen zum Bauen ------------------------------------------------------

## 22.12. (Max: „modern und brutal“): eigener Körper mit Skelett (siehe Figur.enemy). Augen sitzen am Kopf.
func use_figure(kind: String, glow: float, size := 1.0, roles := {}) -> void:
	_fig = Figur.enemy(model, kind, glow, size, roles)
	_mats.append(_fig.mat)
	_base_colors.append(_fig.mat.albedo_color)
	add_eyes(0.0, 0.0, 0.0, 0.032 * size)
	ground_shadow(0.62 * size)


## Weicher Fleck unter den Füßen, damit die Figur auf dem Boden steht (billig: kein Schatten-Durchgang). r = Halbmesser (m).
static var _spot: GradientTexture2D

func ground_shadow(r: float) -> void:
	if _spot == null:
		_spot = GradientTexture2D.new()
		_spot.width = 64
		_spot.height = 64
		_spot.fill = GradientTexture2D.FILL_RADIAL
		_spot.fill_from = Vector2(0.5, 0.5)
		_spot.fill_to = Vector2(1.0, 0.5)
		_spot.gradient = Gradient.new()
		_spot.gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		_spot.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.8), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0)])
	var s := Sprite3D.new()
	s.texture = _spot
	s.axis = Vector3.AXIS_Y
	s.pixel_size = r * 2.0 / 64.0
	s.position.y = 0.03
	s.render_priority = -1
	model.add_child(s)


## Laufender Angriff (Ausholen mit rotem Kreis) wird abgebrochen – Verlorener und Boss überschreiben das.
func _interrupt() -> void:
	pass


## Einmalige Bewegung: "attack", "smash", "windup", "throw", fertig nach `time` s.
func pose(kind: String, time := 0.0) -> void:
	if _fig:
		_fig.enemy_act("attack" if kind == "smash" else kind, time)


func _fig_step(delta: float) -> void:
	var seen: bool = _sight == null or _sight.seen != 0
	_fig.enemy_update(delta, Vector2(velocity.x, velocity.z).length(), maxf(speed, 0.5), seen)
	if seen:   # Augen folgen dem Kopf (sie hängen direkt am Modell, damit sie im Dunkeln allein sichtbar bleiben)
		var h := _fig.head_transform()
		for i in _eye_nodes.size():
			_eye_nodes[i].global_position = h * Vector3(0.036 * (-1.0 if i == 0 else 1.0), 0.1, 0.1)


## Vorwarnung am Boden, wo ein schwerer Schlag landet (Verlorener, Boss): erst unsichtbar, dann show_warning().
func make_warning() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = PlaneMesh.new()
	mi.material_override = AshFx.material(preload("res://shaders/warnung.gdshader"), -1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	mi.visible = false
	add_child(mi)
	return mi


## k = 0 … 1 bis zum Treffer; der Rand zeigt von Anfang an die wahre Gefahr.
func show_warning(mi: MeshInstance3D, radius: float, k: float) -> void:
	mi.scale = Vector3(radius, 1.0, radius) * 1.08 / 0.96
	mi.material_override.set_shader_parameter("k", k)
	mi.material_override.set_shader_parameter("radius", radius)


func make_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	_mats.append(m)
	_base_colors.append(col)
	return m


## Starres Teil aus assets/look/gegner (Ramme, Lichtfresser).
func add_part(kind: String, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var m := Figur.baked("gegner/" + kind)
	m.emission_energy_multiplier = 1.8
	_mats.append(m)
	_base_colors.append(m.albedo_color)
	return add_mesh(load("res://assets/look/gegner/%s.res" % kind), m, pos, parent)


func add_mesh(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else model).add_child(mi)
	return mi


func add_eyes(height: float, forward: float, spread: float, size: float) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1, 0.2, 0.1)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA   # nach der Dunkelheits-Maske zeichnen: die Augen glühen hindurch
	_eye_mats.append(m)
	var s := SphereMesh.new()
	s.radius = size
	s.height = size * 2.0
	s.radial_segments = 6
	s.rings = 3
	for side in [-1, 1]:
		_eye_nodes.append(add_mesh(s, m, Vector3(side * spread, height, forward)))
		_eye_nodes[-1].visible = false   # leuchten nur im Dunkeln (enemy_sight), sonst glühen die Augen des Körpers


func add_collision(radius: float, height: float) -> void:
	var shape := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = height
	shape.shape = c
	shape.position.y = height / 2.0
	add_child(shape)


# --- Tagsüber defensiv (33. Chat, Wunsch Max) ------------------------------------------------------------------
# Am Tag greifen Gegner nicht an: Sie weichen vor Held und Bewohnern ins Dunkle zurück und lauern dort. Nur wer
# angegriffen wurde (gereizt, steckt Nachbarn an), wehrt sich. Belagerer, Eindringlinge und Bosse sind ausgenommen.
var _calm_from := Vector3.INF      # vor wem er gerade zurückweicht
var _calm_check := 0.0


func day_calm() -> bool:
	return Lights.night < 0.5 and _provoked_t <= 0.0 and siege_gate == null and not raider \
			and not is_in_group("boss")


func _calm_think(delta: float) -> Vector3:
	_prey = null
	_calm_check -= delta
	if _calm_check <= 0.0:
		_calm_check = 0.5
		_calm_from = Vector3.INF
		var best := Config.day_calm_distance
		if player_available() and flat_to_player().length() < best:
			best = flat_to_player().length()
			_calm_from = player.global_position
		for r in get_tree().get_nodes_in_group("residents"):
			if r.is_alive() and r.is_exposed():
				var d := global_position.distance_to(r.global_position)
				if d < best:
					best = d
					_calm_from = r.global_position
	if _calm_from == Vector3.INF:
		return _avoid_light(Vector3.ZERO)   # weit genug weg: lauern
	var away := global_position - _calm_from
	away.y = 0.0
	if away.length() < 0.05:
		away = Vector3(0, 0, -1)
	away = away.normalized()
	away.z -= 0.5   # lieber nach Norden, weg von der Mauer
	return _avoid_light(away.normalized() * speed * 0.8)


# --- Belagerung --------------------------------------------------------------

func _in_siege_mode() -> bool:
	if siege_gate == null or not is_instance_valid(siege_gate) or not siege_gate.is_intact():
		return false
	# steht der Hüter direkt daneben, wird er angegriffen
	if player_available() and flat_to_player().length() < Config.siege_player_engage:
		return false
	return true


## 24. Chat: im Trupp mitmarschieren – mit dem Trupp mitlaufen und den eigenen Platz halten. Wer weit zurückfällt
## (Baum, Fels im Weg), holt auf; wer lange festhängt, wird auf seinen Platz gesetzt.
func _march_think(delta: float) -> Vector3:
	var target: Vector3 = squad.slot(self)
	var v := target - global_position
	v.y = 0.0
	if v.length() > 10.0:
		_march_far += delta
		if _march_far > 5.0:
			_march_far = 0.0
			global_position = target
			return squad.vel
	else:
		_march_far = 0.0
	return (squad.vel + v * 1.5).limit_length(speed * 1.4)


var _siege_best := INF             # bisher kleinster Abstand zum Tor
var _siege_stuck := 0.0            # s ohne Fortschritt


## Zum Tor laufen und dagegen schlagen. Hängt ein Angreifer fest (Baum, Fels), springt er nach
## einigen Sekunden auf den Platz vor dem Tor – sonst bliebe die Belagerung offen, ohne dass man ihn findet.
func _siege_think(delta: float) -> Vector3:
	var target := siege_gate.global_position + Vector3(_gate_slot, 0, -1.2 - hit_radius)
	var v := target - global_position
	v.y = 0
	if v.length() > 0.5:
		if v.length() < _siege_best - 0.3:
			_siege_best = v.length()
			_siege_stuck = 0.0
		else:
			_siege_stuck += delta
			if _siege_stuck > 5.0:
				_siege_stuck = 0.0
				_siege_best = INF
				global_position = siege_gate.global_position + Vector3(randf_range(-5, 5), 0, -7.0)
		return v.normalized() * speed
	siege_gate.take_damage(gate_dps * (1.0 + (power - 1.0) * Config.gate_power_share) * delta)   # Torschaden wächst nur gedämpft mit
	if randf() < delta * 1.5:
		Sfx.play_at("gate", global_position, -8.0)
	# kleines Wackeln beim Schlagen (Figuren: schlagen immer wieder zu)
	if _fig:
		if not _fig.acting():
			pose("attack", randf_range(0.5, 0.9))   # jeder in seinem Takt
	else:
		model.rotation.x = sin(Time.get_ticks_msec() / 90.0) * 0.15
	return Vector3.ZERO



# --- Bewohner jagen ------------------------------------------------------------

## Sucht (ein paar Mal pro Sekunde) einen Bewohner draußen, der näher ist als der Hüter.
func _update_prey(delta: float) -> bool:
	if not hunts_residents:
		return false
	_hunt_cd -= delta
	_prey_check -= delta
	if _prey_check <= 0.0:
		_prey_check = 0.3
		_prey = null
		var best_d := Config.resident_hunt_range
		if player_available():
			best_d = minf(best_d, flat_to_player().length())
		for r in get_tree().get_nodes_in_group("prey"):
			if not r.is_alive() or not r.is_exposed():
				continue
			if shuns(r.global_position):
				continue   # wer im Licht steht, ist sicher – solange er nicht gereizt ist
			var d := global_position.distance_to(r.global_position)
			if d < best_d:
				best_d = d
				_prey = r
	return _prey != null and is_instance_valid(_prey) and _prey.is_alive()


## Zum Bewohner laufen und zuschlagen (im Dunkeln stärker, wie gegen den Hüter).
func _hunt_think(_delta: float) -> Vector3:
	var v := _prey.global_position - global_position
	v.y = 0
	if v.length() > 0.8 + hit_radius:
		return v.normalized() * speed
	if _hunt_cd <= 0.0 and not shuns(_prey.global_position):
		_hunt_cd = hunt_interval
		_maul(_prey)
		pose("smash")
	return Vector3.ZERO


## Schlag gegen einen Bewohner (oder Bekehrten).
func _maul(who: Node3D) -> void:
	who.take_damage(hunt_damage * power * Config.resident_damage_factor * Lights.by_time(Config.enemy_damage_day, Config.enemy_damage_night)
			* (1.0 + Config.dark_damage_bonus if in_darkness() else 1.0), self)



# --- Verlangsamen/Fesseln (Skills) ---------------------------------------------------------------------

func slow(t: float) -> void:
	_slow_t = maxf(_slow_t, t)


func root(t: float) -> void:
	if is_in_group("boss"):
		t /= 3.0
	_root_t = maxf(_root_t, t)


# --- Zustände der neuen Skills (20. Chat): verlangsamt (Aschesturm), gefesselt (Fessellicht) ---
func is_slowed() -> bool:
	return _slow_t > 0.0


func is_rooted() -> bool:
	return _root_t > 0.0


func is_frightened() -> bool:
	return _fear_t > 0.0


# --- Einbruch ins Lager ------------------------------------------------------------

## Eindringling: kämpft er gerade mit dem Helden? (Sonst bräche _physics_process sein Ausholen in jedem Bild ab.)
func _raid_fights() -> bool:
	return player_available() and flat_to_player().length() < Config.siege_player_engage


## Durchs zerbrochene Tor ins Lager, dann den nächsten wachen Bewohner jagen (Kriecher, Verlorene). Ist keiner in der Nähe,
## treten zwei von drei das Feuer aus (31.12.), der dritte plündert den Lagerplatz. Wer im Haus oder
## Unterstand schläft, ist sicher – und vor Kriechern auch, wer im Licht des Feuers oder einer Fackel steht. Hat ein Eindringling genug geraubt, flieht er damit durchs Tor.
func _raid_think(delta: float) -> Vector3:
	# steht der Hüter direkt daneben, wehrt er sich gegen ihn (eigenes Verhalten der Gegnerart)
	if _raid_fights():
		return _think(delta)
	var fort := get_tree().get_first_node_in_group("fortress")
	if fort == null:
		return Vector3.ZERO
	var p := global_position
	var wall_z := -12.0
	if _loot >= Config.raid_loot:
		# mit der Beute zurück durchs Tor in die Dunkelheit
		if p.z < wall_z - 8.0:
			get_tree().call_group("siege", "raider_escaped", self)
			queue_free()
			return Vector3.ZERO
		var out := Vector3(clampf(p.x, -1.5, 1.5), 0, wall_z - 10.0) if p.z < wall_z + 1.5 \
				else Vector3(clampf(p.x, -1.5, 1.5), 0, wall_z)
		return _raid_move(out, delta)
	# noch vor der Mauer: erst zum Tordurchgang
	if p.z < wall_z + 1.0:
		var gx := clampf(p.x, -1.8, 1.8)
		var target := Vector3(gx, 0, wall_z + 3.0) if absf(p.x) < 2.2 or p.z > wall_z - 2.0 \
				else Vector3(gx, 0, wall_z - 3.0)
		return _raid_move(target, delta)
	_raid_cd -= delta
	_raid_check -= delta
	if _raid_check <= 0.0 or _raid_target == null or not is_instance_valid(_raid_target):
		_raid_check = 0.5
		_raid_target = fort.stockpile if _plunders and not is_in_group("boss") else fort.fire
		if hunts_residents:
			var best_d := Config.raid_hunt_range
			for r in get_tree().get_nodes_in_group("prey"):
				if not r.is_alive() or r.global_position.z < wall_z or r.is_sheltered():
					continue
				# Kriecher scheuen das Licht auch im Lager: wer am Feuer oder an einer Fackel ist, ist vor ihnen sicher
				if hunt_avoids_light and Lights.fixed_source_at(r.global_position) != null:
					continue
				var d := p.distance_to(r.global_position)
				if d < best_d:
					best_d = d
					_raid_target = r
	if _raid_target == null:
		return Vector3.ZERO
	var v := _raid_target.global_position - p
	v.y = 0
	var reach := 0.9 + hit_radius + (0.0 if _raid_target.is_in_group("prey") else 1.2)
	if v.length() > reach:
		return _raid_move(_raid_target.global_position, delta)
	if _raid_cd <= 0.0:
		if _raid_target == fort.stockpile:
			_raid_cd = Config.raid_plunder_seconds
			_loot += fort.plunder(1)
			Sfx.play_at("gate", p, -10.0)
		elif _raid_target == fort.fire:
			_raid_cd = Config.raid_plunder_seconds
			_raid_target.tread(Config.fire_tread * (3.0 if is_in_group("boss") else 1.0))
		elif _raid_target.is_alive():
			_raid_cd = hunt_interval
			var amount := hunt_damage * power * Config.resident_damage_factor * Config.raid_damage_factor \
					* Lights.by_time(Config.enemy_damage_day, Config.enemy_damage_night)
			_raid_target.take_damage(amount, self)
	model.rotation.x = sin(Time.get_ticks_msec() / 90.0) * 0.15
	return Vector3.ZERO


## Zum Ziel laufen; hängt er fest (Haus, Mauerecke), weicht er eine Weile seitlich aus.
func _raid_move(target: Vector3, delta: float) -> Vector3:
	model.rotation.x = 0.0
	var v := target - global_position
	v.y = 0
	if v.length() < _raid_best - 0.3:
		_raid_best = v.length()
		_raid_stuck = 0.0
	else:
		_raid_stuck += delta
		if _raid_stuck > 1.5:
			_raid_stuck = 0.0
			_raid_best = INF
			_raid_side = 1.2 * (1.0 if randf() < 0.5 else -1.0)
	var dir := v.normalized()
	if absf(_raid_side) > 0.05:
		dir = (dir + Vector3(-dir.z, 0, dir.x) * _raid_side).normalized()
		_raid_side = move_toward(_raid_side, 0.0, delta * 0.8)
	return dir * speed



# --- Bekehrt (Aura „Bekehren“, zwölfter Chat) ---------------------------------------------
# Ein Bekehrter verlässt die Gruppe "enemies", kämpft gegen seine früheren Verbündeten und zerfällt am Ende
# zu Asche (keine EP). Ein bekehrter Lichtfresser kämpft nicht, sondern füllt die Laterne des Helden.

var _convert_t := 0.0
var _convert_blast := false
var _convert_target: Node3D = null
var reap := 0.0                    # m: als Diener mit The Gleaner trifft jeder Schlag auch alle um sein Ziel (builds/harvest.gd)
var _convert_check := 0.0
var _convert_cd := 0.0
var _rally_t := 0.0
var _rally_dmg := 0.0
var _rally_haste := 0.0
var _rally_spd := 0.0
var _shield := 0.0
var _shield_t := 0.0
var _shield_thorns := 0.0


## Wer hier bekehrt wird (die Horde macht daraus erst einen richtigen Kriecher, siehe horde_crawler.gd).
func embody() -> EnemyBase:
	return self


func is_converted() -> bool:
	return _convert_t > 0.0


func convert(duration: float, blast: bool) -> void:
	_convert_t = duration
	_convert_blast = blast
	remove_from_group("enemies")
	add_to_group("converts")
	siege_gate = null
	raider = false
	_prey = null
	_fear_t = 0.0
	_burn_time = 0.0
	_stagger_t = 0.0
	_mark_t = 0.0
	hp = max_hp
	_show_hp()
	model.rotation.x = 0.0
	if has_method("_set_sucking"):
		call("_set_sucking", false)
	_interrupt()   # Verlorener/Boss holte gerade aus
	var num := Label3D.new()
	num.set_script(DamageNumber)
	num.setup(0, Color(0.55, 0.95, 0.85))
	num.text = "converted!"
	get_parent().add_child(num)
	num.global_position = global_position + Vector3(0, _bar_height() + 0.5, 0)


## Am Morgen zerfallen die Auferstandenen (House of the Risen); wer auf Zeit bekehrt ist oder bleiben darf (builds/harvest.gd), nicht.
func crumble() -> void:
	if is_inf(_convert_t) and not has_meta("stays"):
		_convert_t = 0.001


func _end_convert() -> void:
	remove_from_group("converts")
	if _convert_blast:
		# Glutseele: zerbirst in Flammen
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.is_alive() and e.global_position.distance_to(global_position) <= Config.convert_blast_radius:
				e.take_damage(Config.convert_blast_damage * power, self)
				if e.is_alive():
					e.ignite(3.0, 4.0)
		Sfx.play_at("hit", global_position, -2.0)
	convert_ended.emit(self)


## Was tut ein Bekehrter? Den nächsten Gegner suchen und zuschlagen – sonst dem Helden folgen.
func _convert_think(delta: float) -> Vector3:
	if hunt_damage <= 0.0:
		# Lichtfresser: schwebt zum Held und gibt ihm Licht
		if player_available():
			player.lantern.fuel = minf(player.lantern.fuel + Config.convert_lantern * delta, player.lantern_max())
			var v := flat_to_player()
			if v.length() > 1.8:
				return v.normalized() * speed
		return Vector3.ZERO
	_convert_cd -= delta
	_convert_check -= delta
	if _convert_check <= 0.0 or _convert_target == null or not is_instance_valid(_convert_target) \
			or not _convert_target.is_alive() or not _convert_target.is_in_group("enemies"):
		_convert_check = 0.3
		_convert_target = null
		var best_d := Config.convert_seek
		for e in get_tree().get_nodes_in_group("enemies"):
			if not e.is_alive() or not e.has_method("is_converted"):
				continue
			var d := global_position.distance_to(e.global_position)
			if d < best_d:
				best_d = d
				_convert_target = e
	var spd := speed * (1.0 + _rally_spd if _rally_t > 0.0 else 1.0)
	if _convert_target == null:
		if player_available():
			var v := flat_to_player()
			if v.length() > 2.5:
				return v.normalized() * spd
		return Vector3.ZERO
	var w := _convert_target.global_position - global_position
	w.y = 0
	var reach: float = 0.8 + hit_radius + _convert_target.hit_radius
	if w.length() > reach:
		return w.normalized() * spd
	if _convert_cd <= 0.0:
		_convert_cd = Config.convert_interval / (1.0 + _rally_haste if _rally_t > 0.0 else 1.0)
		var dmg := hunt_damage * power * Config.convert_damage * (1.0 + _rally_dmg if _rally_t > 0.0 else 1.0)
		var at := _convert_target.global_position
		_convert_target.take_damage(dmg, self)
		if reap > 0.0:
			for e in player.runes._near(at, reap):
				e.take_damage(dmg, self)
			AshFx.wave(get_parent(), at, reap)
		model.rotation.x = 0.25
		get_tree().create_timer(0.12).timeout.connect(func(): if is_instance_valid(self): model.rotation.x = 0.0)
	return Vector3.ZERO


## Greift dieser Gegner gerade einen Bekehrten in der Nähe an?
func _update_convert_prey(delta: float) -> bool:
	if hunt_damage <= 0.0:
		return false
	if _prey != null and is_instance_valid(_prey) and (_prey.is_in_group("converts") or _prey.is_in_group("iron")) and _prey.is_alive() \
			and global_position.distance_to(_prey.global_position) < Config.convert_aggro + 2.0:
		_hunt_cd -= delta
		return true
	var conv := get_tree().get_nodes_in_group("converts") + get_tree().get_nodes_in_group("iron")
	if conv.is_empty():
		return false
	for c in conv:
		if c.is_alive() and global_position.distance_to(c.global_position) < Config.convert_aggro:
			_prey = c
			_hunt_cd -= delta
			return true
	return false


# Segen des Helden wirken auch auf Bekehrte
func ally_rally(dmg: float, haste: float, spd: float, t: float) -> void:
	_rally_t = t
	_rally_dmg = dmg
	_rally_haste = haste
	_rally_spd = spd


func ally_missing() -> float:
	return max_hp - hp


func ally_heal(amount: float) -> void:
	if not is_alive():
		return
	hp = minf(hp + amount, max_hp)
	_show_hp()


func ally_shield(amount: float, t: float, thorns: float) -> void:
	_shield = maxf(_shield, amount)
	_shield_t = t
	_shield_thorns = thorns
