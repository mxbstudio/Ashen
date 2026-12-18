## Beute (18.12., Max, Video „Make loot juicy“): 1 der Fund fliegt in hohem Bogen aus dem Boss und landet in Asche,
## 2 schwebt eine Handbreit über dem Boden und dreht sich, 3 Lichtsäule in der Farbe der Seltenheit, 4 Glutfunken
## steigen auf, 5 kommt der Held nah (oder nach PICK_AUTO s), fliegt er zu ihm, der Name steht ruhig in der Bildmitte.
## grant: gibt den Fund dem Helden und liefert seinen Namen.
class_name LootDrop
extends Node3D

const ARC := 0.75                  # s Flug aus dem Boss
const PICK_RANGE := 2.6            # m – so nah muss der Held kommen
const PICK_AUTO := 20.0            # s – dann kommt der Fund von selbst
const FLY := 0.4                   # s Flug zum Helden

var col := Color.WHITE
var title := ""
var talisman := false
var _grant: Callable
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _t := 0.0
var _fly := -1.0
var _item: Node3D
var _beam: ShaderMaterial
var _player: Node3D


static func drop(parent: Node, from: Vector3, c: Color, what: String, is_talisman: bool, grant: Callable) -> void:
	var d := LootDrop.new()
	d.col = c
	d.title = what
	d.talisman = is_talisman
	d._grant = grant
	var a := randf() * TAU
	d._from = from + Vector3(0, 1.2, 0)
	d._to = from + Vector3(cos(a), 0, sin(a)) * randf_range(2.0, 3.0)
	parent.add_child(d)
	d.global_position = d._from


func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player")
	_item = Node3D.new()
	add_child(_item)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.09, 0.08, 0.08) if not talisman else Color(0.35, 0.25, 0.12)
	m.metallic = 0.0 if not talisman else 0.8
	m.roughness = 0.55
	m.emission_enabled = true
	m.emission = col * 0.6
	var g := MeshInstance3D.new()
	if talisman:   # Talisman: Ring mit Stein in der Mitte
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
	else:          # Rune: dunkle Steintafel mit glühender Kerbe
		var b := BoxMesh.new()
		b.size = Vector3(0.34, 0.5, 0.08)
		g.mesh = b
		var glyph := MeshInstance3D.new()
		var gb := BoxMesh.new()
		gb.size = Vector3(0.04, 0.32, 0.09)
		glyph.mesh = gb
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.albedo_color = col.lightened(0.3)
		glyph.material_override = gm
		_item.add_child(glyph)
		var bar := glyph.duplicate()
		bar.rotation.z = 0.9
		bar.scale = Vector3(1, 0.6, 1)
		_item.add_child(bar)
	g.material_override = m
	_item.add_child(g)
	# Lichtsäule (erst nach der Landung)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.1
	cyl.bottom_radius = 0.2
	cyl.height = 9.0
	cyl.rings = 1
	cyl.radial_segments = 16
	cyl.cap_top = false
	cyl.cap_bottom = false
	var bm := MeshInstance3D.new()
	bm.mesh = cyl
	_beam = ShaderMaterial.new()
	_beam.shader = preload("res://shaders/loot_beam.gdshader")
	_beam.set_shader_parameter("col", Vector3(col.r, col.g, col.b))
	_beam.set_shader_parameter("height", 9.0)
	_beam.set_shader_parameter("energy", 0.0)
	_beam.render_priority = Material.RENDER_PRIORITY_MIN + 3
	bm.material_override = _beam
	bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bm.position = Vector3(0, 4.3, 0)
	bm.name = "Beam"
	add_child(bm)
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
	_beam.set_shader_parameter("energy", clampf(since / 0.4, 0.0, 1.0))
	# 5 einsammeln
	if _player and (since > PICK_AUTO or _flat(_player.global_position).distance_to(_flat(global_position)) < PICK_RANGE):
		_fly = 0.0
		_from = global_position


func _fly_step(delta: float) -> void:
	_fly += delta
	var k := minf(_fly / FLY, 1.0)
	var target := _player.global_position + Vector3(0, 1.1, 0)
	global_position = _from.lerp(target, k * k) + Vector3(0, 0.8 * sin(PI * k), 0)
	_item.scale = Vector3.ONE * (1.0 - 0.6 * k)
	_beam.set_shader_parameter("energy", 1.0 - k)
	if k >= 1.0:
		var name_txt: String = _grant.call()
		get_tree().call_group("hud", "found", title, name_txt, col)
		ImpactFx.sparks(get_parent(), target, 18)
		Sfx.play("levelup", -6.0, 0.0)
		queue_free()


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
