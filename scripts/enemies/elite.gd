## Runenträger (29.12., Max: Elitegegner nach Vorbild Diablo 4): In ihm steckt eine Glutrune. Sie macht ihn größer und zäher,
## gibt ihm eine Zusatzkraft (POWERS, alle mit Vorwarnung am Boden) und schwebt als Stein über ihm. Fällt er, fällt die Rune.
## Hängt als Kind an einem gewöhnlichen Gegner: Elite.make(gegner, rune).
class_name Elite
extends Node3D

## Rune -> [Beiname, s zwischen zwei Einsätzen, s Vorwarnung, Halbmesser (m), Kraft]. Nur Runen dieses Laufs tauchen auf.
const POWERS := {
	"glut": ["Cinderbound", 6.0, 1.0, 6.5, "glut"],    # Glutwelle läuft von ihm weg: hindurchdashen
	"flink": ["Swiftbound", 5.0, 0.8, 9.0, "stein"],
	"hall": ["Echobound", 5.0, 1.0, 8.0, "glut"],
	"dorn": ["Thornbound", 5.0, 1.1, 2.4, "dorn"],     # Dornen brechen aus, wo der Held steht: weggehen
	"stein": ["Stonebound", 7.0, 0.9, 11.0, "stein"],   # Kette reißt den Helden heran: dashen
	"wacht": ["Wardbound", 8.0, 0.8, 6.0, "wacht"],     # Aschekuppeln schützen alle um ihn, ihn selbst nicht: ihn zuerst erschlagen
	"nacht": ["Nightbound", 9.0, 1.0, 3.5, "nacht"],    # ruft Kriecher aus Glutrissen
	"knochen": ["Bonebound", 9.0, 1.0, 3.5, "nacht"],
	"schlund": ["Mawbound", 6.0, 0.9, 9.0, "stein"],
	"kette": ["Chainbound", 7.0, 0.9, 11.0, "stein"],
	"stille": ["Hushbound", 5.0, 1.1, 2.4, "dorn"],
	"hort": ["Hoardbound", 6.0, 1.0, 6.5, "glut"],
	"schwur": ["Oathbound", 8.0, 0.8, 6.0, "wacht"],
}

var rune := "glut"
var _e: EnemyBase
var _stone: MeshInstance3D
var _name: Label3D
var _t := 2.5                      # s bis zum nächsten Einsatz
var _cast := -1.0                  # >= 0: Vorwarnung läuft
var _at := Vector3.ZERO
var _wave := -1.0                  # >= 0: Halbmesser der laufenden Glutwelle
var _wave_from := Vector3.ZERO


static func make(e: EnemyBase, id: String) -> void:
	var x := Elite.new()
	x.name = "Elite"
	x.rune = id
	x._e = e
	e.max_hp *= Config.elite_hp
	e.hp = e.max_hp
	e.power *= Config.elite_power
	e.xp *= Config.elite_xp
	e.hit_radius *= Config.elite_size
	e._base_scale *= Config.elite_size
	e.model.scale = e._base_scale
	e._fig.glow *= 2.2
	e._fig.set_glow(1.0)
	e._hp_bar.position.y *= Config.elite_size
	e.add_child(x)


func _ready() -> void:
	_stone = RuneFx.stone(rune, 1.15)
	add_child(_stone)
	_name = Label3D.new()
	_name.text = POWERS[rune][0]
	_name.font = preload("res://assets/ui/fonts/text.tres")
	_name.font_size = 40
	_name.outline_size = 10
	_name.pixel_size = 0.0062
	_name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name.no_depth_test = true
	_name.modulate = AshFx.BONE
	_name.position.y = _e._bar_height() * Config.elite_size + 0.22
	add_child(_name)
	_e.died.connect(func(_x: EnemyBase) -> void: _fall())


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var t := Time.get_ticks_msec() / 1000.0
	_stone.global_position = _e.global_position + Vector3(0, _e._bar_height() * Config.elite_size + 1.0 + sin(t * 1.7) * 0.08, 0)
	_stone.global_basis = cam.global_basis * Basis(Vector3.UP, sin(t * 0.9) * 0.3) * Basis.from_scale(Vector3.ONE * 1.15)
	var full := clampf(1.0 - _t / float(POWERS[rune][1]), 0.0, 1.0)   # der Stein füllt sich bis zum nächsten Einsatz
	(_stone.material_override as ShaderMaterial).set_shader_parameter("fill", 1.0 if _cast >= 0.0 else full)
	(_stone.material_override as ShaderMaterial).set_shader_parameter("heat", 2.2 if _cast >= 0.0 else 1.3)


