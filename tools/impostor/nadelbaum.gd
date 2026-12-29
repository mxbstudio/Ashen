## Dichte Nadelbäume als Vorlage für den Wald-Impostor (tools/impostor/bake.gd, nur beim Backen benutzt). Alles aus Code:
## Stamm mit Wurzelanlauf, Äste in Quirlen, Zweige als Fächer, hängende Behänge, jede Nadel einzeln. Danach rechnet
## _shade in einem Raster aus, wie viel Himmel jede Nadel sieht – daher kommen die dunklen Tiefen zwischen den Lagen.
## Eckpunkt-Werte für tree.gdshader:
##   Holz:   COLOR = (0, Licht, helles Bruchholz, 0), UV = (Winkel 0…1, Meter entlang), UV2 = (Rindenplatten rundum, 0)
##   Nadeln: COLOR = (Spitze 0…1, Licht, Flechte, 1), UV = (Zufall je Zweig, Himmel von oben), UV2.x = verdorrt 0…1

## len Stammlänge, r Halbmesser, lean Neigung, wild Schwung im Stamm, from Kronenansatz (Anteil), wide Kronenradius unten,
## form Umriss (1 = Kegel, < 1 = Säule), rows Abstand der Astquirle, low/high Astneigung unten/oben, sag Durchhängen,
## hang Behang (m), size Nadellänge, dry verdorrt, lichen Bartflechten, gaps Lücken, dead kahle Seite (Anteil)
const KINDS := [
	{"name": "Urfichte", "len": 15.5, "r": 0.5, "lean": 0.015, "wild": 0.02, "from": 0.2, "wide": 3.1, "form": 0.8, "rows": 0.52,
		"low": -0.3, "high": 0.7, "sag": 0.55, "hang": 0.6, "size": 0.17, "dry": 0.04, "lichen": 0.25, "gaps": 0.08, "dead": 0.0},
	{"name": "Lanzentanne", "len": 14.0, "r": 0.3, "lean": 0.02, "wild": 0.02, "from": 0.13, "wide": 1.45, "form": 0.55, "rows": 0.36,
		"low": -0.55, "high": 0.5, "sag": 0.5, "hang": 0.28, "size": 0.15, "dry": 0.0, "lichen": 0.06, "gaps": 0.04, "dead": 0.0},
	{"name": "Wettertanne", "len": 6.2, "r": 0.68, "lean": 0.05, "wild": 0.08, "from": 0.44, "wide": 2.9, "form": 0.4, "rows": 0.44,
		"low": -0.15, "high": 0.15, "sag": 0.45, "hang": 0.5, "size": 0.18, "dry": 0.1, "lichen": 0.4, "gaps": 0.12, "dead": 0.0, "tops": 3},
	{"name": "Witwenfichte", "len": 13.4, "r": 0.44, "lean": 0.07, "wild": 0.04, "from": 0.2, "wide": 2.7, "form": 0.7, "rows": 0.4,
		"low": -0.4, "high": 0.5, "sag": 0.6, "hang": 0.75, "size": 0.17, "dry": 0.3, "lichen": 0.4, "gaps": 0.12, "dead": 0.42},
	{"name": "Krummkiefer", "len": 7.8, "r": 0.42, "lean": 0.12, "wild": 0.3, "from": 0.4, "wide": 2.6, "form": 0.3, "rows": 0.0,
		"low": 0.1, "high": 0.5, "sag": 0.1, "hang": 0.0, "size": 0.19, "dry": 0.06, "lichen": 0.2, "gaps": 0.0, "dead": 0.0},
	{"name": "Jungfichte", "len": 4.6, "r": 0.11, "lean": 0.03, "wild": 0.03, "from": 0.03, "wide": 1.3, "form": 0.9, "rows": 0.19,
		"low": -0.05, "high": 0.8, "sag": 0.3, "hang": 0.16, "size": 0.14, "dry": 0.0, "lichen": 0.0, "gaps": 0.03, "dead": 0.0},
]
const VOX := 0.2                                  # m – Raster für das Himmelslicht

static var _v := PackedVector3Array()
static var _n := PackedVector3Array()
static var _c := PackedColorArray()
static var _uv := PackedVector2Array()
static var _uv2 := PackedVector2Array()
static var _rng := RandomNumberGenerator.new()
static var _leaf := RandomNumberGenerator.new()   # eigene Würfel: der kahle Baum hat genau dieselben Äste
static var _bare := false
static var _stripped := false                      # entastet: statt der Äste nur Stummel mit hellem Holz
static var _k: Dictionary
static var trunk := []                            # zuletzt gebauter Stamm: [Punkte, Halbmesser]


