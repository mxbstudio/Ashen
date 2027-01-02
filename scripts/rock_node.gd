## Abbaubarer Felsen draußen (Stein).
## Bleibt der Hüter daneben stehen, schlägt er Stein ab; Steinbrecher (Bewohner) ebenso.
## Der Felsen schrumpft mit jedem Stein; leer verschwindet er und wächst nach Config.rock_regrow wieder nach.
## Wie viel Stein noch drin ist, steht nur kurz über ihm, während jemand daran arbeitet.
extends Node3D

const LABEL_TIME := 3.0

var zone_id := ""                  # Felsen gehören zu keinem Arbeitsort (Zones.node_in_zone)
var ore := false                   # 22. Chat: Erzader (Ore Scar und Funde) – rostfarben, gibt beim Abbau ab und zu Eisenerz
var radius := 1.0                  # Größe (für Aussehen und Kollision)
var amount := 0
var _regrow := 0.0
var _mesh: Node3D
var _shape: CollisionShape3D
var _label: Label3D
var _label_t := 0.0


func _ready() -> void:
	add_to_group("rocks")
	amount = Config.rock_stone
	_mesh = LookProp.rock(position, radius, ore)   # 39. Chat: gemaltes Bild statt grauer Kugel
	add_child(_mesh)
	var body := StaticBody3D.new()
	_shape = CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius * 0.9
	cyl.height = 2.0
	_shape.shape = cyl
	_shape.position.y = 1.0
	body.add_child(_shape)
	add_child(body)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.fixed_size = true
	_label.pixel_size = 0.0008
	_label.font_size = 30
	_label.outline_size = 8
	_label.modulate = Color(0.85, 0.85, 0.95, 0.9)
	_label.position.y = radius + 1.2
	_label.visible = false
	add_child(_label)


## Schatten (16. Chat): solange Stein da ist, wirft der Fels einen Schatten (wird beim Abbauen kleiner).
func shadow_radius() -> float:
	if amount <= 0 or _mesh == null:
		return 0.0
	return radius * Config.shadow_rock_k * _mesh.scale.x


func _enter_tree() -> void:
	Lights.register_occluder.call_deferred(self)


func _exit_tree() -> void:
	Lights.unregister_occluder(self)


func is_available() -> bool:
	return amount > 0


## Abbau-Abstand: Rand des Felsens + etwas Luft.
func reach() -> float:
	return radius + 1.3


## Einen Stein abschlagen. sound = false: der Klang kommt aus der Hacken-Animation (Arbeiter, Figur.tool_hit).
func take_one(sound := true) -> bool:
	if amount <= 0:
		return false
	amount -= 1
	if sound:
		Sfx.play_at("pick", global_position, 0.0, 0.12)   # 21. Chat
	_hit()
	_label.text = ("%s: %d stone" % ["Ore Vein" if ore else "Rock", amount]) if amount > 0 else "mined out"
	_label.visible = true
	_label_t = LABEL_TIME
	if amount <= 0:
		_regrow = Config.rock_regrow
	_update()
	return true


## 18.12. (Max, Video „Make mining juicy“): 1 jeder Schlag lässt den Fels wackeln und hellt ihn auf, 2 Risse wachsen
## mit jedem Stein, 3 vor dem letzten glühen sie, 4 er zerbricht in Brocken, die aufschlagen, 5 Splitter fliegen zum
## Helden, wenn er selbst abbaut (Bewohner: nur 1–4).
func _hit() -> void:
	var body := _mesh.get_child(0) as GeometryInstance3D
	var k := 1.0 - float(amount) / Config.rock_stone
	body.set_instance_shader_parameter("crack", k * 0.95)
	body.set_instance_shader_parameter("crack_glow", 1.0 if amount == 1 else 0.0)
	if Config.impact > 0.0:
		var tw := create_tween()
		var side := Vector3(1, 0, -1).normalized()   # Bildschirm-waagrecht (Kamera um 45° gedreht)
		tw.tween_method(func(t: float) -> void:   # das Bild folgt nur Lage und Größe, nicht der Drehung
			body.set_instance_shader_parameter("hit_flash", maxf(1.0 - t * 3.0, 0.0))
			var sk := lerpf(0.45, 1.0, clampf(float(amount) / Config.rock_stone, 0.0, 1.0))
			_mesh.scale = Vector3.ONE * sk * (1.0 - 0.07 * sin(t * 20.0) * (1.0 - t))
			_mesh.position = side * 0.07 * sin(t * 26.0) * (1.0 - t), 0.0, 1.0, 0.35)
	if amount > 0:
		return
	var p := global_position + Vector3(0, radius * 0.6, 0)
	ImpactFx.chunks(get_parent(), p, radius, ore)
	ImpactFx.dust(get_parent(), global_position, Vector3.UP)
	Sfx.play_at("slam", global_position, -6.0, 0.15)
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl and pl.global_position.distance_to(global_position) < reach() + 0.8:
		get_tree().call_group("camera", "impact", 0.3)
		ImpactFx.splinters(get_parent(), p, pl, ore)


func _update() -> void:
	var k := clampf(float(amount) / Config.rock_stone, 0.0, 1.0)
	if amount >= Config.rock_stone and _mesh.get_child_count() > 0:   # nachgewachsen: ohne Risse
		(_mesh.get_child(0) as GeometryInstance3D).set_instance_shader_parameter("crack", 0.0)
		(_mesh.get_child(0) as GeometryInstance3D).set_instance_shader_parameter("crack_glow", 0.0)
	_mesh.visible = amount > 0
	_mesh.scale = Vector3.ONE * lerpf(0.45, 1.0, k)
	_shape.disabled = amount <= 0


func _process(delta: float) -> void:
	if _label_t > 0.0:
		_label_t -= delta
		if _label_t <= 0.0:
			_label.visible = false
	if amount <= 0:
		_regrow -= delta
		if _regrow <= 0.0:
			amount = Config.rock_stone
			_update()


## Zustand fürs Nachladen und den Spielstand (outland.gd); [] = unberührt. away = so lange war die Stelle nicht geladen.
func state() -> Array:
	return [amount, _regrow] if amount < Config.rock_stone else []


func restore(s: Array, away: float) -> void:
	amount = int(s[0])
	_regrow = float(s[1]) - away
	_update()
