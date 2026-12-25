## Umriss für Figuren, die hinter etwas stehen (25.12., Max: Bäume sollen nicht mehr durchsichtig werden).
## Hängt als material_overlay an allen Teilen der Figur, zusammen mit ihrem Randlicht (Lights.rim_material).
class_name Umriss

const HERO := Color(1.0, 0.72, 0.38)
const ENEMY := Color(1.0, 0.13, 0.05)
const OVER := Material.RENDER_PRIORITY_MIN + 4   # nach Aschewelt, Nadeln und Schein
static var _mats := {}


static func material(color: Color, rim: bool) -> ShaderMaterial:
	var key := [color, rim]
	if not _mats.has(key):
		var src: Shader = preload("res://shaders/umriss.gdshader")
		var line := Shader.new()
		line.code = "#define LINE\n" + src.code
		var last: ShaderMaterial = null
		for s in [line, src]:
			var m := ShaderMaterial.new()
			m.shader = s
			m.render_priority = OVER + (1 if s == line else 0)
			m.set_shader_parameter("color", color)
			m.next_pass = last
			last = m
		if rim:
			var r := Lights.rim_material().duplicate() as ShaderMaterial
			Lights.rims.append(r)
			r.next_pass = last
			last = r
		_mats[key] = last
	return _mats[key]


## Umriss an oder aus für alle Teile unter root. rim = Teile ohne eigenes Randlicht bekommen das gemeinsame.
static func put(root: Node3D, color: Color, on: bool, rim := true) -> void:
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.material_override is BaseMaterial3D and m.material_override.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			continue   # Schein der Laterne
		var own := m.material_override as ShaderMaterial
		if own and own.render_priority != 0:
			continue   # Effekte wie die Spur des Stabs (AshFx)
		var r := rim and own == null   # der Held hat sein Randlicht im Körper (waechter.gdshader)
		m.material_overlay = material(color, r) if on else (Lights.rim_material() if r else null)
