## Dunkelheits-Maske (Wunsch Max, dreizehnter Chat): legt shaders/darkness.gdshader über das 3D-Bild und gibt ihm
## jedes Bild die Lichtquellen (die 48 nächsten zur Kamera), den Nacht-Anteil und die Stelle des Helden.
## An/aus im Werte-Menü (Config.darkness).
extends MeshInstance3D

const MAX_LIGHTS := 48
const MAX_OCC := 96          # Schattenwerfer insgesamt im Shader (16. Chat)
const MAX_OCC_PER_LIGHT := 16

var player: Node3D
var _mat: ShaderMaterial
var _buf: Array[Vector4] = []
var _occ: Array[Vector4] = []
var _light_occ: Array[Vector2] = []
var _view_dir := Vector2(0, 1)       # geglättete Blickrichtung des Helden (dreht weich mit)
var _mad_shown := 0.0                # Wahnsinn fürs Bild (gleitet weich nach)
var _siege_shown := 0.0
var _boss_shown := 0.0
# Baustein 5 (19. Chat): angezeigter Lichtkreis je Quelle – neue Lichter breiten sich aus, erlöschende werden verschluckt.
# Quelle -> [angezeigter Radius, Stelle x/z, Art]. Nur Bild: die Spiel-Logik nimmt weiter den echten Radius.
var _shown := {}
var _fort: Node = null
var _fog_t := 0.0                    # Hindernisse für den Nebel nur alle 0,3 s neu suchen
var _fog_obs: Array[Vector4] = []
var _siege: Node = null


func _ready() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mesh = q
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/darkness.gdshader")
	_mat.set_shader_parameter("noise_tex", load("res://shaders/smoke_noise.png"))   # Rauch und Ranken (19. Chat)
	_mat.render_priority = Material.RENDER_PRIORITY_MIN + 1   # vor Schrift, Flammen und Augen zeichnen (nur die Wege am Boden davor, 17. Chat)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0   # nie wegschneiden (die Ecken setzt der Shader)
	_buf.resize(MAX_LIGHTS)
	_occ.resize(MAX_OCC)
	_light_occ.resize(MAX_LIGHTS)
	_fog_obs.resize(32)


