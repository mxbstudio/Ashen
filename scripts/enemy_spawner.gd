## Lässt im Gelände immer wieder Gegner erscheinen – im Dunkeln, außer Sichtweite des Hüters.
## Höchstens Config.max_enemies gleichzeitig (Leistung im Handy-Browser).
## Brennen draußen Fackeln, schickt die Dunkelheit ab und zu einen Lichtfresser los, der eine löschen will.
extends Node3D

const Crawler := preload("res://scripts/enemies/crawler.gd")
const LightEater := preload("res://scripts/enemies/lighteater.gd")
const Lost := preload("res://scripts/enemies/lost.gd")
const Restless := preload("res://scripts/enemies/wiedergaenger.gd")
const WorldScript := preload("res://scripts/world.gd")
const SaveScript := preload("res://scripts/save_game.gd")
## Erzfeind (19.12., Ahnengruft): Gegnerart → Skript (Run.BEARERS)
const BEARER_SCRIPTS := {"crawler": Crawler, "lighteater": LightEater, "lost": Lost,
	"shieldbearer": preload("res://scripts/enemies/shieldbearer.gd"), "slinger": preload("res://scripts/enemies/slinger.gd"),
	"breaker": preload("res://scripts/enemies/breaker.gd")}

@export var player: Node3D
@export var enabled := true

var _timer := 1.0
var _raid_timer := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("spawner")
	_rng.randomize()
	_raid_timer = Config.torch_raid_interval


func alive_count() -> int:
	return get_tree().get_nodes_in_group("enemies").size()


func _process(delta: float) -> void:
	if not enabled or player == null:
		return
	_raid_step(delta)
	_timer -= delta
	if _timer > 0.0:
		return
	# Tag und Nacht: nachts kommt öfter Nachschub und es streifen mehr Gegner umher
	_timer = Lights.by_time(Config.spawn_interval_day, Config.spawn_interval_night)
	var limit := roundi(Lights.by_time(Config.max_enemies_day, Config.max_enemies))
	# Sitzt der Hüter sicher am Feuer, streifen nur halb so viele Gegner umher
	if Lights.fixed_source_at(player.global_position) != null:
		limit /= 2
	var free_slots := limit - alive_count()
	if free_slots <= 0:
		return
	# Mischung: meist Kriecher-Rudel, manchmal Lichtfresser oder ein Verlorener (nachts öfter)
	var lost_share := Lights.by_time(Config.lost_share_day, Config.lost_share_night)
	var roll := _rng.randf()
	if roll < 0.55 * (1.0 - lost_share) / 0.8:
		_spawn_group(Crawler, mini(_rng.randi_range(3, 4), free_slots))
	elif roll < 1.0 - lost_share:
		_spawn_group(LightEater, 1)
	else:
		_spawn_group(Lost, 1)


func _spawn_group(script: Script, count: int, center := Vector3.INF) -> void:
	if center == Vector3.INF:
		center = _find_spawn_point()
	if center == Vector3.INF:
		return
	SpawnRift.open_at(self, center, func() -> void:   # 18.12.: Glutriss, Strudel, dann steigen sie auf
		for i in count:
			var e: EnemyBase = script.new()
			e.player = player
			add_child(e)
			e.global_position = center + Vector3(_rng.randf_range(-1.2, 1.2), 0, _rng.randf_range(-1.2, 1.2))
			e.rise(), 1.0 if count < 3 else 1.3)


## 16.12.: ein unbestatteter Toter steht draußen im Dunkeln wieder auf (fortress._restless_rise).
func spawn_restless(dead: String) -> void:
	var p := Vector3(_rng.randf_range(-20, 20), 0, _rng.randf_range(-34, -24))   # im Dunkeln vor der Mauer
	for attempt in 10:
		if Lights.fixed_source_at(p, Config.spawn_light_margin) == null:
			break
		p = Vector3(_rng.randf_range(-24, 24), 0, _rng.randf_range(-40, -24))
	SpawnRift.open_at(self, p, func() -> void:
		var e: EnemyBase = Restless.new()
		e.res_name = dead
		e.player = player
		add_child(e)
		e.global_position = p
		e.rise())


## 19.12. Patzer (combat.perform): ein Glutriss reißt ein paar Schritte neben dem Helden auf, Kriecher steigen heraus.
func spawn_miscast(pos: Vector3) -> void:
	var a := _rng.randf() * TAU
	_spawn_group(Crawler, 2, pos + Vector3(cos(a), 0, sin(a)) * 4.5)


