## Malt die Gefallenen für Bonereach (scripts/remains.gd): jeder Gegner-Körper in der letzten Pose seiner Todes-Bewegung,
## aus der Spielkamera, je drei Drehungen → assets/look/tote/<Körper>_<n>.png, PPM Bildpunkte je Meter.
## Aufruf: xvfb-run -a godot --rendering-driver opengl3 res://tools/look/tote_malen.tscn, danach --import.
extends Node

const BODIES := {"crawler": 0.9, "koloss": 1.5, "brecher": 1.45, "schild": 1.05, "schleuderin": 0.95, "wiedergaenger": 1.0, "boss": 2.1}
const PPM := 96.0
const SIZE := 640


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/look/tote")
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = SIZE / PPM
	cam.basis = LookProp.CAM
	cam.position = LookProp.CAM.z * 20.0
	vp.add_child(cam)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0, 0, 0, 0)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.72, 0.8)
	env.environment.ambient_light_energy = 0.75
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -20, 0)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	vp.add_child(sun)
	for kind in BODIES:
		for k in 3:
			var n := Node3D.new()
			vp.add_child(n)
			var f := Figur.enemy(n, kind, 0.25, BODIES[kind])
			f.mat.roughness = 1.0
			var a := f.anim.get_animation("g/Death01")
			f.anim.play("g/Death01")
			f.anim.seek(a.length - 0.02, true)
			n.rotation.y = TAU * k / 3.0 + 0.5
			for i in 4:
				await get_tree().process_frame
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			var r := img.get_used_rect()
			img = img.get_region(r)
			img.save_png("res://assets/look/tote/%s_%d.png" % [kind, k])
			print(kind, k, " ", r)
			n.free()
	get_tree().quit()
