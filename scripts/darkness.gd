## Licht und Dunkelheit: ein bildfüllendes Rechteck über dem 3D-Bild bekommt jedes Bild die Lichtquellen (die 48 nächsten
## zur Kamera), die Lichtkarte und den Nacht-Anteil. Oben malt es die Aschewelt (shaders/aschewelt.gdshader, 24.12.: das
## Licht brennt Löcher in die Nacht), in der Gruft nur Finsternis (shaders/darkness.gdshader).
extends MeshInstance3D

const MAX_LIGHTS := 48
const MAX_OCC := 96          # Schattenwerfer insgesamt im Shader (16. Chat)
const MAX_OCC_PER_LIGHT := 16
const MAX_FIGURES := 48
const MAX_COLD := 8          # kalte Lichtflecken im Shader (20. Chat)

const HordeCrawler := preload("res://scripts/enemies/horde_crawler.gd")

var player: Node3D
var _mat: ShaderMaterial              # Gruft
var _ash_mat: ShaderMaterial          # Aschewelt …
var _figure_mat: ShaderMaterial       # … und dieselbe noch einmal nur für die Figuren (next_pass, Stencil)
var _shared: Array = []               # Namen ihrer gemeinsamen Werte
var _defs := "?"                     # Fassung der Shader, siehe _pick_shaders
var _ground: AshMap
var _map: SubViewport               # Lichtkarte (15.12., FPS): Lichtkreise und Schatten in kleiner Auflösung
var _map_mat: ShaderMaterial
var _buf: Array[Vector4] = []
var _occ: Array[Vector4] = []
var _light_occ: Array[Vector2] = []
var _mad_shown := 0.0                # Wahnsinn fürs Bild (gleitet weich nach)
var _siege_shown := 0.0
var _boss_shown := 0.0
# Baustein 5 (19. Chat): angezeigter Lichtkreis je Quelle – neue Lichter breiten sich aus, erlöschende werden verschluckt.
# Quelle -> [angezeigter Radius, Stelle x/z, Art]. Nur Bild: die Spiel-Logik nimmt weiter den echten Radius.
var _shown := {}
var _siege: Node = null
var _cold: Array[Vector4] = []
var _cold_col: Array[Vector4] = []
var _day_omni: OmniLight3D = null   # 30. Chat: Tageslicht am Helden (wie „Morgengrauen“), siehe Config.day_glow
var ash: MeshInstance3D = null       # Asche als 3D-Teilchen (20. Chat) – bekommt die Lichter von hier