static func build(kind: int, seed_v: int, bare: bool, stripped := false) -> ArrayMesh:
	_rng.seed = seed_v
	_leaf.seed = seed_v
	_bare = bare
	_stripped = stripped
	_k = KINDS[kind]
	_v.clear()
	_n.clear()
	_c.clear()
	_uv.clear()
	_uv2.clear()
	var tops: int = _k.get("tops", 0)
	var az := _rng.randf() * TAU
	var lean := Vector3(cos(az), 0, sin(az)) * float(_k["lean"])
	trunk = _stem(Vector3(0, -0.2, 0), (Vector3.UP + lean).normalized(), _k["len"], _k["r"], 0.55 if tops else 0.06, true)
	_roots()
	if _k["rows"] == 0.0:
		_pads(az)
	else:
		_crown(trunk, _k["from"], _k["wide"], _k["form"], az)
	var mark := _v.size()
	for i in tops:   # Kandelaber: mehrere Wipfel wachsen aus der alten Bruchstelle, jeder wie eine eigene Fichte
		var a := az + TAU * (i + _rng.randf_range(-0.2, 0.2)) / tops
		var at: Vector3 = trunk[0][-1 - i * 5]
		var out := Vector3(cos(a), 0, sin(a))
		var up := _stem(at, (out * (0.45 if i == 0 else 2.6) + Vector3.UP * 0.7).normalized(), [6.6, 5.6, 4.2][i], 0.3 - i * 0.04, 0.08, false)
		_crown(up, 0.2, [1.75, 1.35, 1.15][i], 0.75, a)
	if stripped:
		_drop(mark)
	if tops:
		_splinters(trunk[0][-1], Vector3.UP, trunk[1][-1], 15, 1.0)
	_shade()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_COLOR] = _c
	arr[Mesh.ARRAY_TEX_UV] = _uv
	arr[Mesh.ARRAY_TEX_UV2] = _uv2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Stamm oder Wipfel: geschwungen, richtet sich nach oben auf.
static func _stem(p: Vector3, dir: Vector3, length: float, r0: float, thin: float, foot: bool) -> Array:
	var segs := 60
	var pts := [p]
	var rads := []
	var wild: float = _k["wild"]
	var ph := _rng.randf() * TAU
	for i in segs:
		var t := float(i) / segs
		var swing := Vector3(sin(t * 7.0 + ph), 0, cos(t * 5.3 + ph * 2.0)) * wild * 0.35
		dir = (dir + _rand3(_rng) * 0.02 + swing + Vector3.UP * (0.012 if foot else 0.07)).normalized()
		pts.append(pts[-1] + dir * length / segs)
	for i in segs + 1:
		var t := float(i) / segs
		rads.append(r0 * (lerpf(1.0, thin, pow(t, 0.9)) + (0.5 * exp(-t * length * 1.9) if foot else 0.0)))
	_tube(pts, rads, 36 if foot else 16, foot)
	return [pts, rads]


## Wurzelanlauf: Wülste laufen vom Stamm aus geschlängelt in den Boden.
static func _roots() -> void:
	var r0: float = _k["r"]
	var n := 5 + int(r0 * 8.0)
	for i in n:
		var a := TAU * (i + _rng.randf_range(-0.35, 0.35)) / n
		var reach := _rng.randf_range(1.3, 2.9) * r0
		var bend := _rng.randf_range(-0.8, 0.8)
		var ph := _rng.randf() * TAU
		var pts := []
		var rads := []
		for j in 13:
			var t := j / 12.0
			var o := Vector3(cos(a + bend * t * t + 0.16 * sin(t * 8.0 + ph)), 0, sin(a + bend * t * t + 0.16 * sin(t * 8.0 + ph)))
			pts.append(o * (r0 * 0.5 + reach * t) + Vector3.UP * (r0 * 2.0 * pow(1.0 - t, 2.6) + 0.12 * sin(t * 9.0 + ph) * t * r0 - 0.16 * t * t))
			rads.append(lerpf(r0 * 0.42, 0.02, pow(t, 0.6)))
		_tube(pts, rads, 10)


