## Kiefern als Vorlage für den Wald-Impostor (tools/impostor/bake.gd, nur beim Backen benutzt). Alles aus Code (Max,
## 22.12., Vorbild: Kiefern-Reel von Gab3D): Stamm mit Rindenplatten, geschwungene Äste, Nadelbüschel aus einzelnen
## Halmen. Vier Wuchsarten und ein Stumpf (KINDS). Farben und Rinde malt tree.gdshader anhand dieser Eckpunkt-Werte:
##   Holz:   COLOR = (0, Höhe, helles Bruchholz, 0), UV = (Winkel 0…1, Meter entlang), UV2.x = Rindenplatten rundum
##   Nadeln: COLOR = (Spitze 0…1, Höhe, 0, 1),       UV = (Zufall je Büschel, außen 0…1), UV2.x = verdorrt 0…1

const HEIGHT := 5.6
## Je Wuchsart: Stammlänge, Halbmesser, Neigung, Äste, Anteil begrünt, verdorrt, oben abgebrochen
const KINDS := [
	{"len": 5.5, "r": 0.21, "lean": 0.03, "limbs": 17, "green": 0.92, "dry": 0.0, "snap": false},
	{"len": 5.6, "r": 0.2, "lean": 0.05, "limbs": 20, "green": 0.45, "dry": 1.0, "snap": false},
	{"len": 3.3, "r": 0.23, "lean": 0.38, "limbs": 17, "green": 0.0, "dry": 1.0, "snap": true},
	{"len": 5.0, "r": 0.18, "lean": 0.16, "limbs": 16, "green": 0.75, "dry": 0.3, "snap": false},
	{"len": 0.5, "r": 0.21, "lean": 0.05, "limbs": 0, "green": 0.0, "dry": 0.0, "snap": true},   # Stumpf
]

static var _st: SurfaceTool
static var _rng := RandomNumberGenerator.new()


static func build(kind: int, seed_v: int) -> ArrayMesh:
	_rng.seed = seed_v
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var k: Dictionary = KINDS[kind]
	var az := _rng.randf() * TAU
	var dir := (Vector3.UP + Vector3(cos(az), 0, sin(az)) * float(k["lean"])).normalized()
	var pts := [Vector3(0, -0.1, 0)]
	var rads := []
	var segs := 44
	for i in segs:   # Stamm: leicht geschwungen, richtet sich nach oben auf
		dir = (dir + Vector3(_rng.randf_range(-0.05, 0.05), 0.015, _rng.randf_range(-0.05, 0.05))).normalized()
		pts.append(pts[-1] + dir * float(k["len"]) / segs)
	for i in segs + 1:
		var t := float(i) / segs
		var end := 0.62 if k["snap"] else 0.07
		rads.append(float(k["r"]) * (lerpf(1.0, end, pow(t, 0.9)) + 0.6 * exp(-t * float(k["len"]) * 3.2)))
	_tube(pts, rads, 28, true)
	if k["snap"]:
		_splinters(pts[-1], dir, rads[-1], 15, minf(0.42, float(k["len"]) * 0.5))
	for i in 6:   # Wurzelanlauf
		var a := TAU * (i + _rng.randf_range(-0.3, 0.3)) / 6.0
		var o := Vector3(cos(a), 0, sin(a))
		var reach := _rng.randf_range(0.2, 0.42) * float(k["r"]) / 0.2
		var rp := []
		var rr := []
		for j in 8:
			var t := j / 7.0
			rp.append(o * (0.08 + reach * t) + Vector3.UP * (0.34 * (1.0 - t) * (1.0 - t) - 0.09 * t))
			rr.append(lerpf(0.12, 0.03, t))
		_tube(rp, rr, 10)
	for i in 6 if k["limbs"] else 0:   # abgebrochene Aststummel am kahlen Stamm
		var idx := int(segs * _rng.randf_range(0.1, 0.42))
		var a := TAU * i * 0.382 + _rng.randf_range(-0.4, 0.4)
		var d := (Vector3(cos(a), _rng.randf_range(0.2, 0.9), sin(a))).normalized()
		var l: float = _rng.randf_range(0.14, 0.3) + rads[idx]
		var r := _rng.randf_range(0.03, 0.055)
		_tube([pts[idx], pts[idx] + d * l * 0.6, pts[idx] + d * l], [r * 1.5, r, r * 0.9], 8)
		_splinters(pts[idx] + d * l, d, r * 0.9, 5, 0.1)
	var n: int = k["limbs"]
	for i in n:
		var t := lerpf(0.27, 0.98, pow((i + _rng.randf_range(0.0, 0.8)) / n, 0.9))
		if k["snap"]:
			t = lerpf(0.3, 0.95, float(i) / n)
		var idx := clampi(int(t * segs), 1, segs - 1)
		var a := i * 2.4 + _rng.randf_range(-0.45, 0.45)
		# Umriss: unten ausladend, Mitte unruhig, oben schmal
		var l := lerpf(2.0, 0.4, pow(t, 1.1)) * _rng.randf_range(0.6, 1.15)
		if k["snap"]:
			l = _rng.randf_range(0.6, 1.5)
		var up := lerpf(-0.12, 0.95, t * t)
		_branch(pts[idx], Vector3(cos(a), up, sin(a)).normalized(), l, minf(rads[idx] * 0.5, 0.055), k, 0,
				_rng.randf() < float(k["green"]))
	if not k["snap"]:
		for i in 4 if k["green"] > 0.5 else 0:
			_tuft(pts[-1 - i], (dir + _rand3() * 0.5).normalized(), 0.7, k)
	return _st.commit()