func _ready() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mesh = q
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/darkness.gdshader")
	_mat.set_shader_parameter("noise_tex", load("res://shaders/smoke_noise.png"))   # Rauch und Ranken (19. Chat)
	_mat.render_priority = Material.RENDER_PRIORITY_MIN + 1   # vor Schrift, Flammen und Augen zeichnen (nur die Wege am Boden davor, 17. Chat)
	_ash_mat = ShaderMaterial.new()
	_ash_mat.shader = Shader.new()
	_ash_mat.set_shader_parameter("pave_tex", preload("res://assets/look/pflaster.png"))
	_ash_mat.set_shader_parameter("ash_tex", preload("res://assets/look/asche.png"))
	_ash_mat.set_shader_parameter("noise_tex", preload("res://assets/look/rausch.png"))
	LanternRoad.show_in(_ash_mat)
	_ash_mat.render_priority = _mat.render_priority
	_figure_mat = ShaderMaterial.new()
	_figure_mat.shader = Shader.new()
	_figure_mat.render_priority = _mat.render_priority
	_ash_mat.next_pass = _figure_mat
	_ground = AshMap.new()
	add_child(_ground)
	_ash_mat.set_shader_parameter("ground_map", _ground.get_texture())
	_map = SubViewport.new()
	_map.disable_3d = true
	_map.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_map_mat = ShaderMaterial.new()
	_map_mat.shader = load("res://shaders/light_map.gdshader")
	_map_mat.set_shader_parameter("noise_tex", _mat.get_shader_parameter("noise_tex"))
	_map_mat.set_shader_parameter("look_tendrils", 0.0)   # Ranken aus (19. Chat), nur erlöschende Lichter greifen noch zu
	var rect := ColorRect.new()
	rect.material = _map_mat
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map.add_child(rect)
	add_child(_map)
	_mat.set_shader_parameter("light_map", _map.get_texture())
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0   # nie wegschneiden (die Ecken setzt der Shader)
	_buf.resize(MAX_LIGHTS)
	_occ.resize(MAX_OCC)
	_light_occ.resize(MAX_LIGHTS)
	_cold.resize(MAX_COLD)
	_cold_col.resize(MAX_COLD)
	ash = MeshInstance3D.new()
	ash.set_script(load("res://scripts/ash_fall.gd"))
	add_child(ash)   # top_level: liegt fest in der Welt, folgt nicht der Maske


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	global_position = cam.global_position + (-cam.global_transform.basis.z) * 2.0   # immer vor der Kamera
	_place_map(cam, _delta)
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
			lamp_r = s.glow_radius()   # die Laterne des Helden: runde Lichtquelle am Helden (Shader)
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
	var t := Time.get_ticks_msec() * 0.001
	for g in Lights.glows:   # 45. Chat: Fenster und Laternen der Gebäude (nur Bild, keine Schatten)
		if is_instance_valid(g):
			var p := g.global_position
			var ph := float(g.get_instance_id() % 97)   # leichtes Flackern, jedes Licht für sich (15.12.)
			var r: float = g.get_meta("glow_r") * (1.0 + 0.04 * sin(t * 5.3 + ph) + 0.025 * sin(t * 12.1 + ph * 1.7))
			list.append([Vector2(p.x - focus.x, p.z - focus.z).length() - r, Vector4(p.x, p.z, r, g.get_meta("glow_kind", 3.0)), null])
	list.sort_custom(func(a, b): return a[0] < b[0])   # die nächsten zuerst – nur sie zeigen Schatten
	var n := mini(list.size(), MAX_LIGHTS)
	# Schatten (16. Chat): die Laterne des Helden zuerst, dann die nächsten Lichter – dieselben Listen wie in der Logik
	var used := 0
	var per := mini(Config.shadow_per_light, Config.eco(MAX_OCC_PER_LIGHT, 8))
	var lamp_occ := Vector2.ZERO
	if lamp and lamp_r > 0.0:
		used = _put_occ(Lights.occluders_for(lamp), used, per)
		lamp_occ = Vector2(0, used)
		_map_mat.set_shader_parameter("lamp_pos", Vector2(lamp.global_position.x, lamp.global_position.z))
	for i in MAX_LIGHTS:
		_buf[i] = list[i][1] if i < n else Vector4.ZERO
		_light_occ[i] = Vector2.ZERO
		if i < n and i < mini(Config.shadow_lights, Config.eco(MAX_LIGHTS, 4)) and used < MAX_OCC and list[i][2] != null:
			var start := used
			var src: Array = Lights.occluders_for(list[i][2])
			if Config.shadow_figure > 0.0 and src.size() < per:
				src = src + _figures(list[i][1], per - src.size())
			used = _put_occ(src, used, per)
			_light_occ[i] = Vector2(start, used - start)
	_map_mat.set_shader_parameter("lights", _buf)
	_map_mat.set_shader_parameter("light_count", n)
	_map_mat.set_shader_parameter("occ", _occ)
	_map_mat.set_shader_parameter("light_occ", _light_occ)
	_map_mat.set_shader_parameter("lamp_occ", lamp_occ)
	_map_mat.set_shader_parameter("shadow_soft", Config.shadow_soft)
	_map_mat.set_shader_parameter("night", Lights.night)
	_map_mat.set_shader_parameter("hero", focus)
	_map_mat.set_shader_parameter("lamp_r", lamp_r)
	_map_mat.set_shader_parameter("day_sight", Config.day_sight)
	_map_mat.set_shader_parameter("day_glow", Config.day_glow)
	_update_day_omni()
	_map_mat.set_shader_parameter("fade", Config.light_fade)
	var mad := 0.0
	if is_instance_valid(player) and player.get("madness") != null:
		mad = clampf(player.madness.value / 100.0, 0.0, 1.0)
	_mad_shown = move_toward(_mad_shown, mad, _delta * 0.2)
	_map_mat.set_shader_parameter("madness", _mad_shown)
	if _siege == null or not is_instance_valid(_siege):
		_siege = get_tree().get_first_node_in_group("siege")
	var sg := 0.0
	var bs := 0.0
	if _siege:
		sg = 1.0 if _siege.active else 0.0
		bs = 1.0 if _siege.has_boss() else 0.0
	_siege_shown = move_toward(_siege_shown, sg, _delta * 0.25)
	_boss_shown = move_toward(_boss_shown, bs, _delta * 0.15)
	_pick_shaders()
	var cave := Lights.below and not Lights.mist
	var mat := _mat if cave else _ash_mat
	if material_override != mat:
		material_override = mat
	mat.set_shader_parameter("madness", _mad_shown)
	_update_figures(mat, _delta)
	_update_cold(focus, mat)
	if cave:
		_mat.set_shader_parameter("flood", 1.0 if Figur.deep > 0.0 else 0.0)
		_mat.set_shader_parameter("dark_color", Lights.air[0])
		_mat.set_shader_parameter("smoke_color", Lights.air[1])
		_mat.set_shader_parameter("lights", _buf)   # nur für den Lichtschein um Flammen
		for m in GruftBau.mirrors:
			m.set_shader_parameter("lights", _buf)
			m.set_shader_parameter("light_count", mini(n, 12))
		_mat.set_shader_parameter("halo_count", mini(mini(Config.look_halos, Config.eco(MAX_LIGHTS, 4)), n))
		_mat.set_shader_parameter("brightness", clampf(Config.brightness, 0.0, 1.0))
	else:
		_update_ash(lamp, lamp_r, n)
	# Asche (20. Chat): dieselben Lichter (die nächsten zum Helden)
	if ash:
		var lp := Vector2(lamp.global_position.x, lamp.global_position.z) if lamp else Vector2.ZERO
		ash.update(_buf, n, focus, lp, lamp_r, _spark_sources(list, n))


