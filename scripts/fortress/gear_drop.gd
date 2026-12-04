## Liegen gebliebene Ausrüstung (Wunsch Max, 15. Chat): Stirbt eine Patrouille oder Wache, bleibt jedes ihrer Teile
## (Wachhelm, Schild, Lederwams) mit Config.watch_drop_chance liegen. Bei Tag bringen Träger es zum Lagerplatz zurück.
## Für die Träger sieht es aus wie ein Gebäude mit Ware zum Abholen (wie der Pfeilhaufen).
extends Node3D

var output := {}
var reserved := {}
var workers: Array = []
var _label: Label3D


func _ready() -> void:
	add_to_group("gear_drops")
	var g: String = output.keys()[0] if not output.is_empty() else "wachhelm"
	var m := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	if g == "schild":
		var cy := CylinderMesh.new()
		cy.top_radius = 0.28
		cy.bottom_radius = 0.28
		cy.height = 0.05
		m.mesh = cy
		mat.albedo_color = Color(0.6, 0.45, 0.28)
	elif g == "lederwams":
		var bx := BoxMesh.new()
		bx.size = Vector3(0.5, 0.08, 0.4)
		m.mesh = bx
		mat.albedo_color = Color(0.45, 0.3, 0.2)
	else:
		var sp := SphereMesh.new()
		sp.radius = 0.2
		sp.height = 0.2
		sp.is_hemisphere = true
		m.mesh = sp
		mat.albedo_color = Color(0.6, 0.62, 0.66)
		mat.metallic = 0.6
	m.material_override = mat
	m.position.y = 0.05
	add_child(m)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 36
	_label.pixel_size = 0.006
	_label.outline_size = 8
	_label.position.y = 0.8
	_label.modulate = Color(0.85, 0.9, 1.0)
	_label.no_depth_test = true
	add_child(_label)
	update_label()


func good() -> String:
	return output.keys()[0] if not output.is_empty() else ""


func output_free(g: String) -> float:
	return output.get(g, 0.0) - reserved.get(g, 0.0)


func output_cap() -> float:
	return 9999.0


func drop_spot(_rng: RandomNumberGenerator) -> Vector3:
	return global_position


## Leer (und keiner unterwegs) -> verschwindet.
func update_label() -> void:
	var g := good()
	var n: float = output.get(g, 0.0)
	if n < 1.0 and reserved.get(g, 0.0) <= 0.0:
		queue_free()
		return
	_label.text = GearData.WATCH[g]["name"] if n >= 1.0 and GearData.WATCH.has(g) else ""
