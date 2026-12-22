## Detailreicher toter Baum als Vorlage für den Wald-Impostor (tools/impostor/bake.gd, nur beim Backen benutzt):
## Form-Sprache wie TreeMesh, aber feine Röhren, Rindenwülste, drei Ast-Ebenen und vier Wuchsarten (seed % 4).
## Farbe über Eckpunkte (unten Ruß), Rinde kommt per Shader (bake_tri.gdshader).


const HEIGHT := 4.5


static func build(seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var kind := seed_v % 4   # 0 knorrig, 1 gegabelt, 2 abgebrochen, 3 schief und schlank
	var lean := Vector3(rng.randf_range(-0.15, 0.15), 1.0, rng.randf_range(-0.15, 0.15))
	if kind == 3:
		lean += Vector3(0.35, 0, 0.2)
	lean = lean.normalized()
	var r0: float = [0.3, 0.32, 0.36, 0.22][kind]
	var length: float = HEIGHT * [0.82, 0.5, 0.48, 0.9][kind]
	var top := _limb(st, rng, Vector3(0, -0.1, 0), lean, length, r0, [0.05, 0.16, 0.2, 0.04][kind], 16, 18,
			[0, 1, 2, 0][kind])
	if kind == 1:   # zwei Stämme aus der Gabel
		for side in [-1.0, 1.0]:
			var d: Vector3 = (lean + Vector3(side * 0.45, 0, side * -0.2)).normalized()
			_limb(st, rng, top - lean * 0.1, d, HEIGHT * 0.45, 0.17, 0.03, 12, 12, 0)
	var roots := rng.randi_range(3, 5)
	for k in roots:   # Wurzelanlauf: ungleich lang, krallt sich in den Boden
		var a := TAU * (k + rng.randf_range(-0.3, 0.3)) / roots
		var o := Vector3(cos(a), 0, sin(a))
		var reach := rng.randf_range(0.45, 0.95) * r0 / 0.3
		var pts := []
		var rads := []
		for i in 8:
			var t := i / 7.0
			pts.append(Vector3(0, 0.55 * (1.0 - t) * (1.0 - t) - 0.08 * t, 0) + o * (0.1 + reach * t)
					+ Vector3(rng.randf_range(-0.03, 0.03), 0, rng.randf_range(-0.03, 0.03)))
			rads.append(lerpf(0.15 * r0 / 0.3, 0.02, t))
		_tube(st, pts, rads, 10, rng)
	st.index()
	st.generate_normals()
	return st.commit()


static func _limb(st: SurfaceTool, rng: RandomNumberGenerator, p: Vector3, d: Vector3, length: float, r0: float, r1: float,
		sides: int, segs: int, depth: int) -> Vector3:
	var pts := [p]
	var rads := [r0]
	var dir := d
	var wob := 0.06 if depth == 0 else 0.16
	for s in segs:
		dir = (dir + Vector3(rng.randf_range(-wob, wob), rng.randf_range(-0.02, 0.05), rng.randf_range(-wob, wob))).normalized()
		pts.append(pts[-1] + dir * length / segs)
		rads.append(lerpf(r0, r1, pow(float(s + 1) / segs, 0.8)))
	_tube(st, pts, rads, sides, rng)
	if depth >= 3:
		return pts[-1]
	var n: int = [6, 4, 3][depth]
	for b in n:
		var t := rng.randf_range(0.4 if depth == 0 else 0.25, 0.95)
		var idx := clampi(int(t * segs), 1, segs - 1)
		var a := TAU * (float(b) / n) + rng.randf_range(-0.5, 0.5)
		var out := Vector3(cos(a), 0.0, sin(a))
		var bd := (dir * rng.randf_range(0.5, 1.1) + out * 1.1).normalized()
		var bl := length * 0.5 * rng.randf_range(0.6, 1.05) * (1.15 - t * 0.45)
		_limb(st, rng, pts[idx], bd, bl, rads[idx] * 0.58, 0.008, maxi(5, sides / 2), maxi(4, segs / 2), depth + 1)
	return pts[-1]


static func _tube(st: SurfaceTool, pts: Array, rads: Array, sides: int, rng: RandomNumberGenerator) -> void:
	var rings := []
	var ph := rng.randf() * TAU
	for i in pts.size():
		var fwd: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := fwd.cross(Vector3(0.3, 0.1, 1.0).normalized()).normalized()
		var up := side.cross(fwd)
		var ring := []
		for s in sides:
			var a := TAU * s / sides
			# Rindenwülste: längs laufende Rippen, leicht gedreht
			var rr: float = rads[i] * (1.0 + 0.09 * sin(a * 5.0 + ph + i * 0.35) + 0.05 * sin(a * 11.0 - i * 0.6))
			ring.append(pts[i] + (side * cos(a) + up * sin(a)) * rr)
		rings.append(ring)
	for i in pts.size() - 1:
		for s in sides:
			var a: Vector3 = rings[i][s]
			var b: Vector3 = rings[i][(s + 1) % sides]
			var c: Vector3 = rings[i + 1][s]
			var e: Vector3 = rings[i + 1][(s + 1) % sides]
			for v in [a, c, b, b, c, e]:
				st.set_color(TreeMesh.BARK_LOW.lerp(TreeMesh.BARK_HIGH, clampf(0.3 + v.y / 2.6, 0.0, 1.0)))
				st.add_vertex(v)
	var last: Array = rings[-1]
	for s in sides:
		st.set_color(TreeMesh.BARK_HIGH)
		for v in [pts[-1], last[(s + 1) % sides], last[s]]:
			st.add_vertex(v)