## Ast: geht flach hinaus und schwingt am Ende nach oben; Zweige und Büschel sitzen auf der äußeren Hälfte.
static func _branch(p: Vector3, d: Vector3, length: float, r: float, k: Dictionary, depth: int, green: bool) -> void:
	var segs := 12 if depth == 0 else 8
	var pts := [p]
	var rads := [r]
	var wob := 0.2 if green else 0.3
	for i in segs:
		var t := float(i + 1) / segs
		d = (d + _rand3() * wob + Vector3.UP * lerpf(-0.03, 0.17, t)).normalized()
		pts.append(pts[-1] + d * length / segs)
		rads.append(lerpf(r, 0.009, pow(t, 0.75)))
	_tube(pts, rads, 8)
	if depth < 2:
		var n: int = [5, 2][depth]
		for i in n:
			var t := lerpf(0.3, 0.92, (i + _rng.randf()) / n)
			var idx := clampi(int(t * segs), 1, segs - 1)
			var side := d.cross(Vector3.UP).normalized() * (1.0 if i % 2 == 0 else -1.0)
			var bd := (d * 0.8 + side * _rng.randf_range(0.5, 1.0) + Vector3.UP * _rng.randf_range(0.0, 0.5)).normalized()
			_branch(pts[idx], bd, length * _rng.randf_range(0.28, 0.5), rads[idx] * 0.65, k, depth + 1, green)
	if green:
		_tuft(pts[-1], d, _rng.randf_range(0.5, 0.78), k)
		for i in [2, 1, 1][depth]:
			_tuft(pts[segs - 2 - i * 2], (d + _rand3() * 0.7).normalized(), _rng.randf_range(0.4, 0.62), k)


