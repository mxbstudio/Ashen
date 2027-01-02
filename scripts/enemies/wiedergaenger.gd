## Wiedergänger (16.12., Max): ein toter Bewohner, den niemand bestattet hat, steht in einer der nächsten Nächte draußen
## wieder auf – in seiner Kleidung, mit seinem Namen über dem Kopf. Kämpft wie ein Verlorener (holt sichtbar aus),
## hat aber weniger Leben. Erschlagen findet er Ruhe: das Dorf fasst sich (wie bei einer Trauerfeier).
## Der Friedhof mit Totengräber verhindert das (fortress.life.restless, bury_next).
extends "res://scripts/enemies/lost.gd"

var res_name := ""                 # vor add_child setzen
var _rise_t := 0.0


func _build() -> void:
	super._build()
	is_lost = false
	bleeds = 0.7
	max_hp = Config.hp_restless
	hit_radius = 0.5


func _body() -> void:
	use_figure("wiedergaenger", 1.6)
	var l := Label3D.new()
	l.text = res_name
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.pixel_size = 0.0008
	l.font_size = 26
	l.outline_size = 8
	l.modulate = Color(0.75, 0.75, 0.8, 0.85)
	l.position.y = 2.2
	model.add_child(l)


func _ready() -> void:
	super._ready()
	pose("rise")   # steht vom Boden auf
	_rise_t = 2.0


func _physics_process(delta: float) -> void:
	if _rise_t > 0.0 and is_alive():
		_rise_t -= delta
		_fig_step(delta)
		return
	super._physics_process(delta)


func _bar_height() -> float:
	return 2.0


func _die() -> void:
	super._die()
	if is_converted():
		return   # vom House of the Risen: er wird Asche, niemand findet Trost
	var f := get_tree().get_first_node_in_group("fortress")
	if f:
		f.life.restless_rest(res_name)
