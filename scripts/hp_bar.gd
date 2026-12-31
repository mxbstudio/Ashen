## Kleiner Lebensbalken über Gegnern (nur sichtbar, wenn sie verletzt sind).
extends Node3D

const W := 1.0
const H := 0.05
var _fill: MeshInstance3D
var _bg: MeshInstance3D
var _shield: MeshInstance3D   # 25. Chat: weißer Schild-Abschnitt (Schutzwall), erst bei Bedarf erzeugt
var _cam_right := Vector3(0.7071, 0, -0.7071)   # Iso-Kamera: "rechts" auf dem Bildschirm


func setup(width_scale: float) -> void:
	add_to_group("no_photo")
	scale = Vector3.ONE * width_scale
	_bg = _quad(Color(0, 0, 0, 0.7), W + 0.03, H + 0.03)
	_fill = _quad(Color(0.5, 0.05, 0.04), W, H)
	_fill.sorting_offset = 1.0
	visible = false


func _quad(col: Color, w: float, h: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	m.mesh = q
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.no_depth_test = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	mat.render_priority = 1 if col.a >= 1.0 else 0
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


## f = Lebensanteil, s = Schild-Anteil (weiß, schließt rechts an das Leben an; beides zusammen höchstens 1).
func set_fraction(f: float, s := 0.0) -> void:
	visible = (f < 0.999 or s > 0.0) and f > 0.0
	f = clampf(f, 0.0, 1.0)
	s = clampf(s, 0.0, 1.0 - f)
	_fill.scale = Vector3(maxf(f, 0.001), 1, 1)
	# links ausrichten: Füllung nach links schieben (in Bildschirm-Richtung).
	# Die Richtung gilt in der Welt – dreht sich der Träger (z. B. ein Bewohner beim Laufen),
	# muss sie in seine eigene Drehung umgerechnet werden, sonst rutscht die Füllung zur Seite.
	var dir := _cam_right
	if is_inside_tree():
		dir = global_basis.orthonormalized().inverse() * _cam_right
	_fill.position = dir * (-(1.0 - f) * W / 2.0)
	if s > 0.0 and _shield == null:
		_shield = _quad(Color(1, 1, 1), W, H)
		_shield.sorting_offset = 1.0
	if _shield:
		_shield.visible = s > 0.0
		_shield.scale = Vector3(maxf(s, 0.001), 1, 1)
		_shield.position = dir * (-W / 2.0 + f * W + s * W / 2.0)