## Krone: Quirle von Ästen entlang des Stamms, unten lang und schwer, oben kurz und aufrecht.
static func _crown(stem: Array, from: float, wide: float, form: float, az: float) -> void:
	var pts: Array = stem[0]
	var rads: Array = stem[1]
	var segs := pts.size() - 1
	var long := 0.0
	for i in segs:
		long += pts[i].distance_to(pts[i + 1])
	var y := from * long
	var turn := _rng.randf() * TAU
	if from > 0.1:   # unter der Krone: tote, abgebrochene Äste
		for i in int(from * long * 5.0):
			var t := _rng.randf_range(0.3, 1.1) * from
			var a := _rng.randf() * TAU
			var idx := int(t * segs)
			var d := Vector3(cos(a), _rng.randf_range(-0.35, 0.2), sin(a)).normalized()
			var mark := _v.size()
			_dead_limb(pts[idx], d, _rng.randf_range(0.3, 1.5) + rads[idx], 0.045)
			_chop(mark, pts[idx], d, rads[idx], 0.045)
	while y < long * 0.985:
		var t := y / long
		var u := (t - from) / (1.0 - from)   # 0 = Kronenansatz, 1 = Wipfel
		var idx := clampi(int(t * segs), 1, segs - 1)
		var reach := wide * pow(1.0 - u, form) * smoothstep(-0.12, 0.1, u)
		reach = minf(reach, (1.0 - u) * long * (0.9 if _k.has("tops") else 0.24)) + 0.1
		var ring := clampi(roundi(lerpf(4.0, 7.0, reach / 3.0)), 4, 7)
		turn += 1.1
		reach *= _rng.randf_range(0.78, 1.1)
		for i in ring:
			var a := turn + TAU * (i + _rng.randf_range(-0.3, 0.3)) / ring
			var l := reach * _rng.randf_range(0.68, 1.12)
			var mark := _v.size()
			var gone := _rng.randf() < float(_k["gaps"])
			var side := 0.5 + 0.5 * cos(a - az)   # 1 = Wetterseite
			var p: Vector3 = pts[idx].lerp(pts[idx + 1], _rng.randf())
			var rise := lerpf(_k["low"], _k["high"], u * u) + _rng.randf_range(-0.12, 0.12)
			if gone or side > 1.0 - float(_k["dead"]):
				_dead_limb(p, Vector3(cos(a), rise * 0.6, sin(a)).normalized(), l * _rng.randf_range(0.35, 0.9), minf(rads[idx] * 0.5, 0.075))
			else:
				_bough(p, a, l, rise, 1.0 - u)
			_chop(mark, p, Vector3(cos(a), rise * 0.6, sin(a)).normalized(), rads[idx], minf(rads[idx] * 0.4, 0.05))
		y += float(_k["rows"]) * lerpf(1.0, 0.55, u) * _rng.randf_range(0.8, 1.2)
	var top := _v.size()
	_twig(pts[-3], (pts[-1] - pts[-3]).normalized(), 0.75, 0.0, 0.0)
	if _stripped:
		_drop(top)


## Lebender Ast: hängt durch und hebt die Spitze; Zweige als Fächer zu beiden Seiten, daran der Behang.
static func _bough(p: Vector3, az: float, length: float, rise: float, heavy: float) -> void:
	var segs := 12
	var pts := [p]
	var rads := []
	var d := Vector3.ZERO
	var bend := _rng.randf_range(-0.35, 0.35)
	var sag: float = _k["sag"] * heavy
	var dirs := []
	for i in segs:
		var t := (i + 0.5) / segs
		var a := az + bend * t + _rng.randf_range(-0.05, 0.05)
		d = Vector3(cos(a), rise - sag * sin(t * 2.6) + 0.55 * t * t * t, sin(a)).normalized()
		dirs.append(d)
		pts.append(pts[-1] + d * length / segs)
	for i in segs + 1:
		rads.append(lerpf(0.018 + length * 0.017, 0.008, pow(float(i) / segs, 0.7)))
	_tube(pts, rads, 6)
	var dry := clampf(float(_k["dry"]) * _rng.randf_range(0.0, 2.4), 0.0, 1.0)
	var n := maxi(int(length / 0.125), 4)
	for i in n:
		var t := lerpf(0.1, 0.97, (i + _rng.randf() * 0.7) / n)
		var idx := mini(int(t * segs), segs - 1)
		var out: Vector3 = dirs[idx]
		var side := out.cross(Vector3.UP).normalized() * (1.0 if i % 2 == 0 else -1.0)
		var l := (0.16 + length * 0.36 * pow(1.0 - t, 0.75) * smoothstep(-0.15, 0.3, t)) * _rng.randf_range(0.75, 1.2)
		var at: Vector3 = pts[idx].lerp(pts[idx + 1], t * segs - idx)
		_twig(at, (out * 0.75 + side * 0.85 + Vector3.UP * _rng.randf_range(-0.12, 0.1)).normalized(), l, sag * 0.55, dry)
	_twig(pts[-4], dirs[-1], length * 0.18 + 0.16, 0.0, dry)
	if _rng.randf() < float(_k["lichen"]) * 0.7:
		for i in _rng.randi_range(2, 5):
			_beard(pts[_rng.randi_range(3, segs - 1)], _rng.randf_range(0.25, 0.9))


