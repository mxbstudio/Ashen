## Beute (18.12., Max, Video „Make loot juicy“): 1 der Fund fliegt in hohem Bogen aus dem Boss und landet in Asche,
## 2 schwebt eine Handbreit über dem Boden und dreht sich, 3 Lichtsäule in der Farbe der Seltenheit, 4 Glutfunken
## steigen auf, 5 kommt der Held nah (oder nach PICK_AUTO s), fliegt er zu ihm, der Name steht ruhig in der Bildmitte.
## grant: gibt den Fund dem Helden und liefert seinen Namen.
## 19.12. (Max): auch die Totenmaske vor dem Tor (kind "mask", place): liegt von Anfang an, kommt nie von selbst,
## über ihr steht, was sie gibt und nimmt – wer sie aufhebt, trägt sie.
class_name LootDrop
extends Node3D

const ARC := 0.75                  # s Flug aus dem Boss
const PICK_RANGE := 2.6            # m – so nah muss der Held kommen
const PICK_AUTO := 20.0            # s – dann kommt der Fund von selbst
const FLY := 0.4                   # s Flug zum Helden
const RUNE := 0.9                  # m hoch ist ein Runenstein
const FILL := [0.35, 1.3]          # s nach der Landung: Glut läuft in sein Zeichen, danach brennt sich das Siegel ein

## Kleine Beute aus Brocken: [Farbe, Glanz, Form eines Brockens, Kern glüht]
const CHUNKS := {
	"asche": [Color.BLACK, 0.0, Vector3.ONE, true], "glass": [Color.BLACK, 0.0, Vector3.ONE, true],
	"eisen": [Color(0.5, 0.52, 0.56), 0.7, Vector3.ONE, true],
	"holz": [Color(0.2, 0.13, 0.08), 0.0, Vector3(0.6, 0.6, 3.2), false],     # Splitter der Ramme
	"holzkohle": [Color(0.035, 0.033, 0.032), 0.0, Vector3(1.0, 0.8, 1.5), true],
	"stoff": [Color(0.24, 0.2, 0.17), 0.0, Vector3(2.4, 0.2, 1.7), false],    # Lumpen
	"haeute": [Color(0.2, 0.1, 0.08), 0.0, Vector3(2.8, 0.15, 1.4), false],    # Flughaut
}

var col := Color.WHITE
var title := ""
var kind := "rune"                 # "rune", "talisman", "glass", "heart", "mask" oder eine Ware (CHUNKS)
var info := ""                     # Text über dem Fund (Maske: Segen und Last)
var art: Texture2D                 # 20.12.: Bild der Maske (MaskArt)
var _grant: Callable
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _t := 0.0
var _fly := -1.0
var _item: Node3D
var _beam: ShaderMaterial
var _rune: MeshInstance3D
var _rune_id := ""
var _player: Node3D


static func drop(parent: Node, from: Vector3, c: Color, what: String, k: String, grant: Callable, text := "",
		pic: Texture2D = null) -> LootDrop:
	var d := LootDrop.new()
	d.art = pic
	d.col = c
	d.title = what
	d.kind = k
	d.info = text
	d._grant = grant
	var a := randf() * TAU
	d._from = from + Vector3(0, 1.2, 0)
	d._to = from + Vector3(cos(a), 0, sin(a)) * randf_range(2.0, 3.0)
	parent.add_child(d)
	d.global_position = d._from
	return d


## Liegt schon am Boden (ohne Flug aus dem Boss) und wartet auf den Helden.
static func place(parent: Node, at: Vector3, c: Color, what: String, k: String, text: String, grant: Callable,
		pic: Texture2D = null) -> void:
	var d := drop(parent, at, c, what, k, grant, text, pic)
	d._to = at
	d._t = ARC - 0.001


func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player")
	_item = Node3D.new()
	add_child(_item)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.35, 0.25, 0.12) if kind == "talisman" else Color.BLACK
	m.metallic = 0.8 if kind == "talisman" else 0.0
	m.roughness = 0.55
	m.emission_enabled = true
	m.emission = col * 0.6
	var g := MeshInstance3D.new()
	if kind == "mask":   # Totenmaske (20.12.): ihr Bild aus dem Lauf, stets dem Blick zugewandt
		var sp := Sprite3D.new()
		sp.texture = art
		sp.pixel_size = 0.8 / art.get_height()
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.position.y = 0.15
		_item.add_child(sp)
	elif kind == "talisman":   # Talisman: Ring mit Stein in der Mitte
		var t := TorusMesh.new()
		t.inner_radius = 0.17
		t.outer_radius = 0.26
		g.mesh = t
		g.rotation.x = PI / 2.0
		var gem := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.08
		s.height = 0.16
		gem.mesh = s
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.albedo_color = col.lightened(0.2)
		gem.material_override = gm
		_item.add_child(gem)
	elif CHUNKS.has(kind) or kind == "heart":   # Asche, Schwarzglas (24.12.): verkohlte Brocken um einen glimmenden Kern
		var look: Array = CHUNKS.get(kind, CHUNKS["asche"])
		m.albedo_color = look[0]
		m.metallic = look[1]
		var core := StandardMaterial3D.new()
		core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		core.albedo_color = col
		m.emission_enabled = false
		for i in 7:
			var c := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = look[2] * (0.15 if i == 0 else randf_range(0.1, 0.17))
			c.mesh = b
			c.material_override = core if i == 0 and look[3] else m
			if kind == "heart":
				c.scale = Vector3.ONE * (2.3 if i == 0 else 1.25)
			c.position = Vector3.ZERO if i == 0 else Vector3(cos(i * 1.05), randf_range(-0.6, 0.6), sin(i * 1.05)) * 0.13
			c.rotation = Vector3(randf(), randf(), randf()) * TAU
			_item.add_child(c)
	else:          # Rune (24.12.): Basaltstein, dessen Zeichen sich beim Schweben mit Glut füllt
		_rune_id = info
		_rune = RuneFx.stone(info, RUNE)
		_rune.top_level = true
		add_child(_rune)
		info = ""
	if g.mesh:
		g.material_override = m
		_item.add_child(g)
	var bm := ImpactFx.beam(col, 2.5 if CHUNKS.has(kind) else 9.0, 0.2)   # Lichtsäule (leuchtet erst nach der Landung)
	_beam = bm.material_override
	add_child(bm)
	if info != "":
		var l := Label3D.new()
		l.text = title + "\n" + info
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.fixed_size = true
		l.pixel_size = 0.0009
		l.font_size = 26
		l.outline_size = 8
		l.no_depth_test = true
		l.modulate = col.lightened(0.45)
		l.position.y = 1.0
		add_child(l)
	else:
		Sfx.play_at("swing", _from, -6.0, 0.1)


