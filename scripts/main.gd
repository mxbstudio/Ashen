## Hauptszene: verbindet die Teile des Spiels miteinander.
extends Node3D

const BossScript := preload("res://scripts/enemies/boss.gd")
const DayNightScript := preload("res://scripts/day_night.gd")

@onready var player: CharacterBody3D = $Player
@onready var fortress: Node3D = $Fortress
@onready var siege: Node = $Siege
@onready var main_menu: Control = $Menu/MainMenu

var boss_defeated := false         # für den Speicherstand


func _ready() -> void:
	player.died.connect(_on_player_died)
	fortress.fire_out.connect(_on_fire_out)
	siege.siege_ended.connect(_on_siege_ended)
	# Tag und Nacht: Licht der Welt folgt der Uhr der Festung
	var dn: Node = DayNightScript.new()
	dn.fortress = fortress
	dn.environment = $WorldEnvironment.environment
	dn.sky_light = $Moon
	add_child(dn)
	_spawn_boss()
	var crypt := Gruft.new()
	crypt.name = "Gruft"
	add_child(crypt)
	var dark := MeshInstance3D.new()   # Dunkelheits-Maske (dreizehnter Chat)
	dark.set_script(load("res://scripts/darkness.gd"))
	dark.player = player
	add_child(dark)
	var mini := CanvasLayer.new()
	mini.set_script(load("res://scripts/miniature.gd"))
	add_child(mini)
	get_tree().create_timer(5.0).timeout.connect(Boot.confirm)   # Update läuft (boot.gd)


## Kurzer Ziel-Hinweis beim Start eines neuen Laufs (vom Hauptmenü, 17.12.: nicht mehr beim Weiterspielen).
func intro() -> void:
	get_tree().call_group("hud", "toast", "The passage in the wall has gone unguarded for centuries.", 6.0)
	get_tree().call_group("hud", "toast", "Keep the fire burning, defend the gate.", 6.0)
	get_tree().call_group("hud", "toast", "They come every night. On night %d the Avatar of Darkness leads them." % Config.avatar_every, 6.0)
	get_tree().call_group("hud", "toast", "The vanguard is here – the main host follows on day %d, the stragglers on day %d." % [
			Config.troop2_day, Config.troop3_day], 7.0)
	if Run.treeless():
		get_tree().call_group("hud", "toast", "No tree grows here. The fire eats the dead: carry them in before the bell tolls, or they rise.", 9.0)
	get_tree().call_group("hud", "toast", "Build via “Build” – first a Cookfire (grain → porridge)%s." % ("" if Run.treeless()
			else ", then a Woodcutter's Hut by the grove"), 7.0)


## 31. Chat (FPS): die 3D-Welt in geringerer Auflösung zeichnen (Werte-Menü „Grafik: Auflösung 3D“) – Bedienung und
## Schrift bleiben scharf. Spart vor allem bei großen Bildschirmen (die Dunkelheit wird für jeden Bildpunkt gerechnet).
## 15.12.: „Auflösung automatisch“ – unter 40 FPS (2 s lang) eine Stufe gröber, bis 60 % der eingestellten Auflösung;
## über 55 FPS (4 s lang) wieder eine Stufe feiner. 31.12.: im Battery Saver (höchstens 30 FPS) gelten 25 und 28, sonst
## fiele das Bild dort immer auf die gröbste Stufe. Nach jedem Rückschritt wartet es doppelt so lange, damit es nicht pendelt.
var _auto_k := 1.0
var _slow_t := 0.0
var _fast_t := 0.0
var _patience := 4.0


func _process(delta: float) -> void:
	if Config.render_auto:
		var fps := Engine.get_frames_per_second()
		_slow_t = _slow_t + delta if fps < Config.eco(40, 25) else 0.0
		_fast_t = _fast_t + delta if fps > Config.eco(55, 28) else 0.0
		if _slow_t > 2.0 and _auto_k > 0.65:   # Stufen 1,0 … 0,6
			_auto_k -= 0.1
			_patience = minf(_patience * 2.0, 60.0)
			_slow_t = 0.0
		elif _fast_t > _patience and _auto_k < 0.95:
			_auto_k += 0.1
			_fast_t = 0.0
	else:
		_auto_k = 1.0
	var s := clampf(Config.render_scale * _auto_k * Config.eco(1.0, 0.75), 0.3, 1.0)
	if not is_equal_approx(get_viewport().scaling_3d_scale, s):
		get_viewport().scaling_3d_scale = s


func _spawn_boss() -> void:
	var boss: EnemyBase = BossScript.new()
	boss.player = player
	$Enemies.add_child(boss)
	boss.global_position = Outland.BOSS_POS
	boss.home = boss.global_position
	boss.defeated.connect(_on_boss_defeated)
	# Arena gut auffindbar machen: dunkelrotes Glühen
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.8, 0.1, 0.08)
	glow.light_energy = 1.6
	glow.omni_range = 13.0
	glow.shadow_enabled = false
	glow.position = Outland.BOSS_POS + Vector3(0, 4, 0)
	add_child(glow)


func _on_player_died() -> void:
	# Beim Tod vergeht Zeit: die Festung verbraucht weiter Holz und Nahrung,
	# und die nächste Belagerung rückt näher.
	fortress.advance(Config.death_time_loss)
	get_tree().call_group("hud", "toast", "%d seconds have passed" % int(Config.death_time_loss))


func _on_boss_defeated() -> void:
	boss_defeated = true
	get_tree().call_group("hud", "toast", "The Captain has fallen …")
	get_tree().call_group("hud", "toast", "The Avatar's first storm will be weaker.")


func _on_siege_ended(held: bool, avatar: bool) -> void:
	if held:
		fortress.mood_shock(10.0, "held")   # gehalten: die Bewohner schöpfen Mut
	if avatar:
		get_tree().call_group("hud", "toast", ("The Avatar is broken. He will gather himself until night %d." if held
				else "The Avatar withdraws. He will return on night %d.") % (fortress.day + Config.avatar_every), 8.0)


func _on_fire_out() -> void:
	main_menu.show_end("The fire has gone out",
			"The darkness has swallowed the camp.\nThe passage is lost.", false)
