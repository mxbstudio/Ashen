## Schützensteg über dem Tor (37. Chat, ersetzt den Wehrgang): ein Holzsteg in der Schlucht, 6,8 m hoch, an der
## Außenseite der Klippe. Für Bewohner wie ein Wachturm: unten work_spot() (Leiter), oben die Posten.
## Plätze: 2 je Torstufe (fortress.nest_posts).
extends Node3D

const TOP := 6.8                   # Höhe des Stegs (knapp über dem Tor, unter der Schnitthöhe draußen)
const FRONT_Z := -12.9             # vordere Reihe (Norden)
const BACK_Z := -12.1
const POST_X := [-0.8, 0.8, -2.2, 2.2]

var kind := "gatenest"
var built := true
var level := 1


func _ready() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.3, 0.22, 0.15)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.16, 0.12, 0.09)
	var w := 6.4   # Torbreite + in den Fels
	_box(Vector3(w, 0.18, 1.8), Vector3(0, TOP - 0.09, -12.5), wood)               # Bohlen
	for z in [-13.3, -11.7]:
		_box(Vector3(w, 0.3, 0.3), Vector3(0, TOP - 0.35, z), dark)               # Tragbalken
	_box(Vector3(w, 0.12, 0.12), Vector3(0, TOP + 1.0, -13.35), dark)             # Brüstung nach Norden
	for x in [-2.8, -1.5, 0.0, 1.5, 2.8]:
		_box(Vector3(0.14, 1.0, 0.14), Vector3(x, TOP + 0.5, -13.35), dark)
	for x in [-2.8, 2.8]:                                                        # Streben in den Fels
		var s := _box(Vector3(0.2, 3.2, 0.2), Vector3(x * 0.93, TOP - 1.6, -12.5), dark)
		s.rotation.z = signf(x) * 0.5
	for y in range(1, int(TOP)):                                                  # Leiter an der Westwand
		_box(Vector3(0.08, 0.06, 0.6), Vector3(-2.85, y, -11.2), wood)
	for z in [-11.5, -10.9]:
		_box(Vector3(0.1, TOP, 0.1), Vector3(-2.85, TOP / 2.0, z), dark)


func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	add_child(m)
	return m


## Fuß der Leiter (im Tordurchgang, innen).
func work_spot() -> Vector3:
	return Vector3(-2.3, 0, -10.9)


## Platz i oben auf dem Steg: erst die vordere Reihe.
func post(i: int) -> Vector3:
	return Vector3(POST_X[i % 4], TOP, FRONT_Z if i < 4 else BACK_Z)
