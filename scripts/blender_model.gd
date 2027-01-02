## Kiste „verkohlt“ (assets/models/kiste_b.glb, gebaut in tools/blender) für Lagerplatz und Träger.
class_name BlenderModel
extends RefCounted

static var _crate: ArrayMesh = null
static var _crate_wood := -1


## 27. Chat: Kiste „verkohlt“ als ein einzelnes Mesh (für MultiMesh am Lagerplatz und die Last der Träger).
## Die Bretter (Fläche crate_wood()) bekommen die Farbe des Guts, Kohle/Eisen/Glut bleiben, wie sie sind.
## Maße: 0,74 × 0,55 × 0,52 m, Ursprung unten in der Mitte.
static func crate_mesh() -> ArrayMesh:
	if _crate:
		return _crate
	var ps: PackedScene = load("res://assets/models/kiste_b.glb")
	var inst := ps.instantiate()
	var mi := inst.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	_crate = mi.mesh.duplicate() as ArrayMesh
	for i in _crate.get_surface_count():
		var m := _crate.surface_get_material(i)
		if not m is StandardMaterial3D:
			continue
		var d := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
		if d.resource_name.contains("Holz"):
			_crate_wood = i
			d.vertex_color_use_as_albedo = true   # Farbe des Guts (MultiMesh-Farbe) × Schmutz
			d.albedo_color = Color(0.6, 0.6, 0.6)
		else:
			d.vertex_color_use_as_albedo = false  # sonst würde die Gut-Farbe auch Kohle und Eisen färben
			if d.emission_enabled:
				d.emission = Color(1.0, 0.25, 0.04)
				d.emission_energy_multiplier = 0.3   # glimmt nur – viele Kisten nebeneinander
		_crate.surface_set_material(i, d)
	inst.free()
	return _crate


static func crate_wood() -> int:
	crate_mesh()
	return _crate_wood