## Figuren für Look und Nebel: Held und Gegner zuerst (im vollen Dorf reichten die Plätze sonst nicht), die Horde zeichnet sich selbst.
## Art: 1 Held, 2 Gegner, 3 Bewohner; 2,9 = ungesehen, dann bleibt der Nebel über ihm zu und verrät ihn nicht.
func _update_figures(mat: ShaderMaterial, delta: float) -> void:
	var foes := PackedVector4Array()
	var folk := PackedVector4Array()
	for f in _ground.figures():
		if not f.has_meta("marked"):
			f.set_meta("marked", true)
			Umriss.mark(f)
		var at := Vector4(f.global_position.x, f.global_position.z, f.get_meta("tall", 2.4), 1.0)
		if f == player:
			foes.append(at)
		elif f.is_in_group("prey"):
			at.w = 3.0
			folk.append(at)
		elif not f is HordeCrawler:
			var shut := move_toward(f.get_meta("shut", 0.9), 0.0 if f.get_meta("seen", true) else 0.9, delta * 2.5)
			f.set_meta("shut", shut)
			at.w = 2.0 + shut
			foes.append(at)
	foes.append_array(folk)
	mat.set_shader_parameter("figure_count", mini(foes.size(), Config.eco(MAX_FIGURES, 16)))
	foes.resize(MAX_FIGURES)
	mat.set_shader_parameter("figures", foes)


## Battery Saver (SPAR: weniger Feuer und Spiegelschritte, gleicher Look) und echte Spiegelungen (MIRROR) sind eigene Fassungen: Aus kostet so nichts.
func _pick_shaders() -> void:
	var defs := ("#define SPAR\n" if Config.power_save else "") + ("#define MIRROR\n" if Config.reflections else "")
	if defs != _defs:
		_defs = defs
		var code: String = preload("res://shaders/aschewelt.gdshader").code
		_ash_mat.shader.code = defs + code
		_figure_mat.shader.code = "#define FIGURE\n" + defs + code
		_shared = _ash_mat.shader.get_shader_uniform_list().map(func(u): return u["name"])
		GruftBau.mirror.code = defs + preload("res://shaders/gruft_spiegel.gdshader").code