## Nadelbüschel wie ein Pinsel: Halme fächern um die Ast-Richtung auf und biegen sich nach oben. Die Normalen folgen
## der runden Büschelform statt dem einzelnen Halm – dadurch liegt das Licht weich und wie gemalt auf der Krone.
static func _tuft(p: Vector3, d: Vector3, size: float, k: Dictionary) -> void:
	d = (d + Vector3.UP * 0.35).normalized()
	var rnd := _rng.randf()
	var dry := clampf(float(k["dry"]) + (_rng.randf_range(-0.35, 0.35) if k["dry"] > 0.0 and k["dry"] < 1.0 else 0.0), 0.0, 1.0)
	var side := d.cross(Vector3(0.21, 0.4, 0.9)).normalized()
	var up := side.cross(d)
	var mid := p + d * 0.12 * size
	for i in 64:
		var a := _rng.randf() * TAU
		var spread := sqrt(_rng.randf()) * 0.95
		var o := side * cos(a) + up * sin(a) * 0.6
		var dir := (d + o * spread).normalized()
		var base := p + d * _rng.randf_range(-0.3, 0.2) * size
		var l := _rng.randf_range(0.2, 0.42) * size * (1.15 - spread * 0.25)
		var bend := Vector3.UP * l * 0.25
		var m := base + dir * l * 0.55 + bend * 0.25
		var tip := base + dir * l + bend
		var w := dir.cross(_rand3()).normalized() * _rng.randf_range(0.016, 0.026) * size
		var outer := clampf(Vector2(tip.x, tip.z).length() / 1.1 + 0.25, 0.0, 1.0)
		var quad := [[base - w * 0.5, 0.0], [base + w * 0.5, 0.0], [m + w, 0.55], [m - w, 0.55], [tip, 1.0]]
		for v in [0, 1, 2, 0, 2, 3, 3, 2, 4]:
			var q: Vector3 = quad[v][0]
			_st.set_normal(((q - mid).normalized() + Vector3.UP * 0.35 + dir * 0.3).normalized())
			_st.set_color(Color(quad[v][1], clampf(q.y / HEIGHT, 0.0, 1.0), 0.0, 1.0))
			_st.set_uv(Vector2(rnd, outer))
			_st.set_uv2(Vector2(dry, 0.0))
			_st.add_vertex(q)


## Zackige Bruchkante aus hellem Holz.
static func _splinters(p: Vector3, d: Vector3, r: float, n: int, l: float) -> void:
	var side := d.cross(Vector3(0.3, 0.1, 1.0)).normalized()
	var up := side.cross(d)
	for i in n:
		var a := TAU * i / n
		var o := side * cos(a) + up * sin(a)
		var o2 := side * cos(a + TAU / n * 1.3) + up * sin(a + TAU / n * 1.3)
		var tip := p + (o + o2) * r * 0.42 + d * l * pow(_rng.randf(), 1.6)
		for tri in [[p + o * r, p + o2 * r, tip], [p, p + o * r, tip], [p + o2 * r, p, tip]]:
			for v in tri:
				_st.set_normal((o + d * 0.4).normalized())
				_st.set_color(Color(0, clampf(v.y / HEIGHT, 0, 1), 1.0, 0))
				_st.set_uv(Vector2(float(i) / n, (v - p).dot(d)))
				_st.set_uv2(Vector2(3, 0))
				_st.add_vertex(v)


static func _tube(pts: Array, rads: Array, sides: int, trunk := false) -> void:
	var plates := maxf(3.0, roundf(TAU * float(rads[rads.size() / 4]) / 0.17))
	var ph := _rng.randf() * TAU
	var from := _rng.randf() * 20.0
	var side := Vector3(1, 0, 0)
	var rings := []
	for i in pts.size():
		var fwd: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		side = (side - fwd * side.dot(fwd)).normalized() if absf(side.dot(fwd)) < 0.95 else fwd.cross(Vector3.UP).normalized()
		var up := fwd.cross(side)
		if i > 0:
			from += pts[i].distance_to(pts[i - 1])
		var ring := []
		for s in sides + 1:
			var a := TAU * s / sides
			var o := side * cos(a) + up * sin(a)
			var knob := 0.07 * sin(a * 3.0 + ph + from) + 0.05 * sin(a * 5.0 - ph - from * 2.0) if trunk else 0.0
			ring.append([pts[i] + o * float(rads[i]) * (1.0 + knob), o, Vector2(float(s) / sides, from)])
		rings.append(ring)
	for i in pts.size() - 1:
		for s in sides:
			for v in [rings[i][s], rings[i + 1][s], rings[i][s + 1], rings[i][s + 1], rings[i + 1][s], rings[i + 1][s + 1]]:
				_st.set_normal(v[1])
				_st.set_color(Color(0, clampf(v[0].y / HEIGHT, 0, 1), 0, 0))
				_st.set_uv(v[2])
				_st.set_uv2(Vector2(plates, 0))
				_st.add_vertex(v[0])


static func _rand3() -> Vector3:
	return Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