func _physics_process(delta: float) -> void:
	if not _e.is_alive() or _e._convert_t > 0.0:
		visible = false
		return
	visible = _e._sight.seen == 2
	_wave_step(delta)
	if not _e.player_available() or _e.flat_to_player().length() > 14.0:
		return
	if _cast >= 0.0:
		_cast -= delta
		if _cast < 0.0:
			_release()
		return
	_t -= delta
	if _t <= 0.0 and not _e.is_staggered():
		_t = POWERS[rune][1]
		_cast = POWERS[rune][2]
		_e.casting = _cast   # bleibt stehen
		_at = _e.player.global_position if POWERS[rune][4] == "dorn" else _e.global_position
		RuneFx.seal(_e.get_parent(), _at, rune, POWERS[rune][3] if POWERS[rune][4] == "dorn" else 2.6, _cast + 0.5, 1.6)
		Sfx.play_at("omen", _at, -6.0, 0.1)


func _release() -> void:
	var world := _e.get_parent()
	var r: float = POWERS[rune][3]
	Sfx.play_at("slam", _at, -6.0, 0.1)
	match POWERS[rune][4]:
		"glut":
			_wave = 0.5
			_wave_from = _e.global_position
			AshFx.wave(world, _wave_from, r, 0.0, r / Config.elite_wave_speed, 0.0, 1.3)
		"dorn":
			RuneFx.spikes(world, _at, r)
			if _near(_at, r):
				_e.hurt_player(Config.elite_damage)
		"stein":
			var to: Vector3 = _e.player.global_position
			AshFx.chain(world, _e, null, to)
			if _near(_e.global_position, r) and not _e.player.is_dashing():
				_e.player.drag_to(_e.global_position + _e.flat_to_player().normalized() * (_e.hit_radius + 1.0))
				_e.hurt_player(Config.elite_damage * 0.4)
		"wacht":
			for f in get_tree().get_nodes_in_group("enemies"):
				if f != _e and f is EnemyBase and not f is Horde.Member and f.is_alive() and f.global_position.distance_to(_e.global_position) < r:
					f.ally_shield(f.max_hp * 0.6, 6.0, 0.0)
					AshDome.on(f, 6.0)
		"nacht":
			for i in 3:
				var a := TAU * i / 3.0 + randf()
				world._spawn_group(world.Crawler, 1, _e.global_position + Vector3(cos(a), 0, sin(a)) * r)


## Trifft den Helden, wenn die Front über ihn läuft; ein Dash geht hindurch.
func _wave_step(delta: float) -> void:
	if _wave < 0.0:
		return
	var was := _wave
	_wave += Config.elite_wave_speed * delta
	var d: float = Vector2(_e.player.global_position.x - _wave_from.x, _e.player.global_position.z - _wave_from.z).length()
	if d >= was - 0.3 and d < _wave and d < POWERS[rune][3]:
		_e.hurt_player(Config.elite_damage)
		_wave = -1.0
	elif _wave > POWERS[rune][3]:
		_wave = -1.0


func _near(p: Vector3, r: float) -> bool:
	return Vector2(_e.player.global_position.x - p.x, _e.player.global_position.z - p.z).length() < r


func _fall() -> void:
	visible = false
	RuneFx.fire(_e.get_parent(), _e.global_position, 2.5)
