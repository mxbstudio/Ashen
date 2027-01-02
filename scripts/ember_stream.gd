## Glutstrom (24.12.): Jeder Gegner zerfällt zu Glut. Sie bricht aus dem Körper, hängt kurz in der Luft und jagt dann in
## den Helden. Bei der Ankunft zählt sie: Erfahrung (Leiste im HUD), Öl für die Laterne, und die Laterne lodert auf
## (lantern.feed). Ein einziges MultiMesh für alle Körner, keine Knoten je Korn.
class_name EmberStream
extends MultiMeshInstance3D

const MAX := 220
const HANG := 0.38                 # s, bis sie den Helden anpeilt
const PER_XP := 4                  # Körner je Erfahrungspunkt (dazu 8, höchstens 34 je Gegner)

var _grains: Array = []            # [Ort, Tempo, Alter, Abflug, Erfahrung, Größe, Ziel, Talg?]
var _hero: Node3D


## Aus pos bricht Glut im Wert von xp und fliegt zum Helden. away = Schlagrichtung. to = anderes Ziel (Glut-Ritual: ein
## Bewohner; The Gravecaller: feiner und weniger, damit sie ihn nicht verdeckt; dort zählt sie nicht als Erfahrung). pale = Talg (lantern_road.gd): fahl und wenig, zählt nichts.
static func release(hero: Node3D, pos: Vector3, xp: int, away := Vector3.ZERO, to: Node3D = hero, pale := false) -> void:
	var s: EmberStream = hero.get_parent().get_node_or_null("EmberStream")
	if s == null:
		s = EmberStream.new()
		s.name = "EmberStream"
		s._hero = hero
		hero.get_parent().add_child(s)
	var n: int = (5 if pale else clampi(xp * PER_XP + 8, 8, 34)) / Config.eco(1, 2)
	if to.is_in_group("thief"):
		n = ceili(n / 3.0)
	n = mini(n, MAX - s._grains.size())
	if n <= 0:
		if to == hero:
			hero.gather_embers(xp)
		return
	for i in n:
		var a := randf() * TAU
		var v := Vector3(cos(a), randf_range(0.7, 2.1), sin(a)) * randf_range(1.6, 4.2) + away.normalized() * 2.0
		s._grains.append([pos + Vector3(cos(a), randf_range(-0.6, 0.6), sin(a)) * 0.25, v, 0.0,
				HANG + 0.03 * i + randf() * 0.2, xp / n + (1 if i < xp % n else 0), randf_range(0.6, 1.4) * (0.5 if to.is_in_group("thief") else 1.0), to, pale])


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-5000, -50, -5000), Vector3(10000, 100, 10000))
	var q := QuadMesh.new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/glutkorn.gdshader")
	m.render_priority = Material.RENDER_PRIORITY_MIN + 3   # über der Dunkelheit
	q.material = m
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = q
	multimesh.instance_count = MAX


func _process(delta: float) -> void:
	var eye := get_viewport().get_camera_3d().global_basis
	var got := 0
	var left: Array = []
	for g in _grains:
		g[2] += delta
		var t: float = g[2] - g[3]
		if t < 0.0:
			g[1] = g[1] * exp(-3.2 * delta) + Vector3(0, -1.2 * delta, 0)
		else:   # Sog: immer schneller, im Bogen (das Querstück klingt ab)
			if not is_instance_valid(g[6]):
				continue
			var to: Vector3 = g[6].global_position + Vector3(0, 1.0, 0) - g[0]
			var pull := 5.0 + 38.0 * t
			if to.length() < 0.45 + pull * delta or t > 2.5:
				if g[6] == _hero:
					got += g[4]
				if not g[6].is_in_group("thief") and not g[6].is_in_group("enemies"):
					_hero.ember_hit()
				continue
			g[1] = (g[1] as Vector3).lerp(to.normalized() * pull, 1.0 - exp(-(3.0 + 14.0 * t) * delta))
		g[0] += g[1] * delta
		g[0].y = maxf(g[0].y, 0.06)
		left.append(g)
	_grains = left
	if got > 0:
		_hero.gather_embers(got)
	multimesh.visible_instance_count = _grains.size()
	for i in _grains.size():
		var g: Array = _grains[i]
		# zur Kamera gedreht und in Flugrichtung gestreckt (Schweif)
		var v: Vector3 = g[1]
		var flat := v - eye.z * v.dot(eye.z)
		var up := flat.normalized() if flat.length() > 0.1 else eye.y
		var size: float = 0.2 * g[5]
		var long := size * (1.0 + minf(flat.length() * 0.22, 5.0))
		multimesh.set_instance_transform(i, Transform3D(Basis(up.cross(eye.z) * size, up * long, eye.z), g[0] - up * long * 0.3))
		multimesh.set_instance_color(i, Color(clampf(1.2 - absf(g[2] - g[3]) * 0.5, 0.35, 1.0), float(g[7]), 0))
