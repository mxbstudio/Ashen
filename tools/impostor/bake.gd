## Impostor-Bäcker (22.12.): fotografiert die Kiefern (nadelbaum.gd + tree.gdshader, alles gerechnet) aus dem Spielwinkel
## (Orthokamera wie camera_rig.gd). Ergebnis: drei Atlanten (Farbe, Normale im Kamera-Raum, Tiefe + Glut) für
## shaders/impostor.gdshader; Zellen: je Wuchsart VIEWS Drehungen, danach dieselben kahl; in der letzten Spalte die entasteten
## Stämme als schmale Streifen (Zeile = Wuchsart, VIEWS Streifen je Zelle). Dazu die Umrisse als Skript
## (scripts/look/baum_umriss.gd). Danach tools/impostor/saum.py (verkleinern, Ränder auffüllen, WebP).
## Aufruf (braucht Bild, nicht --headless):
## xvfb-run godot --path . --rendering-driver opengl3 -s tools/impostor/bake.gd -- <ordner>
extends SceneTree

const Tree3D := preload("res://tools/impostor/nadelbaum.gd")
const PITCH := -35.264
const YAW := 45.0
const SEEDS := [4, 1, 2, 3, 5, 6]   # je Wuchsart
const VIEWS := 3
const COLS := 6
const PX_PER_M := 78.0
const OVERSAMPLE := 2      # doppelt so groß backen, saum.py verkleinert (feine Nadeln ohne Treppen)
const SPINE := 9           # Stammlinie: so viele Stützpunkte zwischen Schnitt und Spitze
const BANDS := 14          # Umriss: so viele waagerechte Streifen
const CUT := 0.8           # m – hier wird gefällt (steht im Umriss-Skript)
const PALETTE := {
	"leaf_low": Color("26332f"), "leaf_high": Color("5d6a55"), "dry_low": Color("3a2a22"), "dry_high": Color("6e4a30"),
	"bark_dark": Color("262427"), "bark_mid": Color("45403d"), "bark_warm": Color("6b5a4c"),
	"lichen": Color("565c54"), "ash_col": Color("8f9294"), "moss": Color("343a2a"),
}

var _kind := 0
var _tops := []            # je Wuchsart: Stammhöhe (m)


func _initialize() -> void:
	_kind = int(OS.get_cmdline_user_args()[1])
	_bake.call_deferred(OS.get_cmdline_user_args()[0])


func _bake(out_dir: String) -> void:
	var cam_basis := Basis.from_euler(Vector3(deg_to_rad(PITCH), deg_to_rad(YAW), 0))
	var trees: Array[MeshInstance3D] = []
	var rect := Rect2()
	var spine := []
	for look in 2:   # belaubt, kahl
		for kind in [_kind]:
			var mi := MeshInstance3D.new()
			mi.mesh = Tree3D.build(kind, SEEDS[kind], look > 0)
			mi.visible = false
			trees.append(mi)
			var pts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for k in VIEWS if look == 0 else 0:
				var r := Basis(Vector3.UP, TAU * k / VIEWS)
				var bx := cam_basis.x * r   # Bildachsen im Baum-Raum
				_spine(spine, bx)
				var by := cam_basis.y * r
				for i in range(0, pts.size(), 20):
					rect = rect.expand(Vector2(pts[i].dot(bx), pts[i].dot(by)))
	rect = rect.grow(0.1)
	var cell := Vector2i(ceili(rect.size.x * PX_PER_M / VIEWS) * VIEWS, ceili(rect.size.y * PX_PER_M)) * OVERSAMPLE
	var vp := SubViewport.new()
	vp.size = cell
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = rect.size.y
	cam.far = 200.0
	var mid := rect.get_center()
	cam.transform = Transform3D(cam_basis, cam_basis.x * mid.x + cam_basis.y * mid.y + cam_basis.z * 50.0)
	vp.add_child(cam)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://tools/impostor/tree.gdshader")
	for key in PALETTE:
		mat.set_shader_parameter(key, PALETTE[key])
	mat.set_shader_parameter("ref_z", -50.0)
	mat.set_shader_parameter("ref_y", -mid.y)
	for t in trees:
		t.material_override = mat
		vp.add_child(t)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var n := trees.size() * VIEWS
	var full := n      # belaubt und kahl; der Rest sind die Streifen
	var strip := cell.x / VIEWS
	var strips := []
	var bands := []
	var cuts := []
	for mode in 1 if OS.get_environment("FAST") else 3:
		mat.set_shader_parameter("mode", mode)
		var atlas := Image.create(cell.x * (COLS + 1), cell.y * full / COLS, false, Image.FORMAT_RGBA8)
		for c in n:
			if OS.get_environment("FAST") and c % VIEWS > 0:
				continue
			var t := trees[c / VIEWS]
			t.visible = true
			t.rotation.y = TAU * (c % VIEWS) / VIEWS
			for f in 3:
				await process_frame
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			t.visible = false
			if c >= full:
				var k := c - full
				if mode == 0:
					var y := int((rect.end.y - CUT * 0.8165) / rect.size.y * cell.y)   # nur was über dem Schnitt liegt
					var used := img.get_region(Rect2i(0, 0, cell.x, y)).get_used_rect()
					strips.append(clampi(used.get_center().x - strip / 2, 0, cell.x - strip))
					if used.size.x > strip:
						push_warning("Stamm %d breiter als sein Streifen" % k)
				atlas.blit_rect(img, Rect2i(strips[k], 0, strip, cell.y), Vector2i(COLS * cell.x + k % VIEWS * strip, k / VIEWS * cell.y))
				continue
			atlas.blit_rect(img, Rect2i(Vector2i.ZERO, cell), Vector2i(c % COLS * cell.x, c / COLS * cell.y))
			if mode == 0 and c < n / 2:
				if c % VIEWS == 0:
					bands.append([])
				_outline(img, bands[-1])
				cuts.append(_cut(img, rect))
		atlas.save_png(out_dir.path_join(["col", "nrm", "dep"][mode] + ".png"))
	_write_outline(rect, bands, cuts, full / COLS, strips.map(func(x: int) -> float: return float(x) / cell.x), spine)
	print("Zelle ", cell / OVERSAMPLE)
	quit()


