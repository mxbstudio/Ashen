## Kleiner Fund am Weg (22.12., outland.gd): kalte Feuerstelle, Gerippe oder Grab mit etwas Beute. Kommt der Held nah
## heran, wandert sie in seine Trage (soweit Platz ist). An manchen Gräbern lauert etwas.
class_name SmallFind
extends Node3D

const RANGE := 2.4

var loot := []                     # [Ware, Menge]
var ambush := false
var _left := 0
var _glint: Node3D
var _player: Node3D
var _told := false                 # „Hände voll“ nur einmal je Besuch


func _ready() -> void:
	_left = loot[1]
	_glint = Wegmarken.glow(Vector3(0, 0.5, 0), Color(0.9, 0.75, 0.5), 1.1, 0.35)
	add_child(_glint)


func _process(_delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	if _left <= 0 or _player == null or not _player.is_alive():
		return
	var d := global_position.distance_to(_player.global_position)
	if d > RANGE * 2.0:
		_told = false
	if d > RANGE:
		return
	if ambush:
		ambush = false
		get_tree().call_group("spawner", "spawn_miscast", global_position)
	var n := _left
	while n > 0 and _player.carry_total() + _player.goods_units(loot[0], n) > Config.carry_capacity:
		n -= 1
	if n > 0:
		_left -= n
		_player.goods[loot[0]] = _player.goods.get(loot[0], 0) + n
		_glint.visible = _left > 0
		Sfx.play("pickup", -4.0)
		get_tree().call_group("hud", "toast", "Found: %d %s" % [n, Goods.name_of(loot[0])])
	elif not _told:
		_told = true
		get_tree().call_group("hud", "toast", "Hands full – %d %s left here" % [_left, Goods.name_of(loot[0])])


func state() -> Array:
	return [_left] if _left < loot[1] else []


func restore(s: Array, _away: float) -> void:
	_left = int(s[0])
	ambush = false
	_glint.visible = _left > 0