## Zweig mit Nadeln ringsum, dazu hängende Zweiglein (Behang).
static func _twig(p: Vector3, d: Vector3, length: float, sag: float, dry: float) -> void:
	var segs := maxi(int(length / 0.13), 2)
	var pts := [p]
	var rads := [0.011]
	for i in segs:
		d = (d + Vector3.DOWN * sag * 0.3 + _rand3(_rng) * 0.07).normalized()
		pts.append(pts[-1] + d * length / segs)
		rads.append(lerpf(0.011, 0.005, float(i + 1) / segs))
	_tube(pts, rads, 3)
	var rnd := _leaf.randf()
	_needles(pts, 105.0, _k["size"], rnd, dry)
	var hang: float = _k["hang"]
	if hang > 0.0:
		for i in range(0, segs + 1):
			var l := hang * _rng.randf_range(0.25, 1.0) * clampf(length / 0.6, 0.3, 1.0) * clampf(sag * 3.0, 0.25, 1.0)
			var q: Vector3 = pts[i]
			var h := (Vector3.DOWN + d * 0.45 + _rand3(_rng) * 0.25).normalized()
			_needles([q, q + h * l * 0.5, q + (h + Vector3.DOWN * 0.4).normalized() * l], 85.0, float(_k["size"]) * 0.8, rnd + _leaf.randf_range(-0.15, 0.15), dry)


## Nadeln entlang einer Linie. Die Normale folgt dem Zweig statt der einzelnen Nadel: das Licht liegt in Flächen.
static func _needles(pts: Array, per_m: float, size: float, rnd: float, dry: float) -> void:
	if _bare:
		return
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d := (b - a).normalized()
		var side := d.cross(Vector3(0.31, 0.87, 0.38)).normalized()
		var up := side.cross(d)
		var last := i == pts.size() - 2
		for j in ceili(a.distance_to(b) * per_m):
			var w := _leaf.randf() * TAU
			var o := side * cos(w) + up * sin(w)
			var u := _leaf.randf()
			var tip := u * u if last else 0.0
			var dir := (d * (_leaf.randf_range(0.45, 0.95) + tip * 1.6) + o * 0.75).normalized()
			var base := a.lerp(b, u)
			var l := size * _leaf.randf_range(0.6, 1.15) * (1.0 - tip * 0.45)
			var flat := dir.cross(_rand3(_leaf)).normalized() * size * 0.075
			var nrm := (o * 0.55 + Vector3(base.x, 0, base.z).normalized() * 0.45 + Vector3.UP * 0.5).normalized()
			_put(base - flat, nrm, Color(0.0, 1, 0, 1), Vector2(rnd, 1), Vector2(dry, 0))
			_put(base + flat, nrm, Color(0.0, 1, 0, 1), Vector2(rnd, 1), Vector2(dry, 0))
			_put(base + dir * l, nrm, Color(1.0, 1, 0, 1), Vector2(rnd, 1), Vector2(dry, 0))


## Toter Ast: krumm, grau, mit Bruchstelle, wenigen Zinken und Flechten.
static func _dead_limb(p: Vector3, d: Vector3, length: float, r: float, depth := 0) -> void:
	var segs := 9
	var pts := [p]
	var rads := [r]
	for i in segs:
		d = (d + _rand3(_rng) * 0.24 + Vector3.DOWN * 0.03).normalized()
		pts.append(pts[-1] + d * length / segs)
		pts[-1].y = maxf(pts[-1].y, 0.1)
		rads.append(lerpf(r, 0.009, pow(float(i + 1) / segs, 0.8)))
	_tube(pts, rads, 6)
	if depth < 2 and length > 0.35:
		for i in [5, 3][depth]:
			var idx := _rng.randi_range(2, segs - 1)
			_dead_limb(pts[idx], (d + _rand3(_rng) * 0.95).normalized(), length * _rng.randf_range(0.22, 0.5), rads[idx] * 0.7, depth + 1)
	if _rng.randf() < float(_k["lichen"]):
		for i in _rng.randi_range(2, 6 - depth * 2):
			_beard(pts[_rng.randi_range(2, segs)], _rng.randf_range(0.25, 1.0) * (1.0 - depth * 0.25))


