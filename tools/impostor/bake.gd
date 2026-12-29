## Impostor-Bäcker (22.12.): fotografiert die Nadelbäume (nadelbaum.gd + tree.gdshader, alles gerechnet) aus dem Spielwinkel
## (Orthokamera wie camera_rig.gd). Ergebnis je Baumart: drei Atlanten (Farbe, Normale im Kamera-Raum, Tiefe) für
## shaders/impostor.gdshader; oben VIEWS Drehungen, darunter dieselben kahl, letzte Spalte: die entasteten Stämme als
## halb so breite Streifen, zwei je Zelle. Dazu die Umrisse aller Arten als Skript (scripts/look/baum_umriss.gd). Danach tools/impostor/saum.py
## (verkleinern, Ränder auffüllen, WebP).
## Aufruf (braucht Bild, nicht --headless, rund 3 Minuten):
## xvfb-run godot --path . --rendering-driver opengl3 -s tools/impostor/bake.gd -- <ordner>
extends SceneTree

const Tree3D := preload("res://tools/impostor/nadelbaum.gd")
const PITCH := -35.264
const YAW := 45.0
const SEEDS := [4, 1, 2, 3, 5, 6]   # je Baumart
const VIEWS := 3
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

var _rects := []           # je Baumart, wie im Umriss-Skript
var _strips := []
var _tops := []
var _spines := []
var _bands := []


func _initialize() -> void:
	_bake.call_deferred(OS.get_cmdline_user_args()[0])


func _bake(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	for kind in SEEDS.size():
		await _bake_kind(kind, out_dir)
	_write_outline()
	quit()


func _bake_kind(kind: int, out_dir: String) -> void:
	var cam_basis := Basis.from_euler(Vector3(deg_to_rad(PITCH), deg_to_rad(YAW), 0))
	var trees: Array[MeshInstance3D] = []
	var rect := Rect2()
	var spine := []
	for look in 3:   # belaubt, kahl, entastet
		var mi := MeshInstance3D.new()
		mi.mesh = Tree3D.build(kind, SEEDS[kind], look > 0, look == 2)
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
	var strip := cell.x / 2
	var strips := []
	var bands := []
	for mode in 3:
		mat.set_shader_parameter("mode", mode)
		var atlas := Image.create(cell.x * (VIEWS + 1), cell.y * 2, false, Image.FORMAT_RGBA8)
		for look in 3:
			for k in VIEWS:
				var t := trees[look]
				t.visible = true
				t.rotation.y = TAU * k / VIEWS
				for f in 3:
					await process_frame
				var img := vp.get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				t.visible = false
				if look == 2:
					if mode == 0:
						var y := int((rect.end.y - CUT * 0.8165) / rect.size.y * cell.y)   # nur was über dem Schnitt liegt
						var used := img.get_region(Rect2i(0, 0, cell.x, y)).get_used_rect()
						strips.append(clampi(used.get_center().x - strip / 2, 0, cell.x - strip))
						if used.size.x > strip:
							push_warning("Art %d: Stamm %d breiter als sein Streifen (%d > %d)" % [kind, k, used.size.x, strip])
					atlas.blit_rect(img, Rect2i(strips[k], 0, strip, cell.y), Vector2i(VIEWS * cell.x + k % 2 * strip, k / 2 * cell.y))
					continue
				atlas.blit_rect(img, Rect2i(Vector2i.ZERO, cell), Vector2i(k * cell.x, look * cell.y))
				if mode == 0 and look == 0:
					_outline(img, bands)
		atlas.save_png(out_dir.path_join("baum%d_%s.png" % [kind, ["col", "nrm", "dep"][mode]]))
	vp.queue_free()
	_rects.append(rect)
	_strips.append(strips.map(func(x: int) -> float: return float(x) / cell.x))
	_spines.append(spine)
	_bands.append(bands)
	print("Art ", kind, " Zelle ", cell / OVERSAMPLE)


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


## Stammlinie im Bild: Mitte (m) und Halbmesser an SPINE Höhen vom Schnitt bis zur Spitze.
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
	if out.size() == SPINE * VIEWS:
		_tops.append(top)


func _write_outline() -> void:
	var v2 := func(v: Vector2) -> String: return "Vector2(%.3f, %.3f)" % [v.x, v.y]
	var num := func(x: float) -> String: return "%.4f" % x
	var rows := func(list: Array, one: Callable) -> String:
		return "".join(list.map(func(row: Array) -> String: return "\t[%s],\n" % ", ".join(row.map(one))))
	var f := FileAccess.open("res://scripts/look/baum_umriss.gd", FileAccess.WRITE)
	f.store_string("## Von tools/impostor/bake.gd geschrieben – nicht von Hand ändern. Alles je Baumart.\n")
	f.store_string("const VIEWS := %d\nconst GRID := Vector2(%d, 2)\nconst CUT := %.2f   # m – Schnitthöhe\nconst SPINE_N := %d\n" % [VIEWS, VIEWS + 1, CUT, SPINE])
	f.store_string("## Zelle im Kamera-Raum: Mitte, Größe (m)\nconst RECTS: Array[Vector4] = [%s]\n" % ", ".join(_rects.map(func(r: Rect2) -> String:
		return "Vector4(%.3f, %.3f, %.3f, %.3f)" % [r.get_center().x, r.get_center().y, r.size.x, r.size.y])))
	f.store_string("const TOPS := [%s]   # m – Stammhöhe\n" % ", ".join(_tops.map(num)))
	f.store_string("## Entasteter Stamm (letzte Spalte): linker Rand des Streifens in der Zelle (0…1)\nconst STRIPS := [\n%s]\n" % rows.call(_strips, num))
	f.store_string("## Stammlinie je Drehung, SPINE_N Punkte vom Schnitt bis zur Spitze: Mitte, Halbmesser (m)\nconst SPINE := [\n%s]\n" % rows.call(_spines, v2))
	f.store_string("## Waagerechte Streifen von oben nach unten: links, rechts (0…1)\nconst BANDS := [\n%s]\n" % rows.call(_bands, v2))
	f.store_string("""

## Wo im Atlas die Rinde eines Stammstücks liegt (shaders/rundholz.gdshader: strip); mid = SPINE dort, h0 bis h1 = Höhe (m).
static func bark(kind: int, view: int, mid: Vector2, h0: float, h1: float) -> Vector4:
	var r := RECTS[kind]
	var u: float = VIEWS + view % 2 * 0.5 + (mid.x - r.x) / r.z + 0.5 - STRIPS[kind][view]
	var v := view / 2 + 0.5 + r.y / r.w
	return Vector4(u / GRID.x, mid.y / r.z / GRID.x, (v - h0 * 0.8165 / r.w) / GRID.y, (v - h1 * 0.8165 / r.w) / GRID.y)
""")