## 19.12. Ahnengruft: der Erzfeind trägt die Maske des letzten verlorenen Laufs – stark, im Dunkeln sichtbar.
## Erschlagen: die Maske kehrt in die Gruft zurück (nemesis_slain).
func spawn_nemesis() -> void:
	var p := _find_spawn_point()
	if p == Vector3.INF:
		return
	var m: Dictionary = Run.nemesis
	SpawnRift.open_at(self, p, func() -> void:
		var e: EnemyBase = BEARER_SCRIPTS.get(m.get("bearer", "lost"), Lost).new()
		e.player = player
		e.hp_scale = Config.nemesis_hp
		e.set_meta("nemesis", true)
		add_child(e)
		e.global_position = p
		e.power *= Config.nemesis_power
		e.xp *= 10
		e.siege_marked = true
		e.rise()
		get_tree().call_group("hud", "toast", "%s's mask glints in the dark – a %s bears it." % [Run.mask_title(m),
				Run.FOES[m.get("bearer", "lost")].trim_suffix("s")], 6.0), 1.4)


static func nemesis_slain(hud_tree: SceneTree) -> void:
	var e: Dictionary = SaveScript.erbe()
	for m in e.get("crypt", []):
		if m.get("held", false) and m["id"] == Run.nemesis.get("id"):
			m.erase("held")
	SaveScript.erbe_write(e)
	hud_tree.call_group("hud", "toast", "You took back %s's mask – it rests in the crypt again." % Run.mask_title(Run.nemesis), 6.0)
	Run.nemesis = {}


## Sucht eine dunkle Stelle mit genug Abstand zum Hüter und zum Feuer.
func _find_spawn_point() -> Vector3:
	for attempt in 30:   # 24. Chat: mehr Versuche (größerer Abstand zum Licht)
		var p := Vector3(_rng.randf_range(WorldScript.OUT_MIN.x + 3.0, WorldScript.OUT_MAX.x - 3.0), 0,
				_rng.randf_range(WorldScript.OUT_MIN.y + 3.0, -20.0))   # 21. Chat: ganze (größere) Karte
		if absf(p.x) < 8.0 and p.z > -24.0:
			continue   # nicht direkt vor dem Tor
		if p.distance_to(player.global_position) < Config.spawn_min_distance:
			continue
		if _near_resident(p):
			continue
		if Lights.fixed_source_at(p, Config.spawn_light_margin) != null:
			continue
		if p.distance_to(WorldScript.BOSS_POS) < 14.0:
			continue   # nicht in der Boss-Arena
		return p
	return Vector3.INF


## Raubzug: ein Lichtfresser fliegt zu einer zufälligen brennenden Fackel.
func _raid_step(delta: float) -> void:
	if Lights.night < 0.5:
		return   # 33. Chat: am Tag keine Raubzüge
	_raid_timer -= delta * Config.raid_speed_night
	if _raid_timer > 0.0:
		return
	_raid_timer = Config.torch_raid_interval
	if alive_count() >= Config.max_enemies:
		return
	var lit := []
	for t in get_tree().get_nodes_in_group("torches") + get_tree().get_nodes_in_group("fire_pits") \
			+ get_tree().get_nodes_in_group("outpost_torches"):
		if t.is_burning():
			lit.append(t)
	if lit.is_empty():
		return
	var torch: Node3D = lit[_rng.randi() % lit.size()]
	# Startpunkt: im Dunkeln, ein Stück von der Fackel entfernt, nicht direkt beim Hüter
	for attempt in 20:
		var a := _rng.randf() * TAU
		var p := torch.global_position + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(16.0, 24.0)
		if not WorldScript.is_outside(p, 2.0) or (absf(p.x) < 8.0 and p.z > -24.0):
			continue
		if p.distance_to(player.global_position) < Config.spawn_min_distance:
			continue
		if Lights.fixed_source_at(p, Config.spawn_light_margin) != null:
			continue
		var e: EnemyBase = LightEater.new()
		e.player = player
		e.torch_target = torch
		add_child(e)
		e.global_position = p
		return



## Steht ein Bewohner draußen in der Nähe? (Dort sollen keine Gegner aus dem Nichts erscheinen.)
func _near_resident(p: Vector3) -> bool:
	for r in get_tree().get_nodes_in_group("residents"):
		if r.is_exposed() and p.distance_to(r.global_position) < 12.0:
			return true
	return false