## Entastet: Der Ast hat nur mitgewürfelt (alles andere bleibt gleich), übrig ist ein kurzer Stummel.
static func _chop(mark: int, p: Vector3, d: Vector3, trunk_r: float, r: float) -> void:
	if not _stripped:
		return
	_drop(mark)
	var end := p + d * (trunk_r + 0.05)
	var dice := _rng.state
	_tube([p, end], [r * 1.2, r * 1.1], 8)
	_splinters(end, d, r * 1.1, 6, 0.03)
	_rng.state = dice


static func _drop(mark: int) -> void:
	_v.resize(mark)
	_n.resize(mark)
	_c.resize(mark)
	_uv.resize(mark)
	_uv2.resize(mark)


## Krummkiefer: wenige knorrige Äste, jeder trägt flache, dichte Nadelpolster in Etagen.
static func _pads(az: float) -> void:
	var pts: Array = trunk[0]
	var rads: Array = trunk[1]
	var segs := pts.size() - 1
	for i in 9:
		var t := lerpf(_k["from"], 0.99, i / 8.0)
		var idx := int(t * segs)
		var a := az + PI + i * 2.5 + _rng.randf_range(-0.3, 0.3)
		var l := lerpf(_k["wide"], 0.7, pow(t, 1.4)) * _rng.randf_range(0.8, 1.15)
		var d := Vector3(cos(a), 0.35, sin(a)).normalized()
		var mark := _v.size()
		var out := d
		var arm := [pts[idx]]
		var ar := []
		for j in 14:
			d = (d + _rand3(_rng) * 0.3 + Vector3.UP * (0.06 if j > 6 else -0.05)).normalized()
			arm.append(arm[-1] + d * l / 14.0)
		for j in 15:
			ar.append(lerpf(minf(rads[idx] * 0.62, 0.17), 0.04, pow(j / 14.0, 0.8)))
		_tube(arm, ar, 10)
		for j in [8, 11, 14]:
			for s in 9:
				var b := s * TAU / 9.0 + _rng.randf_range(-0.4, 0.4)
				_bough(arm[j], b, _rng.randf_range(0.45, 0.8), _rng.randf_range(0.05, 0.4), 0.0)
		_chop(mark, pts[idx], out, rads[idx], ar[0])
	var stub := _v.size()
	var low := int(segs * 0.3)
	var to := Vector3(cos(az), 0.4, sin(az)).normalized()
	_dead_limb(pts[low], to, 2.0, 0.08)
	_chop(stub, pts[low], to, rads[low], 0.08)


## Bartflechte: ausgefranster Schleier aus dünnen Fäden, hängt senkrecht.
static func _beard(p: Vector3, l: float) -> void:
	l = minf(l, p.y - 0.3)
	if l < 0.15:
		return
	for i in 9:
		var q := p + Vector3(_rng.randf_range(-0.1, 0.1), 0.0, _rng.randf_range(-0.1, 0.1))
		var tip := q + Vector3(_rng.randf_range(-0.05, 0.05), -l * _rng.randf_range(0.35, 1.0), _rng.randf_range(-0.05, 0.05))
		var w := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized() * 0.02
		for v in [q - w, q + w, tip]:
			_put(v, (w * 12.0 + Vector3(0.4, 0.3, 0.4)).normalized(), Color(0.35 if v == tip else 0.9, 1, 1, 1), Vector2(0.5, 1), Vector2.ZERO)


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
				_put(v, (o + d * 0.4).normalized(), Color(0, 1, 1, 0), Vector2(float(i) / n, (v - p).dot(d)), Vector2(3, 0))