func _process(delta: float) -> void:
	_t += delta
	if _fly >= 0.0:
		_fly_step(delta)
		return
	if _t < ARC:   # 1 im Bogen heraus, wirbelnd
		var k := _t / ARC
		global_position = _from.lerp(_to + Vector3(0, 0.45, 0), k) + Vector3(0, 3.2 * 4.0 * k * (1.0 - k), 0)
		_item.rotation = Vector3(k * 9.0, k * 6.0, 0)
		if _rune:
			_hold_rune(-1.0 + k)
		return
	if _t - delta < ARC:   # Landung
		ImpactFx.dust(get_parent(), _to, Vector3.UP)
		Sfx.play_at("gate", _to, -12.0, 0.1)
		_sparks()
	var since := _t - ARC
	# 2 schwebt und dreht sich (richtet sich nach der Landung auf)
	global_position = _to + Vector3(0, 0.55 + 0.06 * sin(since * 2.2), 0)
	_item.rotation.x = lerp_angle(_item.rotation.x, 0.0, minf(delta * 6.0, 1.0))
	_item.rotation.z = lerp_angle(_item.rotation.z, 0.0, minf(delta * 6.0, 1.0))
	_item.rotation.y += delta * 1.4
	# 3 Lichtsäule wächst auf
	var late: float = FILL[1] if _rune else 0.0
	_beam.set_shader_parameter("energy", clampf((since - late) / 0.4, 0.0, 1.0))
	if _rune:
		if since >= late and since - delta < late:
			RuneFx.seal(get_parent(), _to, _rune_id, 1.7, 3.5)
			ImpactFx.sparks(get_parent(), global_position, 30)
			Lights.cold_flash(_to, 5.0, AshFx.EMBER, 1.6)
			Sfx.play("chime", 3.0, 0.0, Runes.pitch(_rune_id))
			Sfx.play_at("slam", _to, -6.0, 0.0)
		_hold_rune(since)
	# 5 einsammeln
	if _player and since > late * 1.7 and (since > PICK_AUTO and kind != "mask" or _flat(_player.global_position).distance_to(_flat(global_position)) < PICK_RANGE):
		_fly = 0.0
		_from = global_position


func _fly_step(delta: float) -> void:
	_fly += delta
	var k := minf(_fly / FLY, 1.0)
	var target := _player.global_position + Vector3(0, 1.1, 0)
	global_position = _from.lerp(target, k * k) + Vector3(0, 0.8 * sin(PI * k), 0)
	_item.scale = Vector3.ONE * (1.0 - 0.6 * k)
	if _rune:
		_hold_rune(9.0, 1.0 - 0.6 * k)
	_beam.set_shader_parameter("energy", 1.0 - k)
	if k >= 1.0:
		var name_txt: String = _grant.call()
		_player.runes.gathered()
		ImpactFx.sparks(get_parent(), target, 18)
		if CHUNKS.has(kind):   # kleine, häufige Beute: nur eine leise Meldung
			get_tree().call_group("hud", "toast", name_txt)
			Sfx.play("pickup")
		else:
			get_tree().call_group("hud", "found", title, name_txt, col)
			Sfx.play("levelup", -6.0, 0.0)
		queue_free()


## Runenstein zur Kamera gedreht; since = s seit der Landung (< 0: er wirbelt noch)
func _hold_rune(since: float, size := 1.0) -> void:
	var eye := get_viewport().get_camera_3d().global_basis
	var spin := maxf(-since, 0.0)
	_rune.global_position = global_position + Vector3(0, 0.3, 0)
	_rune.global_basis = eye.rotated(eye.y, spin * 7.0 + 0.3 * sin(_t * 1.3)).rotated(eye.z, spin * 2.0 + 0.04).scaled(
			Vector3.ONE * RUNE * size)
	var m: ShaderMaterial = _rune.material_override
	m.set_shader_parameter("fill", clampf(inverse_lerp(FILL[0], FILL[1], since), 0.0, 1.0))
	m.set_shader_parameter("heat", 0.9 + 1.1 * exp(-pow((since - FILL[1]) * 3.5, 2.0)))


## 4 Glutfunken steigen aus dem Fund auf, solange er liegt.
func _sparks() -> void:
	var p := CPUParticles3D.new()
	p.amount = 10
	p.lifetime = 1.6
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35
	p.direction = Vector3.UP
	p.spread = 15.0
	p.gravity = Vector3(0, 0.6, 0)
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.5
	var fade := Gradient.new()
	fade.set_color(0, Color(col, 0.0))
	fade.add_point(0.25, Color(col.lightened(0.4), 1.0))
	fade.set_color(fade.get_point_count() - 1, Color(col, 0.0))
	p.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.06)
	q.material = ImpactFx.dot_material()
	p.mesh = q
	add_child(p)


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