## Umriss über alle Drehungen: je Streifen links/rechts (0…1 in der Zelle). Spart leere Fläche beim Zeichnen.
func _outline(img: Image, b: Array) -> void:
	if b.is_empty():
		b.resize(BANDS)
		b.fill(Vector2(1, 0))
	var h := img.get_height()
	for i in BANDS:
		var used := img.get_region(Rect2i(0, h * i / BANDS, img.get_width(), h / BANDS + 1)).get_used_rect()
		if used.size.x > 0:
			b[i] = Vector2(minf(b[i].x, float(used.position.x) / img.get_width()), maxf(b[i].y, float(used.end.x) / img.get_width()))


## Stammlinie im Bild: Mitte (m) und Halbmesser an SPINE Höhen vom Schnitt bis zur Spitze der Wuchsart.
func _spine(out: Array, bx: Vector3) -> void:
	var pts: Array = Tree3D.trunk[0]
	var top: float = pts[-1].y
	var j := 0
	for k in SPINE:
		var y := lerpf(CUT, top, k / (SPINE - 1.0))
		while j < pts.size() - 2 and pts[j + 1].y < y:
			j += 1
		var t := clampf(inverse_lerp(pts[j].y, pts[j + 1].y, y), 0.0, 1.0)
		out.append(Vector2(pts[j].lerp(pts[j + 1], t).dot(bx), lerpf(Tree3D.trunk[1][j], Tree3D.trunk[1][j + 1], t)))
	if out.size() % (SPINE * VIEWS) == 0:
		_tops.append(top)


## Stamm an der Schnittstelle: Mitte und Halbmesser (m).
func _cut(img: Image, rect: Rect2) -> Vector2:
	var y := int((rect.end.y - CUT * 0.8165) / rect.size.y * img.get_height())
	var x0 := int(-rect.position.x / rect.size.x * img.get_width())
	var a := x0
	var b := x0
	while img.get_pixel(a, y).a > 0.5:
		a -= 1
	while img.get_pixel(b, y).a > 0.5:
		b += 1
	var m := rect.size.x / img.get_width()
	return Vector2((a + b) * 0.5 * m + rect.position.x, (b - a) * 0.5 * m)


func _write_outline(rect: Rect2, bands: Array, cuts: Array, rows: int, strips: Array, spine: Array) -> void:
	var f := FileAccess.open("res://scripts/look/probe_umriss_%d.gd" % _kind, FileAccess.WRITE)
	f.store_string("## Von tools/impostor/bake.gd geschrieben – nicht von Hand ändern.\n")
	f.store_string("const RECT := Vector4(%.3f, %.3f, %.3f, %.3f)   # Zelle im Kamera-Raum: Mitte, Größe (m)\n" % [
			rect.get_center().x, rect.get_center().y, rect.size.x, rect.size.y])
	f.store_string("const VIEWS := %d\nconst GRID := Vector2(%d, %d)\nconst KINDS := %d\nconst CUT := %.2f   # m – Schnitthöhe\n" % [
			VIEWS, COLS + 1, rows, 1, CUT])
	f.store_string("## Stamm am Schnitt je Wuchsart und Drehung: Mitte, Halbmesser (m)\nconst CUTS: Array[Vector2] = [%s]\n" %
			", ".join(cuts.map(func(c: Vector2) -> String: return "Vector2(%.3f, %.3f)" % [c.x, c.y])))
	f.store_string("## Entasteter Stamm (letzte Spalte): linker Rand des Streifens in der Zelle (0…1)\nconst STRIPS := [%s]\n" %
			", ".join(strips.map(func(x: float) -> String: return "%.4f" % x)))
	f.store_string("const TOPS := [%s]   # m – Stammhöhe je Wuchsart\n" % ", ".join(_tops.map(func(x: float) -> String: return "%.2f" % x)))
	f.store_string("## Stammlinie je Wuchsart und Drehung, %d Punkte vom Schnitt bis zur Spitze: Mitte, Halbmesser (m)\nconst SPINE_N := %d\nconst SPINE: Array[Vector2] = [%s]\n" %
			[SPINE, SPINE, ", ".join(spine.map(func(c: Vector2) -> String: return "Vector2(%.3f, %.3f)" % [c.x, c.y]))])
	f.store_string("## Je Wuchsart waagerechte Streifen von oben nach unten: links, rechts (0…1)\nconst BANDS := [\n")
	for b in bands:
		f.store_string("\t[%s],\n" % ", ".join(b.map(func(v: Vector2) -> String: return "Vector2(%.3f, %.3f)" % [v.x, v.y])))
	f.store_string("]\n")
