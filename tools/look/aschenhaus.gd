extends SceneTree
## Bäckt die Wohnhäuser der Aschewelt (24.12., Max): Basaltsockel, verkohlte Bohlen, steiles geschwungenes Schindeldach mit
## dicker Ascheschicht, Glut hinter den Fugen. Aufruf: godot --headless --script tools/look/aschenhaus.gd
## → assets/look/3d/aschenhaus_1 … 8.res (1–4 einfach, 5–8 ausgebaut mit Schlot). Tür nach +z. Flächen, die unsere feste
## Kamera nie sieht, werden weggelassen. Vertexfarbe: RGB Stoff, A Glut, reines Blau = Ascheschicht.
const CAM := Vector3(0.577, 0.577, 0.577)
var st: SurfaceTool
var r := RandomNumberGenerator.new()
var at := Transform3D()    # Lage des Teils, das gerade gebaut wird
var asche := 0.30          # wie weit die Ascheschicht das Dach bedeckt
var meta := {}             # Lichter, Rauch, Arbeitsplatz … (LookProp.building)
const HOLZ := Color(0.050, 0.044, 0.042, 0.0)
const STEIN := Color(0.105, 0.108, 0.118, 0.0)
const DACH := Color(0.060, 0.058, 0.062, 0.0)
func box(t: Transform3D, s: Vector3, c: Color, taper := 1.0) -> void:
	var v := []
	for y in [-0.5, 0.5]:
		var k := 1.0 if y < 0 else taper
		for q in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
			v.append(t * Vector3(q.x * s.x * k, y * s.y, q.y * s.z * k))
	for f in [[4,5,6,7],[3,2,1,0],[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7]]:
		quad(v[f[0]], v[f[1]], v[f[2]], v[f[3]], c)
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	a = at * a; b = at * b; c = at * c; d = at * d
	var n := (c - a).cross(b - a).normalized()
	if n.dot(CAM) < -0.12:
		return
	for p in [a, b, c, a, c, d]:
		st.set_color(col); st.set_normal(n); st.add_vertex(p)
func col(c: Color, j := 0.35) -> Color:
	var k := 1.0 + r.randf_range(-j, j); return Color(c.r * k, c.g * k, c.b * k, c.a)
func hexp(p: Vector3, rad: float, h: float, c: Color) -> void:
	var a0 := r.randf() * 0.4; var tilt := r.randf_range(-0.12, 0.12)
	for i in 6:
		var a := a0 + i * TAU / 6.0; var b := a + TAU / 6.0
		var pa := p + Vector3(cos(a) * rad, 0, sin(a) * rad); var pb := p + Vector3(cos(b) * rad, 0, sin(b) * rad)
		var ha := Vector3.UP * (h + tilt * cos(a)); var hb := Vector3.UP * (h + tilt * cos(b))
		quad(pb, pa, pa + ha, pb + hb, c)
		for q in [p + Vector3.UP * h, pb + hb, pa + ha]:
			st.set_color(c); st.set_normal(at.basis.y); st.add_vertex(at * q)
func ry(x: float, hb: float, hr: float) -> float:   # Dachlinie: unten flach auslaufend, oben sehr steil
	var t := clampf(1.0 - absf(x) / hb, 0.0, 1.0); return hr * (0.35 * t + 0.65 * t * t)
