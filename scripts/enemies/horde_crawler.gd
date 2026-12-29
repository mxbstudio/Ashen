## Ein Kriecher der Horde (28.12.): für Skills, Wachen und Pfeile ein ganz normaler Gegner, aber ohne Körper, Skelett und
## eigene Rechnung – Laufen, Drängeln, Beißen und das Bild macht horde.gd für alle zusammen.
extends EnemyBase

const Crawler := preload("res://scripts/enemies/crawler.gd")

var horde: Horde
var at := Vector2.ZERO             # Stelle am Boden (x, z)
var vel := Vector2.ZERO
var yaw := 0.0
var size := 1.0
var lift := 0.0                    # so hoch steht er auf den anderen
var clip := "idle"
var phase := 0.0                   # Bilder in dieser Bewegung
var waits := true                  # sammelt sich mit seiner Welle
var narrow := 0.0                  # > 0: stieß an ein Hindernis, geht so lange von Zelle zu Zelle
var side := 1.0                    # so herum umkreist er sein Ziel
var born := 1.0                    # 1 → 0: formt sich aus Asche
var bite_cd := 0.0
var bite_t := 0.0                  # > 0: im Sprung, so lange bis zum Biss …
var victim: Node3D = null          # … in ihn


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 0
	collision_mask = 0
	set_physics_process(false)
	hit_radius = 0.4
	speed = Config.crawler_speed * randf_range(0.85, 1.15)
	hunt_damage = Config.crawler_damage
	gate_dps = Config.gate_dps_crawler
	xp = int(randf() < Config.horde_xp)
	shake = 0.04
	size = randf_range(0.84, 1.12)
	side = 1.0 if randf() < 0.5 else -1.0
	phase = randf() * 88.0
	bite_cd = randf_range(0.0, Config.crawler_attack_pause.x)
	power = power_on_day(_current_day(), 1.0)
	max_hp = Config.hp_crawler * life_at(power) * hp_scale
	hp = max_hp


func _bar_height() -> float:
	return 1.4


## Zu viele für Lebensbalken, und gereizt sind sie ohnehin alle.
func _show_hp() -> void:
	pass


func provoke() -> void:
	pass


func _crumble() -> void:
	play("die")


func play(what: String, from := 0.0) -> void:
	clip = what
	phase = from


func bite() -> void:
	if victim == player:
		hurt_player(Config.crawler_damage)
	else:
		_maul(victim)


## Bekehrt oder ins Lager eingebrochen: ab hier ein richtiger Kriecher an derselben Stelle.
func embody() -> EnemyBase:
	var e := Crawler.new()
	e.player = player
	e.siege_gate = siege_gate
	e.hp_scale = hp_scale
	get_parent().add_child(e)
	e.global_position = Vector3(at.x, 0.0, at.y)
	e.model.rotation.y = yaw
	e.hp = hp
	e.xp = xp
	horde.release(self)
	queue_free()
	return e
