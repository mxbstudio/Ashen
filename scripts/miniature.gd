## Miniatur-Look (Wunsch Max): Bildschirm-Effekt über der 3D-Welt, unter der Bedienung.
## Die Mitte ist scharf, der Rand unscharf (shaders/miniature.gdshader). An/aus im Werte-Menü (Config.miniature).
extends CanvasLayer

var _rect: ColorRect
var _mat: ShaderMaterial


func _ready() -> void:
	layer = 0                      # über der 3D-Welt, unter der Bedienung (UI liegt auf Ebene 1)
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/miniature.gdshader")
	_rect.material = _mat
	add_child(_rect)


func _process(_delta: float) -> void:
	var on: bool = Config.miniature
	if _rect.visible != on:
		_rect.visible = on
	if on:
		_mat.set_shader_parameter("blur", Config.miniature_blur)
		_mat.set_shader_parameter("inner", Config.miniature_inner)
		_mat.set_shader_parameter("darkness", Config.miniature_dark)
		_mat.set_shader_parameter("outer", maxf(Config.miniature_outer, Config.miniature_inner + 0.05))
		_mat.set_shader_parameter("light_from", Config.miniature_light)
		# Wabern nur mit Wahnsinn: ab 20 langsam stärker, bei 100 voll
		var p := get_tree().get_first_node_in_group("player")
		var m: float = p.madness.value if p and p.get("madness") else 0.0
		_mat.set_shader_parameter("wave", Config.miniature_wave * clampf((m - 20.0) / 80.0, 0.0, 1.0))
