## Umriss für Figuren, die hinter etwas stehen (25.12., Max: Bäume sollen nicht mehr durchsichtig werden).
## Hängt als material_overlay an allen Teilen der Figur, zusammen mit ihrem Randlicht (Lights.rim_material).
## Held und Bewohner tragen ihn als Knoten (add), er schaltet sich selbst; bei Gegnern entscheidet enemy_sight.gd.
class_name Umriss
extends Node

const WorldScript := preload("res://scripts/world.gd")

const HERO := Color(0.62, 0.57, 0.47)     # gedämpft: das hellste im Bild bleibt das Feuer
const ENEMY := Color(0.42, 0.10, 0.07)
const FOLK := Color(0.30, 0.33, 0.34)
const WALL_BACK := 9.0                   # m – so weit hinter Mauer und Tor verdecken sie Figuren (world.gd WALL_CUT)
const CHECK := 0.15
const OVER := Material.RENDER_PRIORITY_MIN + 4   # nach Aschewelt, Nadeln und Schein
static var _mats := {}
static var _forest: Node3D
static var _fort: Node3D

var _color: Color
var off := false                         # Figur liegt im Haus: kein Umriss durchs Dach
var _on := false
var _t := 0.0


static func add(root: Node3D, color: Color) -> Umriss:
	var u := Umriss.new()
	u._color = color
	u._t = randf() * CHECK
	root.add_child(u)
	u.refresh()
	return u


## Nach neuen Teilen an der Figur (Abzeichen, Rüstung) aufrufen.
func refresh() -> void:
	put(get_parent(), _color, _on)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = CHECK
	var now := not off and (hidden(get_parent().global_position) or _color == HERO and Horde.pressed)
	if now != _on:
		_on = now
		refresh()


## Steht im Bild ein Baum, ein Gebäude, die Mauer oder das Tor vor dieser Stelle?
static func hidden(p: Vector3) -> bool:
	if not is_instance_valid(_forest):
		_forest = Lights.get_tree().get_first_node_in_group("forest")
		_fort = Lights.get_tree().get_first_node_in_group("fortress")
	if _forest == null or _fort == null:
		return false
	if absf(p.z - WorldScript.WALL_Z + WALL_BACK / 2.0) < WALL_BACK / 2.0 + 1.5 or _forest.hides(p):
		return true
	for k in range(1, 7):
		if _fort.construction.on_building(p + Vector3(k, 0, k)):
			return true
	return false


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


## Alle festen Teile unter root als Figur kennzeichnen: Die Aschewelt malt genau diese Bildpunkte dunkel vor den Grund. Eigene
## Shader (waechter, hueter, gravecaller) tragen das Zeichen selbst.
static func mark(root: Node3D) -> void:
	for g: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		var mats := [g.material_override]
		var mesh: Mesh = g.mesh if g is MeshInstance3D else g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else null
		if mesh and mats[0] == null:
			for i in mesh.get_surface_count():
				mats.append(g.get_active_material(i) if g is MeshInstance3D else mesh.surface_get_material(i))
		for m in mats:
			if m is BaseMaterial3D and not m.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]:
				m.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
				m.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
				m.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
				m.stencil_reference = 2


## Umriss an oder aus für alle Teile unter root. rim = Teile ohne eigenes Randlicht bekommen das gemeinsame.
static func put(root: Node3D, color: Color, on: bool, rim := true) -> void:
	mark(root)
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.material_override is BaseMaterial3D and m.material_override.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue   # Schein der Laterne, Fellbüschel
		var own := m.material_override as ShaderMaterial
		if own and own.render_priority != 0:
			continue   # Effekte wie die Spur des Stabs (AshFx)
		var r := rim and own == null   # der Held hat sein Randlicht im Körper (waechter.gdshader)
		m.material_overlay = material(color, r) if on else (Lights.rim_material() if r else null)