## Aschewelt: Lichter (die Laterne des Helden zuerst), Aschekarte und Stimmung der Nacht.
func _update_ash(lamp: Node3D, lamp_r: float, n: int) -> void:
	var fires := _buf.duplicate()
	if lamp and lamp_r > 0.0:
		fires.push_front(Vector4(lamp.global_position.x, lamp.global_position.z, lamp_r, 5.0))
		_ash_mat.set_shader_parameter("flare", lamp.ember_light())
		n += 1
	fires.resize(MAX_LIGHTS)
	_ash_mat.set_shader_parameter("lights", fires)
	_ash_mat.set_shader_parameter("light_count", mini(n, MAX_LIGHTS))
	Unmaking.it.show_in(_ash_mat)
	if Lights.mist:   # Monsterwelt: fern der Karte, hier verschwindet nichts
		_ash_mat.set_shader_parameter("unmake_area", Vector4(-5e5, -9.9e5, 1e6, 1e6))
		_ash_mat.set_shader_parameter("unmake_near", 0.0)
	_ash_mat.set_shader_parameter("flood", 1.0 if Lights.mist and Figur.deep > 0.0 else 0.0)
	_ash_mat.set_shader_parameter("ground_center", _ground.center)
	_ash_mat.set_shader_parameter("ground_size", _ground.extent)
	for m in [_ash_mat] + Lights.mapped:
		m.set_shader_parameter("night", Lights.night)
		m.set_shader_parameter("moon", 1.0 + (0.96 - Config.darkness_night) * 2.5 + (Config.brightness - 0.45) * 1.5)
		m.set_shader_parameter("light_map", _map.get_texture())
	_ash_mat.set_shader_parameter("haze", Config.look_haze)
	_ash_mat.set_shader_parameter("siege", _siege_shown)
	_ash_mat.set_shader_parameter("boss_night", _boss_shown)
	_ash_mat.set_shader_parameter("dawn", Moments.dawn if Moments.dawn < 1.0 else 0.0)
	for k in _shared:
		_figure_mat.set_shader_parameter(k, _ash_mat.get_shader_parameter(k))


## Lichtkarte über den sichtbaren Boden legen: Achsen wie das Bild (rechts, von der Kamera weg), Config.light_map_m
## Meter je Punkt. Nach hinten etwas mehr Rand, weil hohe Wände oben im Bild am Boden weiter hinten stehen.
func _place_map(cam: Camera3D, delta: float) -> void:
	var vp := get_viewport().get_visible_rect().size
	var h := cam.size if cam.keep_aspect == Camera3D.KEEP_HEIGHT else cam.size * vp.y / vp.x
	var w := h * vp.x / vp.y
	var b := cam.global_transform.basis
	var right := Vector2(b.x.x, b.x.z).normalized()
	var fwd := Vector2(-b.z.x, -b.z.z).normalized()
	var depth := h / sin(deg_to_rad(-cam.rotation_degrees.x))   # sichtbare Bodentiefe
	var back := 3.0
	var ahead := 12.0
	var size := Vector2(w + 6.0, depth + back + ahead)
	var mpp: float = maxf(Config.light_map_m, 0.05) * Config.eco(1.0, 1.7)   # Akku sparen: Lichtkarte gröber
	var res := Vector2i((size / mpp / 16.0).ceil()) * 16   # in 16er-Schritten (Zoom)
	if _map.size != res:
		_map.size = res
	size = Vector2(res) * mpp
	var cp := cam.global_position
	var dir := -b.z
	var g := cp + dir * (-cp.y / minf(dir.y, -0.001))   # Bildmitte am Boden
	var c := Vector2(g.x, g.z) + fwd * (ahead - back) * 0.5
	for m in [_mat, _ash_mat, _map_mat] + Lights.mapped:
		m.set_shader_parameter("map_center", c)
		m.set_shader_parameter("map_right", right)
		m.set_shader_parameter("map_fwd", fwd)
		m.set_shader_parameter("map_size", size)
	if not Lights.below or Lights.mist:
		_ground.follow(c, right, fwd, size, delta)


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
	s.set_meta("light_kind", k)
	return k


## 17.12. (Midjourney-Bild): Held und Bewohner im Licht werfen lange Schatten vom Feuer weg – nur Bild, die Sicht-Regeln
## (Lights.in_shadow) bleiben ohne Figuren. l = (x, z, Radius, Art) des Lichts; höchstens n, die nächsten zuerst.
func _figures(l: Vector4, n: int) -> Array:
	var out := []
	var lp := Vector2(l.x, l.y)
	for f in get_tree().get_nodes_in_group("prey") + get_tree().get_nodes_in_group("player"):
		var fp := Vector2(f.global_position.x, f.global_position.z)
		var d := fp.distance_to(lp)
		if d > Config.shadow_figure + 0.3 and d < l.z * 0.9:
			out.append([d, Vector3(fp.x, fp.y, Config.shadow_figure)])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out.slice(0, n).map(func(e): return e[1])


## Schattenwerfer einer Lichtquelle hinten an die Liste für den Shader hängen; gibt den neuen Füllstand zurück.
func _put_occ(src: Array, used: int, per: int) -> int:
	for k in mini(src.size(), per):
		if used >= MAX_OCC:
			break
		var c: Vector3 = src[k]
		_occ[used] = Vector4(c.x, c.y, c.z, 0.0)
		used += 1
	return used