func bauen(seed_: int, w: float, d: float, hw: float, hr: float, offen := false, anbau := false, schlot := true) -> ArrayMesh:
	r.seed = seed_; st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_koerper(Vector3.ZERO, w, d, hw, hr, offen)
	if anbau:
		_koerper(Vector3(w * 0.5 + 0.75, 0, -d * 0.12), 1.7, d * 0.62, hw * 0.62, hr * 0.5, false, false)
	if schlot: _schlot(Vector3(w * 0.20, 0, -d * 0.20), hw + hr * 1.06)
	st.index()
	return st.commit(null, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
func _schlot(p: Vector3, h: float) -> void:   # Basaltbuendel, oben offen, Glut darin
	for i in 7:
		var a := i * TAU / 6.0
		var o := Vector3(cos(a), 0, sin(a)) * (0.27 if i < 6 else 0.0)
		if i == 6: hexp(p + o, 0.17, h + 0.02, Color(1.0, 0.30, 0.05, 1.0))
		else: hexp(p + o, 0.16, h + r.randf_range(-0.35, 0.3), col(STEIN))
func _koerper(o: Vector3, w: float, d: float, hw: float, hr: float, offen: bool, tuer := true) -> void:
	var hx := w * 0.5; var hz := d * 0.5; var hb := hx + 0.55
	# Sockel aus Basaltsaeulen
	var per := []
	var x := -hx
	while x <= hx: per.append(Vector3(x, 0, hz)); per.append(Vector3(x, 0, -hz)); x += 0.3
	var z := -hz
	while z <= hz: per.append(Vector3(hx, 0, z)); per.append(Vector3(-hx, 0, z)); z += 0.3
	for p in per:
		if tuer and p.z > hz - 0.1 and absf(p.x) < 0.6: continue
		hexp(o + p + Vector3(r.randf_range(-.05, .05), 0, r.randf_range(-.05, .05)), r.randf_range(0.17, 0.22), r.randf_range(0.10, 0.50) * (0.7 if offen else 1.0), col(STEIN))
	if offen:
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				box(Transform3D(Basis.from_euler(Vector3(sz * 0.05, 0, sx * -0.05)), o + Vector3(sx * hx * 0.92, hw * 0.5, sz * hz * 0.92)), Vector3(0.24, hw + 0.3, 0.24), col(HOLZ))
		for sx in [-1, 1]: box(Transform3D(Basis(), o + Vector3(sx * hx * 0.92, hw, 0)), Vector3(0.2, 0.22, d + 0.5), col(HOLZ))
		# offene Glutgrube
		for i in 14: 
			var a := i * TAU / 14.0
			hexp(o + Vector3(cos(a) * 0.72, 0, sin(a) * 0.72), 0.17, r.randf_range(0.35, 0.6), col(STEIN))
		for i in 22: box(Transform3D(Basis.from_euler(Vector3(r.randf() * 3, r.randf() * 3, r.randf() * 3)), o + Vector3(r.randf_range(-.4, .4), 0.3, r.randf_range(-.4, .4))), Vector3.ONE * r.randf_range(0.12, 0.26), Color(1.0, 0.25, 0.04, r.randf_range(0.2, 1.0)))
	else:
		# gluehender Kern hinter den Bohlen (nur durch Fugen sichtbar)
		var g := Color(1.0, 0.34, 0.06, 1.0)
		box(Transform3D(Basis(), o + Vector3(0, hw * 0.5, 0)), Vector3(w - 0.16, hw, d - 0.16), g)
		for sz in [-1.0, 1.0]:
			x = -hx
			while x < hx:
				var bw := r.randf_range(0.17, 0.27); var cx := x + bw * 0.5
				var top := hw + ry(cx, hb, hr) - 0.05
				var bot := 0.2
				if tuer and sz > 0 and absf(cx) < 0.46: bot = 1.75 + 0.5 * (1.0 - absf(cx) / 0.46)   # Spitzbogen
				var gap := 0.012 if r.randf() < 0.72 else 0.05
				if sz > 0 and absf(cx) < 0.30 and tuer:   # schmaler hoher Fensterschlitz im Giebel
					var f0 := hw + hr * 0.16; var f1 := hw + hr * 0.42
					_bohle(o, cx, bw - gap, bot, f0, sz * hz); _bohle(o, cx, bw - gap, f1 + (0.30 - absf(cx)), top, sz * hz)
				else: _bohle(o, cx, bw - gap, bot, top, sz * hz)
				x += bw
			if sz > 0 and tuer:
				var f0b := hw + hr * 0.16; var f1b := hw + hr * 0.42
				box(Transform3D(Basis(), o + Vector3(0, (f0b + f1b) * 0.5 + 0.1, hz - 0.10)), Vector3(0.62, f1b - f0b + 0.5, 0.05), g)
				for q in [-0.10, 0.10]: box(Transform3D(Basis(), o + Vector3(q, (f0b + f1b) * 0.5 + 0.1, hz)), Vector3(0.05, f1b - f0b + 0.5, 0.07), HOLZ)
				for k in 3: box(Transform3D(Basis(), o + Vector3(0, lerpf(f0b, f1b, 0.2 + k * 0.33), hz)), Vector3(0.6, 0.045, 0.07), HOLZ)
				# Tuer, Spalt gluehend
				for q in 4: box(Transform3D(Basis(), o + Vector3(-0.31 + q * 0.21, 1.0, hz - 0.04)), Vector3(0.185, 2.1, 0.08), col(HOLZ, 0.5))
				for s in [-1, 1]: box(Transform3D(Basis.from_euler(Vector3(0, 0, s * 0.03)), o + Vector3(s * 0.55, 0.95, hz + 0.08)), Vector3(0.2, 1.9, 0.22), col(HOLZ))
				for s in [-1, 1]: box(Transform3D(Basis.from_euler(Vector3(0, 0, s * 0.78)), o + Vector3(s * 0.29, 2.13, hz + 0.08)), Vector3(0.2, 0.86, 0.22), col(HOLZ))
				for k in 3: box(Transform3D(Basis(), o + Vector3(0, 0.30 - k * 0.12, hz + 0.25 + k * 0.28)), Vector3(1.3 + k * 0.2, 0.14, 0.32), col(STEIN))
		for sx in [-1.0, 1.0]:
			z = -hz
			while z < hz:
				var bw2 := r.randf_range(0.17, 0.27); var gap2 := 0.012 if r.randf() < 0.72 else 0.05
				box(Transform3D(Basis(), o + Vector3(sx * hx, (hw + 0.25) * 0.5 + 0.1, z + bw2 * 0.5)), Vector3(r.randf_range(0.08, 0.13), hw + 0.1, bw2 - gap2), col(HOLZ, 0.5))
				z += bw2
	# Balkenrahmen
	for sx in [-1, 1]:
		for sz in [-1, 1]: box(Transform3D(Basis(), o + Vector3(sx * hx, hw * 0.55, sz * hz)), Vector3(0.24, hw * 1.1, 0.24), col(HOLZ))
	for sz in [-1, 1]: box(Transform3D(Basis(), o + Vector3(0, hw + 0.05, sz * (hz + 0.05))), Vector3(w + 0.7, 0.2, 0.2), col(HOLZ))
	dach(o, d, hw, hr, hb)
func dach(o: Vector3, d: float, hw: float, hr: float, hb: float) -> void:   # Schindelreihen auf der geschwungenen Linie, First haengt leicht durch
	var L := d + 1.0; var n := int(hr * 6.0) + 6; var z := 0.0
	for s in [-1.0, 1.0]:
		for i in n:
			var x0 := hb * (1.0 - float(i) / n); var x1 := hb * (1.0 - float(i + 1.7) / n)
			var a := Vector2(x0, hw + ry(x0, hb, hr)); var b := Vector2(maxf(x1, -0.02), hw + ry(maxf(x1, 0.0), hb, hr))
			var dirv := b - a; var ang := atan2(dirv.y, -dirv.x)
			z = -L * 0.5
			while z < L * 0.5:
				var sw := r.randf_range(0.2, 0.42)
				var zc := z + sw * 0.5; var sag := -0.16 * cos(PI * zc / L) * (float(i) / n)
				var m := (a + b) * 0.5
				var bs := Basis(Vector3(0, 0, 1), -s * ang + r.randf_range(-0.05, 0.05))
				bs = bs * Basis(Vector3(0, 1, 0), r.randf_range(-0.05, 0.05))
				box(Transform3D(bs, o + Vector3(s * m.x, m.y + sag + 0.05, zc)), Vector3(dirv.length() * r.randf_range(1.0, 1.18), 0.055, sw - 0.012), col(DACH, 0.45))
				z += sw
	# Unterlage, damit nichts durchscheint
	for s in [-1.0, 1.0]:
		for i in 10:
			var x0 := hb * (1.0 - i / 10.0) * 0.97; var x1 := hb * (1.0 - (i + 1) / 10.0) * 0.97
			var y0 := hw + ry(x0, hb, hr) - 0.09; var y1 := hw + ry(x1, hb, hr) - 0.09
			var e := L * 0.5 - 0.12
			quad(o + Vector3(s * x0, y0, e), o + Vector3(s * x0, y0, -e), o + Vector3(s * x1, y1 - 0.1, -e), o + Vector3(s * x1, y1 - 0.1, e), HOLZ)
			quad(o + Vector3(s * x0, y0, -e), o + Vector3(s * x0, y0, e), o + Vector3(s * x1, y1 - 0.1, e), o + Vector3(s * x1, y1 - 0.1, -e), HOLZ)
	kappe(o, d, hw, hr, hb)
	# Ortgang und Hoerner: Sparren laufen ueber den First hinaus
	for sz in [-1.0, 1.0]:
		for s in [-1.0, 1.0]:
			var prev := Vector2(hb + 0.12, hw - 0.02)
			for i in range(1, 9):
				var t := i / 7.0; var nx := Vector2(hb * (1.0 - t), hw + ry(hb * (1.0 - t), hb, hr) + 0.08) if i < 8 else prev + (prev - Vector2(hb / 7.0, hw + ry(hb / 7.0, hb, hr) + 0.08)).normalized() * hr * 0.24
				var dv := nx - prev; var mid := (nx + prev) * 0.5
				box(Transform3D(Basis(Vector3(0, 0, 1), s * (PI * 0.5 - atan2(dv.y, -dv.x))), o + Vector3(s * mid.x, mid.y, sz * (L * 0.5 + 0.02 + 0.03 * s))), Vector3(0.17, dv.length() + 0.05, 0.12), col(HOLZ), 0.45 if i == 8 else 1.0)
				prev = nx
	for i in 7: box(Transform3D(Basis(), o + Vector3(0, hw + hr + 0.05 - 0.16 * cos(PI * (-0.5 + (i + 0.5) / 7.0)), -L * 0.5 + L * (i + 0.5) / 7.0)), Vector3(0.22, 0.13, L / 7.0 + 0.02), col(HOLZ))
func _bohle(o: Vector3, x: float, w: float, y0: float, y1: float, z: float) -> void:
	if y1 - y0 < 0.05: return
	box(Transform3D(Basis.from_euler(Vector3(0, 0, r.randf_range(-0.006, 0.006))), o + Vector3(x, (y0 + y1) * 0.5, z)), Vector3(w, y1 - y0, r.randf_range(0.08, 0.14)), col(HOLZ, 0.5))

# weiche, dicke Ascheschicht auf dem Dach: glatte Flaeche, taucht dort unter die Schindeln, wo keine Asche liegt
func kappe(o: Vector3, d: float, hw: float, hr: float, hb: float) -> void:
	var L := d + 1.06; var nx := 30; var nz := 18
	var no := FastNoiseLite.new(); no.seed = r.randi(); no.frequency = 0.62; no.fractal_octaves = 3
	var P := func(i: int, j: int) -> Vector3:
		var u := float(i) / nx * 2.0 - 1.0; var x := u * (hb + 0.05); var z := (float(j) / nz - 0.5) * L
		var t := 1.0 - absf(u)
		var y := hw + ry(x, hb, hr) - 0.16 * cos(PI * z / L) * t
		var e := (ry(x + 0.05, hb, hr) - ry(x - 0.05, hb, hr)) / 0.1
		var n := Vector3(-e, 1, 0).normalized()
		if absf(x) < 0.12: n = Vector3.UP
		var k := no.get_noise_2d((absf(x) * 1.0 + y * 0.9) * 1.1 + 7.0 * signf(x), z * 1.1) * 1.5
		var first := smoothstep(0.80, 1.0, t) * 0.55; var traufe := smoothstep(0.42, 0.0, t) * 0.75
		var th := smoothstep(-0.05, 0.75, k * 0.8 + asche + first + traufe) * (0.13 + 0.10 * traufe + 0.05 * first)
		var rand := smoothstep(0.0, 0.10, 0.5 - absf(float(j) / nz - 0.5)) * smoothstep(0.0, 0.05, 1.0 - absf(u))
		return o + Vector3(x, y + 0.03, z) + n * (th * 1.35 * rand - 0.035 * (1.0 - rand * 0.0) + 0.05)
	for i in nx:
		for j in nz: quad(P.call(i, j), P.call(i + 1, j), P.call(i + 1, j + 1), P.call(i, j + 1), Color(0.6, 0.6, 1.0, 0.0))


func sichern(m: ArrayMesh, name: String) -> void:
	for k in meta:
		m.set_meta(k, meta[k])
	meta = {}
	ResourceSaver.save(m, "res://assets/look/3d/%s.res" % name, ResourceSaver.FLAG_COMPRESS)
	print("%-16s %6d Dreiecke  %s" % [name, m.surface_get_array_index_len(0) / 3, m.get_aabb()])


func _initialize() -> void:
	asche = 0.05
	for i in 8:
		var fine := i >= 4
		var k := i % 4
		var m := bauen(20 + i, 2.5 + 0.12 * (k % 3), 2.8 + 0.15 * (k % 2), 1.5 if not fine else 1.7,
				[2.6, 3.1, 2.9, 3.4][k] + (0.5 if fine else 0.0), false, false, fine)
		meta["lichter"] = [[Vector3(0, 0, 2.1), 2.6]]
		if fine:
			meta["zeichen"] = [["rauch", Vector3(0.52, m.get_aabb().end.y + 0.1, -0.58), 0.7]]
		sichern(m, "aschenhaus_%d" % (i + 1))
	quit()
