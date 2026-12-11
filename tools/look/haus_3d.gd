## 40. Chat (Max' Idee): 3D-Haus aus einfachen Formen. Max übermalt die Ton-Vorlage im Spielwinkel in Midjourney
## („Retexture“), das Bild wird per look_prop-Shader von vorn zurück aufs Modell gelegt (LookProp.model).
## Aufruf: godot --path . --rendering-driver opengl3 --resolution 1024x1024 -s tools/look/haus_3d.gd
## → assets/look/haus_3d.res (Mesh) und /tmp/haus_vorlage.png (Ton-Bild, 8 m breit, Bildmitte C).
extends SceneTree

const W := 8.0
const C := Vector3(0.3, 2.4, 0.3)


func _initialize() -> void:
	var main := Node3D.new()
	root.add_child(main)
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color(0.62, 0.6, 0.57)
	clay.roughness = 1.0
	var house := build(clay, main)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(1, 1, 1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.4
	var we := WorldEnvironment.new()
	we.environment = env
	main.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 0.75
	sun.shadow_enabled = true
	main.add_child(sun)
	sun.look_at_from_position(Vector3(8, 20, 18), Vector3.ZERO)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = W
	cam.far = 100
	cam.rotation_degrees = Vector3(-35.264, 45, 0)
	cam.position = C + cam.transform.basis.z * 40.0
	main.add_child(cam)
	for i in 10:
		await process_frame
	ResourceSaver.save(house.bake_static_mesh(), "res://assets/look/haus_3d.res")
	print("anchor ", Vector2(0.5 - C.dot(cam.transform.basis.x) / W, 0.5 + C.dot(cam.transform.basis.y) / W))
	root.get_viewport().get_texture().get_image().save_png("/tmp/haus_vorlage.png")
	quit()


func _box(p: Vector3, s: Vector3, parent: Node) -> CSGBox3D:
	var b := CSGBox3D.new(); b.size = s; b.position = p; parent.add_child(b); return b

func build(mat: Material, parent: Node) -> CSGCombiner3D:
	var root := CSGCombiner3D.new(); root.material_override = mat; parent.add_child(root)
	_box(Vector3(0, 0.25, 0), Vector3(4.3, 0.5, 3.3), root)            # Steinsockel
	_box(Vector3(0, 1.5, 0), Vector3(4.0, 2.0, 3.0), root)             # Wände
	# Fachwerk auf den sichtbaren Seiten (+z, +x)
	for x in [-1.95, -0.7, 0.7, 1.95]: _box(Vector3(x, 1.5, 1.53), Vector3(0.18, 2.0, 0.08), root)
	_box(Vector3(0, 2.45, 1.53), Vector3(4.0, 0.16, 0.08), root)
	_box(Vector3(0, 0.6, 1.53), Vector3(4.0, 0.16, 0.08), root)
	for z in [-1.45, 0.0, 1.45]: _box(Vector3(2.03, 1.5, z), Vector3(0.08, 2.0, 0.18), root)
	_box(Vector3(2.03, 2.45, 0), Vector3(0.08, 0.16, 3.0), root)
	_box(Vector3(2.03, 0.6, 0), Vector3(0.08, 0.16, 3.0), root)
	var door := _box(Vector3(0, 1.3, 1.5), Vector3(0.95, 1.6, 0.5), root); door.operation = CSGShape3D.OPERATION_SUBTRACTION
	var win := _box(Vector3(2.0, 1.65, -0.7), Vector3(0.2, 0.6, 0.7), root); win.operation = CSGShape3D.OPERATION_SUBTRACTION
	_box(Vector3(0, 1.3, 1.3), Vector3(0.95, 1.6, 0.06), root)       # Tür (zurückgesetzt)
	for x in [-0.25, 0.0, 0.25]: _box(Vector3(x, 1.3, 1.34), Vector3(0.03, 1.6, 0.03), root)   # Bretter
	# Satteldach, First entlang x, Überstand
	var roof := CSGPolygon3D.new()
	roof.polygon = PackedVector2Array([Vector2(-2.0, 0), Vector2(0, 2.3), Vector2(2.0, 0), Vector2(1.8, 0), Vector2(0, 2.05), Vector2(-1.8, 0)])
	roof.depth = 4.8; roof.rotation.y = PI / 2; roof.position = Vector3(2.4, 2.45, 0)
	root.add_child(roof)
	var gable := CSGPolygon3D.new()   # Giebelwand
	gable.polygon = PackedVector2Array([Vector2(-1.5, 0), Vector2(0, 1.7), Vector2(1.5, 0)])
	gable.depth = 4.0; gable.rotation.y = PI / 2; gable.position = Vector3(2.0, 2.5, 0)
	root.add_child(gable)
	_box(Vector3(-1.2, 4.2, -0.6), Vector3(0.6, 1.8, 0.6), root)       # Kamin
	# Holzstapel und Fass vorn
	for i in 3:
		for j in 3 - i:
			var l := CSGCylinder3D.new(); l.radius = 0.12; l.height = 1.0; l.rotation.x = PI / 2
			l.position = Vector3(2.55, 0.12 + i * 0.21, 0.6 + (j + i * 0.5) * 0.25 - 0.25); root.add_child(l)
	var f := CSGCylinder3D.new(); f.radius = 0.32; f.height = 0.9; f.position = Vector3(1.3, 0.45, 2.05); f.sides = 16; root.add_child(f)
	return root
