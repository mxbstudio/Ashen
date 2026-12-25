## Miniatur-Look (Wunsch Max): Bildschirm-Effekt über der 3D-Welt, unter der Bedienung.
## Tilt-Shift-Optik: ein waagerechter Streifen ist scharf, oben und unten unscharf (shaders/miniature.gdshader). An/aus im Werte-Menü (Config.miniature).
extends CanvasLayer

var _rect: ColorRect
var _mat: ShaderMaterial
var _soft: Shader                 # mit Unschärfe (Miniatur an)
var _sharp: Shader                # 15.12. (FPS): nur Farbabstufung, ohne Mipmaps vom Bild


func _ready() -> void:
	layer = 0                      # über der 3D-Welt, unter der Bedienung (UI liegt auf Ebene 1)
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_soft = load("res://shaders/miniature.gdshader")
	_sharp = Shader.new()
	_sharp.code = "#define SHARP\n" + _soft.code
	_mat.shader = _soft
	_rect.material = _mat
	add_child(_rect)


func _process(_delta: float) -> void:
	var on: bool = Config.miniature or Config.look_grade > 0.0   # 60. Chat: Farbabstufung läuft auch ohne Miniatur
	if _rect.visible != on:
		_rect.visible = on
	if on:
		var r: bool = Config.readable   # 39. Chat: lesbar = Unschärfe und dunkler Rand nur noch ganz außen
		var mini := 1.0 if Config.miniature else 0.0
		var sh := _soft if Config.miniature and Config.miniature_blur > 0.0 and not Config.power_save else _sharp   # Akku sparen: ohne Mipmaps
		if _mat.shader != sh:
			_mat.shader = sh
		_mat.set_shader_parameter("grade", 0.65 if Lights.below else Config.look_grade)
		_mat.set_shader_parameter("grain", Config.look_grain * (0.25 if Lights.below else 1.0))
		_mat.set_shader_parameter("bloom", Config.look_bloom)
		_mat.set_shader_parameter("film", 1.0)
		_mat.set_shader_parameter("ash_world", 1.0 if Lights.below else 0.0)
		_mat.set_shader_parameter("moon", 0.0 if Lights.below else 1.0)
		var hz := Color(0.16, 0.17, 0.19).lerp(Color(0.09, 0.11, 0.145), Lights.night) * (0.0 if Lights.below else Config.look_haze * 0.3)   # kühl-grau am Tag (22.12.: vorher warm), kalt nachts
		_mat.set_shader_parameter("haze", Vector3(hz.r, hz.g, hz.b))
		_mat.set_shader_parameter("saturation", 1.3 if Lights.below else 1.05)
		_mat.set_shader_parameter("contrast", 1.1 if Lights.below else 1.0)
		_mat.set_shader_parameter("blur", Config.miniature_blur * (0.25 if r else 1.0) * mini)
		_mat.set_shader_parameter("inner", maxf(Config.miniature_inner, 0.25) if r else Config.miniature_inner)
		_mat.set_shader_parameter("soft", Config.miniature_soft)
		_mat.set_shader_parameter("darkness", Config.miniature_dark * (0.3 if r else 1.0) * mini)
		if Tusche.on:   # Farben und Rand macht tusche.gdshader
			for k in ["grade", "moon", "blur", "darkness", "film", "ash_world"]:
				_mat.set_shader_parameter(k, 0.0)
			_mat.set_shader_parameter("saturation", 1.0)
			_mat.set_shader_parameter("contrast", 1.0)
		# Wabern nur mit Wahnsinn (Wunsch Max): ab 20 langsam stärker, bei 100 voll
		var p := get_tree().get_first_node_in_group("player")
		var m: float = p.madness.value if p and p.get("madness") else 0.0
		_mat.set_shader_parameter("wave", Config.miniature_wave * clampf((m - 20.0) / 80.0, 0.0, 1.0))
		_mat.set_shader_parameter("madness", m / 100.0)
		var hud := get_tree().get_first_node_in_group("hud")
		_mat.set_shader_parameter("pull", hud.invert_pull() if hud else 2.0)   # Stufenaufstieg
