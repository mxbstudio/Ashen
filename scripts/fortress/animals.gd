## Sichtbare Tiere (Etappe 7 der Mauer): einfache Klötze, die in einem Rechteck (Pferch/Weide) umherlaufen.
## Wird von den Ställen (Tiere im Stall) und von der Festung (Tiere ohne Stall, grasen im Hain) benutzt.
## set_animals({"ochse": 2, "kuh": 1, …}) passt die Klötze an; höchstens MAX_SHOWN je Art werden gezeigt.
extends Node3D

const MAX_SHOWN := 8
## Aussehen je Art: Größe, Farbe, Tempo
const LOOK := {
	"ochse": {"size": Vector3(0.5, 0.6, 1.0), "color": Color(0.45, 0.3, 0.2), "speed": 0.35},
	"kuh": {"size": Vector3(0.45, 0.55, 0.9), "color": Color(0.85, 0.82, 0.75), "speed": 0.35},
	"schwein": {"size": Vector3(0.35, 0.32, 0.6), "color": Color(0.9, 0.6, 0.6), "speed": 0.5},
	"huhn": {"size": Vector3(0.16, 0.2, 0.22), "color": Color(0.95, 0.93, 0.85), "speed": 0.7},
	"schaf": {"size": Vector3(0.35, 0.4, 0.55), "color": Color(0.9, 0.88, 0.8), "speed": 0.4},
}

var area := Rect2(-1, -1, 2, 2)    # (x, z) relativ zu diesem Knoten
var _animals: Array = []           # [MeshInstance3D, Ziel (Vector3), Art, Wartezeit]
var _counts := {}
var _mats := {}
var _rng := RandomNumberGenerator.new()
var _call_t := 4.0                 # 22. Chat: bis ein Tier wieder einen Laut gibt
const CALL := {"ochse": "cow", "kuh": "cow", "schaf": "sheep", "huhn": "hen", "schwein": "pig"}


func _ready() -> void:
	_rng.randomize()


func set_animals(counts: Dictionary) -> void:
	if counts == _counts:
		return
	_counts = counts.duplicate()
	for sp in LOOK:
		var want := mini(int(counts.get(sp, 0)), MAX_SHOWN)
		var have := _animals.filter(func(a): return a[2] == sp)
		while have.size() > want:
			var a: Array = have.pop_back()
			a[0].queue_free()
			_animals.erase(a)
		for i in want - have.size():
			_animals.append(_make(sp))


func _make(sp: String) -> Array:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = LOOK[sp]["size"]
	m.mesh = bm
	if not _mats.has(sp):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = LOOK[sp]["color"]
		_mats[sp] = mat
	m.material_override = _mats[sp]
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.position = _random_spot()
	m.position.y = bm.size.y / 2.0
	return [m, _random_spot(), sp, _rng.randf_range(0.0, 3.0)]


func _random_spot() -> Vector3:
	return Vector3(_rng.randf_range(area.position.x, area.end.x), 0, _rng.randf_range(area.position.y, area.end.y))


func _process(delta: float) -> void:
	if not _animals.is_empty():
		_call_t -= delta
		if _call_t <= 0.0:
			_call_t = _rng.randf_range(7.0, 16.0)
			var a0: Array = _animals[_rng.randi() % _animals.size()]
			Sfx.play_at(CALL.get(a0[2], "cow"), (a0[0] as Node3D).global_position, 0.0, 0.1)
	for a in _animals:
		var m: MeshInstance3D = a[0]
		if a[3] > 0.0:
			a[3] -= delta
			continue
		var to: Vector3 = a[1] - Vector3(m.position.x, 0, m.position.z)
		var d := to.length()
		if d < 0.1:
			a[1] = _random_spot()
			a[3] = _rng.randf_range(1.5, 6.0)   # stehen bleiben, grasen
			continue
		var step: float = minf(LOOK[a[2]]["speed"] * delta, d)
		m.position += to / d * step
		m.rotation.y = atan2(to.x, to.z)
