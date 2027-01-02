## Reliquien (59. Chat, Wunsch Max, Vorbild Age of Empires 2): liegen verstreut draußen vor der Mauer und leuchten
## schwach golden. Der Held hebt sie im Vorbeigehen auf (sie schwebt dann leuchtend über ihm) und bringt sie zum Altar
## (19.12.: Altar und Kloster sind eins): geht er damit hin, kommt sie hinein. Stand im Gebäude-Menü des Altars. Jede Reliquie senkt jeden Morgen den Wahnsinn
## (Config.relic_madness) und hebt die Stimmung aller (Config.relic_mood, in fortress.life.church_mood).
extends Node3D

const SPOTS := [Vector3(-24, 0, -38), Vector3(27, 0, -33), Vector3(-38, 0, -72), Vector3(33, 0, -88),
		Vector3(-6, 0, -104)]

var fortress: Node3D
var lying := []                    # Indizes in SPOTS, die noch draußen liegen
var carried := 0                   # trägt der Held gerade
var kept := 0                      # am Altar
var _items := {}                   # Index -> Knoten
var _held: Node3D                  # leuchtet über dem Helden, solange er eine trägt


func _ready() -> void:
	if lying.is_empty() and carried == 0 and kept == 0:
		lying = range(SPOTS.size())
	_rebuild()


func _rebuild() -> void:
	for k in _items:
		_items[k].queue_free()
	_items.clear()
	for i in lying:
		var n := _relic()
		var t := Label3D.new()
		t.text = "Relic"
		t.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		t.font_size = 40
		t.modulate = Color(1, 0.85, 0.5)
		t.position.y = 1.2
		n.add_child(t)
		add_child(n)
		n.global_position = SPOTS[i]
		_items[i] = n


## Kästchen mit goldenem Schein.
func _relic() -> Node3D:
	var n := Node3D.new()
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.35, 0.5, 0.25)
	m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.78, 0.35)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.8, 0.4)
	mat.emission_energy_multiplier = 1.5
	m.material_override = mat
	m.position.y = 0.3
	n.add_child(m)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.82, 0.45)
	l.omni_range = 4.0
	l.light_energy = 1.2
	l.position.y = 1.0
	n.add_child(l)
	return n


func _process(_delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player")
	visible = not FirstNight.on()
	if p == null or not p.is_alive() or not visible:
		return
	for i in lying.duplicate():
		if Vector2(SPOTS[i].x - p.global_position.x, SPOTS[i].z - p.global_position.z).length() < Config.relic_pickup:
			lying.erase(i)
			_items[i].queue_free()
			_items.erase(i)
			carried += 1
			Sfx.play("pickup")
			fortress.message.emit("A relic! Bring it to the Altar" if fortress._has_built("altar")
					else "A relic! Build an Altar to keep it")
	if _held == null:
		_held = _relic()
		_held.scale = Vector3.ONE * 0.6
		_held.position = Vector3(0, 2.3, 0)
		p.add_child(_held)
	_held.visible = carried > 0
	if carried > 0 and monastery_near(p.global_position):
		kept += carried
		carried = 0
		Sfx.play("pickup")
		fortress.message.emit("Relic on the Altar (%d of %d): every morning madness −%d, mood +%d for everyone" % [
				kept, SPOTS.size(), int(Config.relic_madness * kept), int(Config.relic_mood * kept)])


## Steht ein fertiger Altar nah genug (Config.relic_deliver)?
func monastery_near(pos: Vector3) -> bool:
	for b in fortress.buildings:
		if b.kind == "altar" and b.built and Vector2(b.global_position.x - pos.x, b.global_position.z - pos.z).length() \
				< Config.relic_deliver:
			return true
	return false


## Morgens (fortress._clock_step).
func morning() -> void:
	if kept > 0:
		var p := get_tree().get_first_node_in_group("player")
		if p:
			p.madness.add(-Config.relic_madness * kept)


func save_data() -> Array:
	return [lying, carried, kept]


func load_data(d: Array) -> void:
	if d.size() < 3:
		return
	lying = Array(d[0]).map(func(x): return int(x))
	carried = int(d[1])
	kept = int(d[2])
	_rebuild()