func _process(_delta: float) -> void:
	visible = Config.darkness
	if not visible:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	global_position = cam.global_position + (-cam.global_transform.basis.z) * 2.0   # immer vor der Kamera
	var focus: Vector3 = player.global_position if is_instance_valid(player) else cam.global_position
	var list := []
	var lamp_r := 0.0
	var lamp: Node3D = null
	var react := Config.look_react
	var seen := {}
	for s in Lights._sources:
		if not is_instance_valid(s):
			continue
		if s.is_in_group("hero_lantern"):
			lamp_r = s.get_light_radius()   # die Laterne des Helden: runde Lichtquelle am Helden (Shader)
			lamp = s
			continue
		var r: float = s.get_light_radius()
		var p: Vector3 = s.global_position
		var kind := _light_kind(s)
		if react:
			seen[s] = true
			var e = _shown.get(s)
			if e == null:
				e = [0.0 if r > 0.0 and Engine.get_process_frames() > 30 else r, p, kind]   # beim Laden nicht aufblühen
				_shown[s] = e
			# Ausbreiten: schnell, dann sanft auslaufen (~1,5 s); Erlöschen: ~1,2 s, dabei greifen die Ranken zu
			if r >= e[0]:
				e[0] = minf(r, e[0] + maxf(r - e[0], 0.3) * minf(1.0, _delta * 2.2))
			else:
				e[0] = maxf(r, e[0] - maxf(e[0], 1.0) * _delta * 0.8)
			e[1] = p
			e[2] = kind
			if e[0] <= 0.05:
				continue
			var k: float = kind + (10.0 if r < e[0] - 0.3 else 0.0)
			list.append([Vector2(p.x - focus.x, p.z - focus.z).length() - e[0], Vector4(p.x, p.z, e[0], k), s])
			continue
		if r <= 0.0:
			continue
		list.append([Vector2(p.x - focus.x, p.z - focus.z).length() - r, Vector4(p.x, p.z, r, kind), s])
	if react:
		# Quellen, die es nicht mehr gibt (abgerissen, verbraucht): noch kurz nachglimmen und verschluckt werden
		for s in _shown.keys():
			if seen.has(s):
				continue
			var e = _shown[s]
			e[0] -= maxf(e[0], 1.0) * _delta * 0.8
			if e[0] <= 0.05:
				_shown.erase(s)
				continue
			list.append([Vector2(e[1].x - focus.x, e[1].z - focus.z).length() - e[0],
					Vector4(e[1].x, e[1].z, e[0], e[2] + 10.0), null])
	else:
		_shown.clear()
	list.sort_custom(func(a, b): return a[0] < b[0])   # die nächsten zuerst – nur sie zeigen Schatten
	var n := mini(list.size(), MAX_LIGHTS)
	# Schatten (16. Chat): die Laterne des Helden zuerst, dann die nächsten Lichter – dieselben Listen wie in der Logik
	var used := 0
	var per := mini(Config.shadow_per_light, MAX_OCC_PER_LIGHT)
	var lamp_occ := Vector2.ZERO
	if lamp and lamp_r > 0.0:
		used = _put_occ(Lights.occluders_for(lamp), used, per)
		lamp_occ = Vector2(0, used)
		_mat.set_shader_parameter("lamp_pos", Vector2(lamp.global_position.x, lamp.global_position.z))
	for i in MAX_LIGHTS:
		_buf[i] = list[i][1] if i < n else Vector4.ZERO
		_light_occ[i] = Vector2.ZERO
		if i < n and i < Config.shadow_lights and used < MAX_OCC and list[i][2] != null:
			var start := used
			used = _put_occ(Lights.occluders_for(list[i][2]), used, per)
			_light_occ[i] = Vector2(start, used - start)
	_mat.set_shader_parameter("lights", _buf)
	_mat.set_shader_parameter("light_count", n)
	_mat.set_shader_parameter("occ", _occ)
	_mat.set_shader_parameter("light_occ", _light_occ)
	_mat.set_shader_parameter("lamp_occ", lamp_occ)
	_mat.set_shader_parameter("shadow_soft", Config.shadow_soft)
	_mat.set_shader_parameter("night", Lights.night)
	_mat.set_shader_parameter("hero", focus)
	if is_instance_valid(player) and player.get("view_dir") is Vector3:
		var f: Vector3 = player.view_dir   # dieselbe Richtung wie in der Logik (Lights.in_hero_view)
		_view_dir = Vector2(f.x, f.z).normalized()
	_mat.set_shader_parameter("view_dir", _view_dir)
	_mat.set_shader_parameter("view_cos", cos(deg_to_rad(minf(Config.hero_view_angle, 360.0) * 0.5)))
	_mat.set_shader_parameter("view_back", Config.hero_view_back)
	_mat.set_shader_parameter("lamp_r", lamp_r)
	_mat.set_shader_parameter("lamp_behind", Config.hero_lamp_behind)
	_mat.set_shader_parameter("lamp_all", 1.0 if Config.hero_lamp_all else 0.0)
	_mat.set_shader_parameter("view_only", 1.0 if Config.hero_view_only else 0.0)
	_mat.set_shader_parameter("view_offset", Config.hero_view_offset)
	_mat.set_shader_parameter("day_sight", Config.day_sight)
	_mat.set_shader_parameter("night_dark", Config.darkness_night)
	_mat.set_shader_parameter("day_dark", Config.darkness_day)
	_mat.set_shader_parameter("village_dark", Config.darkness_village)
	_mat.set_shader_parameter("village_sight", 1.0 if Config.village_sight else 0.0)
	# Dunkelheits-Look (19. Chat)
	_mat.set_shader_parameter("look_smoke", 1.0 if Config.look_smoke else 0.0)
	_mat.set_shader_parameter("look_tendrils", 1.0 if Config.look_tendrils else 0.0)
	_mat.set_shader_parameter("look_colors", 1.0 if Config.look_colors else 0.0)
	_mat.set_shader_parameter("look_ash", 1.0 if Config.look_ash else 0.0)
	var mad := 0.0
	if is_instance_valid(player) and player.get("madness") != null:
		mad = clampf(player.madness.value / 100.0, 0.0, 1.0)
	_mad_shown = move_toward(_mad_shown, mad, _delta * 0.2)
	_mat.set_shader_parameter("madness", _mad_shown)
	# Teil 2 (19. Chat): Nebel, Lichtschein, Nacht reagiert, Mond, aschiger Tag
	_mat.set_shader_parameter("look_fog", 1.0 if Config.look_fog else 0.0)
	_mat.set_shader_parameter("halo_count", mini(Config.look_halos, n) if Config.look_fog else 0)
	_mat.set_shader_parameter("look_react", 1.0 if react else 0.0)
	_mat.set_shader_parameter("look_moon", 1.0 if Config.look_moon else 0.0)
	_mat.set_shader_parameter("look_day", 1.0 if Config.look_day else 0.0)
	if _siege == null or not is_instance_valid(_siege):
		_siege = get_tree().get_first_node_in_group("siege")
	if _fort == null or not is_instance_valid(_fort):
		_fort = get_tree().get_first_node_in_group("fortress")
	var sg := 0.0
	var bs := 0.0
	if _siege:
		sg = 1.0 if _siege.active else 0.0
		bs = 1.0 if _siege.has_boss() else 0.0
	_siege_shown = move_toward(_siege_shown, sg, _delta * 0.25)
	_boss_shown = move_toward(_boss_shown, bs, _delta * 0.15)
	_mat.set_shader_parameter("siege", _siege_shown)
	_mat.set_shader_parameter("boss_night", _boss_shown)
	var morning := 0.0
	if _fort:
		var k: float = fposmod(_fort.day_time, Config.day_length) / Config.day_length
		morning = 1.0 - smoothstep(Config.dawn_share * 0.5, Config.work_share * 0.35, k)   # Nebel bis gut in den Vormittag
	_mat.set_shader_parameter("morning", morning)
	# Nebel strömt um Hindernisse (19. Chat): Bäume, Felsen, Gebäude rund um den Helden, Wind dreht langsam
	_fog_t -= _delta
	if _fog_t <= 0.0 and (Config.look_fog or morning > 0.0):
		_fog_t = 0.3
		var obs := Lights.obstacles_near(Vector2(focus.x, focus.z), 22.0, Config.look_fog_obs)
		for i in 32:
			_fog_obs[i] = Vector4(obs[i].x, obs[i].y, obs[i].z, 0.0) if i < obs.size() else Vector4.ZERO
		_mat.set_shader_parameter("fog_obs", _fog_obs)
		_mat.set_shader_parameter("fog_obs_count", obs.size())
	var wt := Time.get_ticks_msec() / 1000.0
	var wa := 1.05 + 0.5 * sin(wt * 0.013) + 0.2 * sin(wt * 0.037)
	_mat.set_shader_parameter("fog_amount", Config.look_fog_amount)
	_mat.set_shader_parameter("fog_wind", Vector2(cos(wa), sin(wa)) * Config.look_fog_wind)
	_mat.set_shader_parameter("tilt_on", 1.0 if Config.miniature else 0.0)
	_mat.set_shader_parameter("tilt_inner", Config.miniature_inner)
	_mat.set_shader_parameter("tilt_soft", Config.miniature_soft)