## Kaltes Licht (20. Chat, nur Bild – die Sicht-Regeln bleiben): Kirche, Runen am Boden und
## Segen leuchten kalt-bläulich bzw. in ihrer Farbe in die Dunkelheit. Die nächsten MAX_COLD zum Helden gehen an den Shader.
func _update_cold(focus: Vector3, mat: ShaderMaterial) -> void:
	var on: bool = Config.look_cold
	var list := []
	if on:
		var t := Time.get_ticks_msec() / 1000.0
		for b in get_tree().get_nodes_in_group("buildings"):
			if b.get("kind") == "altar" and b.built and b.level >= 3:
				list.append([b.global_position, 5.0, Color(0.45, 0.6, 1.0), 0.55 + 0.05 * sin(t * 0.7)])
		for w in get_tree().get_nodes_in_group("wegmarke"):   # 21.12.: Schein der Wegmarken (Wegmarken.gd)
			if not w.is_visible_in_tree():
				continue   # vom Rand der Welt verschluckt
			list.append([w.global_position, w.get_meta("r"), w.get_meta("col"), w.get_meta("k") * (0.9 + 0.1 * sin(t * 1.3 + w.position.x))])
		var keep := []
		for f in Lights.cold_flashes:
			var left: float = f[3] - t
			if left <= 0.0:
				continue
			keep.append(f)
			var k: float = left / f[4]
			list.append([f[0], f[1] * (1.2 - 0.2 * k), f[2], 0.9 * k * k])   # erst hell, dann verblassend
		Lights.cold_flashes = keep
	for e in list:
		e.append(Vector2(e[0].x - focus.x, e[0].z - focus.z).length() - e[1])
	list.sort_custom(func(a, b): return a[4] < b[4])
	var n := mini(list.size(), MAX_COLD)
	for i in MAX_COLD:
		if i < n:
			var e = list[i]
			_cold[i] = Vector4(e[0].x, e[0].z, e[1], e[3])
			_cold_col[i] = Vector4(e[2].r, e[2].g, e[2].b, 1.0)
		else:
			_cold[i] = Vector4.ZERO
			_cold_col[i] = Vector4.ZERO
	mat.set_shader_parameter("cold", _cold)
	mat.set_shader_parameter("cold_col", _cold_col)
	mat.set_shader_parameter("cold_count", n)


## Flammen für die Funken (20. Chat): die nächsten brennenden Feuer, Fackeln, Torfeuer, Leuchtfeuer (keine Laternen,
## keine erlöschenden). Gibt Vector4 (x, y der Flamme, z, Art) zurück, höchstens 8.
func _spark_sources(list: Array, n: int) -> Array:
	var out := []
	if Config.look_sparks <= 0:
		return out
	for i in n:
		if out.size() >= 8:
			break
		var s = list[i][2]
		var k := int(list[i][1].w)
		if s == null or not is_instance_valid(s) or k == 3 or k >= 10:
			continue
		var f = s.get("_flame")
		if f is Node3D:
			var p: Vector3 = f.global_position
			out.append(Vector4(p.x, p.y, p.z, k))
		elif k == 2:   # Torfeuer: zwei Feuerschalen links und rechts vom Tor
			for side in [-1.0, 1.0]:
				var p: Vector3 = s.to_global(Vector3(side * 3.6, 1.2, 0))
				out.append(Vector4(p.x, p.y, p.z, k))
		else:
			var p: Vector3 = s.global_position
			out.append(Vector4(p.x, p.y + (0.45 if k == 0 else 1.5), p.z, k))
	return out.slice(0, 8)


## 30. Chat (Max): Am Tag hängt am Helden ein echtes, fahl-goldenes Licht wie beim „Morgengrauen“ (dawn_light.gd) –
## es wird mit der Dämmerung schwächer und ist nachts aus. Hinter dem Helden deckt die Maske es ab.
func _update_day_omni() -> void:
	if not is_instance_valid(player):
		return
	var k := (1.0 - Lights.night) * Config.day_glow
	if _day_omni == null:
		if k <= 0.0:
			return
		_day_omni = OmniLight3D.new()
		_day_omni.light_color = Color(1.0, 0.93, 0.78)
		_day_omni.omni_attenuation = 0.6
		_day_omni.shadow_enabled = false
		_day_omni.position.y = 5.0
		player.add_child(_day_omni)
	_day_omni.omni_range = Config.day_sight * 1.3
	_day_omni.light_energy = 3.5 * k
	_day_omni.visible = k > 0.01