static func _tube(pts: Array, rads: Array, sides: int, foot := false) -> void:
	var plates := maxf(3.0, roundf(TAU * float(rads[rads.size() / 4]) / 0.1))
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
			var knob := 0.0
			if foot:   # Drehwuchs: die Wülste laufen schräg um den Stamm, unten kräftiger
				knob = (0.09 * sin(a * 4.0 + ph + from * 0.7) + 0.06 * sin(a * 7.0 - ph + from * 1.1)) * (1.0 + 0.9 * exp(-i * 0.12))
			ring.append([pts[i] + o * float(rads[i]) * (1.0 + knob), o, Vector2(float(s) / sides, from)])
		rings.append(ring)
	for i in pts.size() - 1:
		for s in sides:
			for v in [rings[i][s], rings[i + 1][s], rings[i][s + 1], rings[i][s + 1], rings[i + 1][s], rings[i + 1][s + 1]]:
				_put(v[0], v[1], Color(0, 1, 0, 0), v[2], Vector2(plates, 0))


static func _put(p: Vector3, n: Vector3, c: Color, uv: Vector2, uv2: Vector2) -> void:
	_v.append(p)
	_n.append(n)
	_c.append(c)
	_uv.append(uv)
	_uv2.append(uv2)


## Himmelslicht: Nadeln in ein Raster zählen, aus jeder Zelle in elf Richtungen nach oben schauen, das Ergebnis weich
## auf die Eckpunkte legen (COLOR.g = Licht ringsum, UV.y = freier Himmel genau darüber: dort liegt Asche).
static func _shade() -> void:
	var box := AABB(_v[0], Vector3.ZERO)
	for p in _v:
		box = box.expand(p)
	box = box.grow(VOX * 2.0)
	var nx := ceili(box.size.x / VOX) + 1
	var ny := ceili(box.size.y / VOX) + 1
	var nz := ceili(box.size.z / VOX) + 1
	var den := PackedFloat32Array()
	den.resize(nx * ny * nz)
	for i in range(0, _v.size(), 3):
		if _c[i].a > 0.5 and _c[i].b < 0.5:
			var g := Vector3i((_v[i] - box.position) / VOX)
			den[g.x + nx * (g.y + ny * g.z)] += 1.0
	var dirs := [Vector3.UP]
	for i in 6:
		dirs.append(Vector3(cos(i * TAU / 6), 1.0, sin(i * TAU / 6)).normalized())
	for i in 4:
		dirs.append(Vector3(cos(i * TAU / 4 + 0.4), 0.25, sin(i * TAU / 4 + 0.4)).normalized())
	var lit := PackedFloat32Array()
	var sky := PackedFloat32Array()
	lit.resize(den.size())
	sky.resize(den.size())
	lit.fill(1.0)
	sky.fill(1.0)
	for z in nz:
		for y in ny:
			for x in nx:
				var id := x + nx * (y + ny * z)
				if den[id] == 0.0 and den[maxi(id - 1, 0)] == 0.0 and den[mini(id + 1, den.size() - 1)] == 0.0 and den[maxi(id - nx, 0)] == 0.0 \
						and den[maxi(id - nx * ny, 0)] == 0.0 and den[mini(id + nx * ny, den.size() - 1)] == 0.0 and den[mini(id + nx, den.size() - 1)] == 0.0:
					continue
				var sum := 0.0
				for k in dirs.size():
					var acc := den[id] * 0.35
					for s in range(1, 9):
						var q: Vector3 = Vector3(x, y, z) + dirs[k] * s * 1.25
						var gx := roundi(q.x)
						var gy := roundi(q.y)
						var gz := roundi(q.z)
						if gx < 0 or gy < 0 or gz < 0 or gx >= nx or gy >= ny or gz >= nz:
							break
						acc += den[gx + nx * (gy + ny * gz)]
					var see := exp(-acc * 0.014)
					sum += see
					if k == 0:
						sky[id] = see
				lit[id] = sum / dirs.size()
	for i in range(0, _v.size(), 3):   # je Dreieck einmal, weich zwischen den Zellen
		var f := (_v[i] + _v[i + 2]) * 0.5 - box.position
		f = f / VOX - Vector3(0.5, 0.5, 0.5)
		var g := Vector3i(f.floor())
		var e := f - Vector3(g)
		var a := 0.0
		var b := 0.0
		for q in 8:
			var o := Vector3i(q & 1, (q >> 1) & 1, q >> 2)
			var w := (e.x if o.x else 1.0 - e.x) * (e.y if o.y else 1.0 - e.y) * (e.z if o.z else 1.0 - e.z)
			var id := g.x + o.x + nx * (g.y + o.y + ny * (g.z + o.z))
			a += lit[id] * w
			b += sky[id] * w
		for j in 3:
			_c[i + j].g = a
			if _c[i].a > 0.5:
				_uv[i + j].y = b


static func _rand3(r: RandomNumberGenerator) -> Vector3:
	return Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1))