## Art der Lichtquelle für die Lichtfarbe im Shader (19. Chat): 0 Feuer, 1 Fackel, 2 Torfeuer, 3 Laterne, 4 Leuchtfeuer.
## Wird je Quelle einmal bestimmt und gemerkt.
func _light_kind(s: Node3D) -> float:
	if s.has_meta("light_kind"):
		return s.get_meta("light_kind")
	if s.get("lantern") is bool:   # Fackel, die zur Laterne ausgebaut werden kann – jedes Mal neu
		return 3.0 if s.lantern else 1.0
	var k := 1.0
	var sc: Script = s.get_script()
	var path := sc.resource_path if sc else ""
	if path.ends_with("fire.gd"):
		k = 0.0
	elif path.ends_with("gate_lamp.gd"):
		k = 2.0
	elif path.ends_with("lantern.gd"):
		k = 3.0
	elif path.ends_with("beacon.gd"):
		k = 4.0
	s.set_meta("light_kind", k)
	return k


## Schattenwerfer einer Lichtquelle hinten an die Liste für den Shader hängen; gibt den neuen Füllstand zurück.
func _put_occ(src: Array, used: int, per: int) -> int:
	for k in mini(src.size(), per):
		if used >= MAX_OCC:
			break
		var c: Vector3 = src[k]
		_occ[used] = Vector4(c.x, c.y, c.z, 0.0)
		used += 1
	return used
