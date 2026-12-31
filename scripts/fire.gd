## Das Feuer: großes warmes Licht. In seiner Nähe füllt sich die Laterne auf.
## Brennt nur, solange die Festung Holz hat. Wenig Holz -> kleinerer Lichtkreis.
## omen = true lässt es unruhig flackern (Vorzeichen einer Belagerung, Etappe 7).
## 31.12. (endloser Lauf): Es hat ein eigenes Leben. Fällt das Tor, treten Eindringlinge es aus (tread); ist es aus, ist der
## Lauf vorbei. Bei Tag erholt es sich, und alle Config.fire_grow_every überstandenen Nächte reicht sein Licht dauerhaft weiter.
extends Node3D

@export var refill_range := 3.5       # so nah muss der Hüter ran, um aufzufüllen

var _light: OmniLight3D
var _flames: Array[MeshInstance3D] = []
var _ring: MeshInstance3D
var _t := 0.0
var omen := false
var strength := 1.0                   # First Night: 1 = es brennt, darunter glimmt nur noch ein Rest
var life := 100.0                     # Prozent
var _room := 0.0                      # so viel können sie ihm gerade nehmen (höchstens Config.fire_tread_max je Sekunde)
var _hit := 0.0                       # 1 = eben getreten: duckt sich
var _fort: Node


func _ready() -> void:
	refill_range = Config.fire_refill_range
	_build()
	Lights.register(self)


func _exit_tree() -> void:
	Lights.unregister(self)


## Lichtkreis bei vollem Leben und genug Holz; jede Laterne draußen an einem Ort (unmaking.gd) nimmt ihm einen Meter.
func full_radius() -> float:
	return Config.fire_light_radius + (Config.fire_grow * mini((_fort.day - 1) / Config.fire_grow_every, 10) - Unmaking.it.lamps.size() if _fort else 0.0)


func get_light_radius() -> float:
	if _fort == null:
		return full_radius()
	if not _fort.is_fire_burning():
		return 0.0
	# unter 5 Holz schrumpft der Lichtkreis, ebenso wenn es ausgetreten wird
	return full_radius() * strength * _fort.hearth.light() * lerpf(0.55, 1.0, minf(clampf(_fort.wood / 5.0, 0.0, 1.0), life / 100.0))


## Ein Eindringling tritt hinein.
func tread(amount: float) -> void:
	amount = minf(amount, _room)
	if amount <= 0.0 or life <= 0.0:
		return
	_room -= amount
	life -= amount
	_hit = 1.0
	ImpactFx.sparks(get_parent(), global_position + Vector3(0, 0.8, 0), 8)
	Sfx.play_at("ignite", global_position, -2.0, 0.15)
	if life <= 0.0:
		_fort.quench()


func can_refill_at(pos: Vector3) -> bool:
	if _fort and not _fort.is_fire_burning():
		return false
	return Vector2(pos.x - global_position.x, pos.z - global_position.z).length() <= refill_range


func _build() -> void:
	# Kollision, damit man nicht durchs Feuer läuft
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.9
	cyl.height = 2.0
	shape.shape = cyl
	shape.position.y = 1.0
	body.add_child(shape)
	add_child(body)

	add_child(LookProp.building("feuerstelle"))   # drei Zungen aus shaders/look_flame.gdshader davor
	for i in 3:
		var flame := LookProp.flame(Vector2(1.7, 2.5) * [1.0, 0.72, 0.55][i],
				Vector3([0.0, 0.3, -0.28][i], 0.12, [0.0, 0.1, 0.12][i]) + LookProp.CAM.z * 1.1, i * 0.37)   # vor das Bild
		add_child(flame)
		_flames.append(flame)

	# Auffüll-Bereich als schwacher Ring am Boden
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = refill_range - 0.06
	torus.outer_radius = refill_range
	torus.rings = 32
	torus.ring_segments = 3
	_ring.mesh = torus
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(1, 0.6, 0.25, Config.range_ring_alpha)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring.material_override = ring_mat
	_ring.position.y = 0.03
	_ring.scale.y = 0.1
	add_child(_ring)

	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.6, 0.3)
	_light.omni_range = Config.fire_light_radius * 1.2
	_light.omni_attenuation = 0.7
	_light.light_energy = 2.2
	_light.shadow_enabled = false
	_light.position.y = 2.5
	add_child(_light)


func _process(delta: float) -> void:
	if _fort == null:
		_fort = get_tree().get_first_node_in_group("fortress")
		_fort.fire = self
	_t += delta
	_room = minf(_room + Config.fire_tread_max * delta, Config.fire_tread_max)
	_hit = maxf(_hit - delta * 2.5, 0.0)
	if life < 100.0 and _fort.phase() != "night":
		life = minf(life + Config.fire_heal * delta, 100.0)
	var r := get_light_radius()
	if r <= 0.0:
		_light.visible = false
		for f in _flames:
			f.visible = false
		_ring.visible = false
		return
	var flicker := sin(_t * 8.0) * 0.08 + sin(_t * 19.0) * 0.05 + sin(_t * 31.0) * 0.03
	if omen:
		# unruhiges Flackern: Vorzeichen der Belagerung
		flicker += (sin(_t * 5.3) * sin(_t * 13.1)) * 0.45
	var size_k := r / full_radius() * (1.0 - 0.25 * _hit)
	_light.light_energy = 2.2 * (1.0 + flicker) * lerpf(0.6, 1.0, size_k)
	_light.omni_range = r * 1.2 * (1.0 + flicker * 0.3)
	for i in _flames.size():
		var f := _flames[i]
		f.scale = Vector3(size_k, size_k * (1.0 + sin(_t * (9.0 + i * 3.0) + i) * 0.12 + flicker * 0.5), size_k)
