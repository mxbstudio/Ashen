extends "res://tools/look/grundform.gd"
## Baukasten der Aschewelt für aschenbau.gd: Holz, Hausrat und Gotik (24.12., Max: „düster, Gothic / Diablo Style“).
## Vertexfarbe A: 1 = Fenster (glüht, wenn jemand da ist), 0,2–0,9 = glüht immer.
const HELL := Color(0.150, 0.112, 0.080, 0.0)
const SCHNITT := Color(0.330, 0.245, 0.150, 0.0)
const BEIN := Color(0.270, 0.240, 0.190, 0.0)
const EISEN := Color(0.100, 0.103, 0.108, 0.0)
const KLINGE := Color(0.260, 0.262, 0.268, 0.0)
const ROT := Color(0.220, 0.028, 0.022, 0.0)
const LEINEN := Color(0.300, 0.275, 0.235, 0.0)
const STROH := Color(0.260, 0.208, 0.132, 0.0)
const BROT := Color(0.340, 0.230, 0.142, 0.0)
const LEDER := Color(0.135, 0.092, 0.070, 0.0)
const LICHT := Color(1.0, 0.36, 0.07, 1.0)
const PILZ := Color(0.05, 0.90, 0.72, 0.6)
const KRAUT := Color(0.06, 0.62, 0.24, 0.45)
const UP := Vector3.UP
const X_AUF := Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1))     # Drehkörper liegt entlang x
const Z_AUF := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))     # Drehkörper zeigt nach +z
const R90 := Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0))   # schaut nach +x
const QUADER := Color(0.098, 0.096, 0.100, 0.0)     # Bruchstein
const WERK := Color(0.158, 0.152, 0.148, 0.0)       # behauener Stein
const GLAS := Color(0.05, 0.80, 0.30, 0.85)         # grünes Kirchenglas
const PUTZ := Color(0.150, 0.132, 0.112, 0.0)


# --- Bausteine ---------------------------------------------------------------------------------------------
func v(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
func rnd(a: float, b: float) -> float: return r.randf_range(a, b)
func dreh(x: float, y: float, z: float) -> Basis: return Basis.from_euler(Vector3(x, y, z))

func flaeche(a: Vector3, b: Vector3, c: Vector3, d: Vector3, farbe: Color, aussen: Vector3) -> void:
	if (c - a).cross(b - a).dot(aussen) < 0.0: quad(a, d, c, b, farbe)
	else: quad(a, b, c, d, farbe)

func kiste(p: Vector3, s: Vector3, c: Color, b := Basis(), spitz := 1.0) -> void:
	box(Transform3D(b, p), s, c, spitz)

## Drehkörper: prof = [Halbmesser, Höhe] von unten nach oben; b dreht ihn (X_AUF, Z_AUF).
func rund(o: Vector3, prof: Array, seg: int, c: Color, j := 0.25, b := Basis()) -> void:
	for i in prof.size() - 1:
		var p: Vector2 = prof[i]; var q: Vector2 = prof[i + 1]
		for k in seg:
			var a0 := k * TAU / seg; var a1 := (k + 1) * TAU / seg
			var d0 := v(cos(a0), 0, sin(a0)); var d1 := v(cos(a1), 0, sin(a1))
			var n := (d0 + d1) * (q.y - p.y) + UP * 2.0 * (p.x - q.x)
			flaeche(o + b * (d0 * p.x + UP * p.y), o + b * (d1 * p.x + UP * p.y), o + b * (d1 * q.x + UP * q.y), o + b * (d0 * q.x + UP * q.y), col(c, j), b * n)

func scheibe(o: Vector3, rad: float, seg: int, c: Color, b := Basis()) -> void:
	rund(o, [Vector2(rad, 0), Vector2(0.0, 0.001)], seg, c, 0.08, b)

## Schindeln auf einem Drehkörper (prof von der Traufe zur Spitze).
func schindeln(o: Vector3, prof: Array, c: Color, reihe := 0.26, breite := 0.30, b := Basis()) -> void:
	for i in prof.size() - 1:
		var p: Vector2 = prof[i]; var q: Vector2 = prof[i + 1]
		var n := maxi(1, roundi(p.distance_to(q) / reihe)); var l := p.distance_to(q) / n
		var auf := (q - p).normalized()
		for k in n:
			var m := p.lerp(q, (k + 0.35) / n)
			var z := maxi(5, roundi(TAU * m.x / breite)); var a0 := r.randf()
			for s in z:
				var a := a0 + s * TAU / z
				var rad := v(cos(a), 0, sin(a)); var hoch := rad * auf.x + UP * auf.y; var tang := v(-sin(a), 0, cos(a))
				var bs := Basis(tang, hoch, tang.cross(hoch)) * dreh(0, 0, rnd(-0.06, 0.06))
				box(Transform3D(b * bs, o + b * (rad * m.x + UP * m.y + bs.z * bs.z.dot(rad) * 0.03)), v(TAU * m.x / z * 0.96, l * rnd(1.15, 1.4), 0.07), col(c, 0.45))

## Weiche Ascheschicht auf einem Drehkörper, oben dick, unten in Flecken.
func aschehaube(o: Vector3, prof: Array, dick := 0.12, ab := 0.35, b := Basis()) -> void:
	var no := FastNoiseLite.new(); no.seed = r.randi(); no.frequency = 0.7; no.fractal_octaves = 3
	var lang := [0.0]
	for i in prof.size() - 1: lang.append(lang[i] + (prof[i] as Vector2).distance_to(prof[i + 1]))
	var nt := 14; var ns := 30
	var P := func(i: int, k: int) -> Vector3:
		var t := float(i) / nt; var s: float = t * lang[-1]; var j := 0
		while j < prof.size() - 2 and lang[j + 1] < s: j += 1
		var p: Vector2 = prof[j]; var q: Vector2 = prof[j + 1]
		var m := p.lerp(q, clampf((s - lang[j]) / maxf(lang[j + 1] - lang[j], 0.001), 0.0, 1.0))
		var a := (k % ns) * TAU / ns; var rad := v(cos(a), 0, sin(a)); var e := (q - p).normalized()
		var nn := (rad * e.y - UP * e.x).normalized()
		var kk := no.get_noise_3dv(o + rad * m.x + UP * m.y) * 1.5
		var th := smoothstep(ab - 0.25, ab + 0.45, t + kk * 0.45) * dick * smoothstep(0.0, 0.08, t)
		return o + b * (rad * m.x + UP * m.y + nn * (th * 1.4 - 0.05 + 0.03 * smoothstep(0.0, 0.3, th / dick)) + nn * 0.05 * smoothstep(0.02, 0.4, th / dick))
	for i in nt:
		for k in ns: quad(P.call(i, k), P.call(i, k + 1), P.call(i + 1, k + 1), P.call(i + 1, k), Color(0.6, 0.6, 1.0, 0.0))

func dachrund(o: Vector3, prof: Array, c := DACH, dick := 0.12, ab := 0.4, b := Basis()) -> void:
	rund(o, prof.map(func(p): return Vector2(maxf(p.x - 0.05, 0.0), p.y - 0.04)), 16, HOLZ, 0.1, b)
	schindeln(o, prof, c, 0.26, 0.3, b)
	aschehaube(o, prof, dick, ab, b)

## Rohr durch Punkte (Hörner, Äste, Rippen, krumme Pfosten). rad = Halbmesser an Anfang und Ende.
func rohr(pts: Array, r0: float, r1: float, c: Color, seg := 6, j := 0.2, knorrig := 0.0) -> void:
	var n := pts.size(); var ringe := []
	for i in n:
		var t: Vector3 = ((pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var u := t.cross(Vector3.RIGHT if absf(t.x) < 0.8 else Vector3.UP).normalized(); var w := t.cross(u)
		var ra := lerpf(r0, r1, float(i) / (n - 1)) * (1.0 + rnd(-knorrig, knorrig)); var ring := []
		for k in seg: ring.append((pts[i] as Vector3) + (u * cos(k * TAU / seg) + w * sin(k * TAU / seg)) * ra)
		ringe.append(ring)
	for i in n - 1:
		for k in seg:
			var q: int = (k + 1) % seg
			var m: Vector3 = (ringe[i][k] + ringe[i + 1][q]) * 0.5 - ((pts[i] as Vector3) + (pts[i + 1] as Vector3)) * 0.5
			flaeche(ringe[i][k], ringe[i][q], ringe[i + 1][q], ringe[i + 1][k], col(c, j), m)

## Bogen von a nach b, in der Mitte um h ausgelenkt.
func bogen(a: Vector3, b: Vector3, h: Vector3, n := 7) -> Array:
	var out := []
	for i in n + 1:
		var t := float(i) / n; out.append(a.lerp(b, t) + h * 4.0 * t * (1.0 - t))
	return out

func krumm(a: Vector3, b: Vector3, ra: float, c := HOLZ, e := 0.08) -> void:   # krummer Pfosten
	rohr(bogen(a, b, v(rnd(-e, e), 0, rnd(-e, e)), 3), ra, ra * 0.85, c, 6, 0.25, 0.08)

func stamm(a: Vector3, b: Vector3, ra: float, c := HOLZ) -> void:   # Stamm mit hellen Schnittflächen
	rohr([a, b], ra, ra * 0.94, c, 8, 0.3)
	var t := (b - a).normalized()
	for e in [[a, -t], [b, t]]:
		var u: Vector3 = e[1]; var q := u.cross(Vector3.RIGHT if absf(u.x) < 0.8 else UP).normalized()
		scheibe(e[0], ra * 0.96, 8, SCHNITT, Basis(q, u, q.cross(u)))
		scheibe((e[0] as Vector3) + u * 0.004, ra * 0.45, 8, SCHNITT * 0.72, Basis(q, u, q.cross(u)))

func stapel(o: Vector3, breit: int, lang: float, ra := 0.17, quer := false) -> void:   # Holzstoß, Stirnseiten nach vorn (quer: nach +x)
	for y in breit:
		for x in breit - y:
			var p := v((x + y * 0.5 - (breit - 1) * 0.5) * ra * 2.02, ra + y * ra * 1.75, rnd(-0.08, 0.08))
			var e := v(0, 0, lang * 0.5)
			var b := Basis(UP, PI / 2) if quer else Basis()
			stamm(o + b * (p - e), o + b * (p + e), ra * rnd(0.88, 1.05))

func fass(o: Vector3, ra: float, h: float, b := Basis(), c := HELL) -> void:
	rund(o, [Vector2(ra * 0.8, 0), Vector2(ra * 0.95, h * 0.25), Vector2(ra, h * 0.5), Vector2(ra * 0.95, h * 0.75), Vector2(ra * 0.8, h)], 14, c * 0.8, 0.35, b)
	for y in [0.14, 0.34, 0.66, 0.86]:
		var rr: float = ra * (1.02 - 0.75 * (y - 0.5) * (y - 0.5) * 1.05); var hb := 0.035 * (1.0 + ra)
		rund(o + b * (UP * h * y), [Vector2(rr, -hb), Vector2(rr + 0.025, -hb), Vector2(rr + 0.025, hb), Vector2(rr, hb)], 14, EISEN, 0.1, b)
	scheibe(o + b * (UP * (h - 0.05)), ra * 0.8, 12, c * 0.65, b)

func holzkiste(o: Vector3, s: float, w := 0.0, c := HELL) -> void:
	var b := dreh(0, w, 0)
	kiste(o + UP * s * 0.5, v(s, s, s) * 0.94, c * 0.55, b)
	for k in 3:
		for y in [0.17, 0.5, 0.83]: if k < 2: kiste(o + UP * s * y, v(s * (1.0 if k == 0 else 0.9), s * 0.27, s * (0.9 if k == 0 else 1.0)), col(c), b)
	for x in [-1, 1]:
		for z in [-1, 1]: kiste(o + UP * s * 0.5 + b * v(x * s * 0.47, 0, z * s * 0.47), v(s * 0.13, s * 1.03, s * 0.13), col(c * 0.7), b)

func sack(o: Vector3, s: float, c := LEINEN * 0.6) -> void:
	rund(o, [Vector2(s * 0.42, 0), Vector2(s * 0.55, s * 0.25), Vector2(s * 0.5, s * 0.65), Vector2(s * 0.2, s * 0.92), Vector2(s * 0.12, s * 0.98), Vector2(s * 0.24, s * 1.15)], 9, c, 0.15, dreh(rnd(-0.1, 0.1), 0, rnd(-0.1, 0.1)))

func rad(o: Vector3, ra: float, dick: float, zaehne: int, b: Basis, c := HOLZ) -> void:   # Zahnrad/Wagenrad, Achse = y von b
	rund(o, [Vector2(ra * 0.78, -dick), Vector2(ra, -dick), Vector2(ra, dick), Vector2(ra * 0.78, dick), Vector2(ra * 0.78, -dick)], 20, c, 0.25, b)
	for i in 3: kiste(o, v(ra * 1.65, dick * 1.4, ra * 0.13), col(c), b * dreh(0, i * PI / 3.0, 0))
	rund(o, [Vector2(ra * 0.2, -dick * 1.6), Vector2(ra * 0.2, dick * 1.6), Vector2(0, dick * 1.7)], 8, EISEN, 0.1, b)
	for i in zaehne:
		var q := b * dreh(0, i * TAU / zaehne, 0)
		kiste(o + q * v(ra * 1.08, 0, 0), v(ra * 0.2, dick * 1.8, ra * 2.4 / zaehne), col(c * 1.2), q)

func zaun(a: Vector3, b: Vector3) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 0.75)); var w := atan2(-(b - a).z, (b - a).x)
	for i in n + 1: krumm(a.lerp(b, float(i) / n), a.lerp(b, float(i) / n) + v(rnd(-.06, .06), rnd(0.6, 0.85), rnd(-.06, .06)), 0.065, HOLZ, 0.03)
	for i in n:
		for y in [0.28, 0.52]:
			var p: Vector3 = a.lerp(b, float(i) / n) + UP * (y + rnd(-.05, .05)); var q: Vector3 = a.lerp(b, float(i + 1) / n) + UP * (y + rnd(-.05, .05))
			kiste((p + q) * 0.5, v(p.distance_to(q) + 0.12, 0.09, 0.05), col(HELL * 0.7), Basis(UP, w) * dreh(0, 0, asin(clampf((q.y - p.y) / p.distance_to(q), -1, 1))))

func laterne(p: Vector3, s := 1.0, licht := 2.6) -> void:   # hängt mit dem Ring bei p
	rund(p + UP * -0.62 * s, [Vector2(0.13, 0) * s, Vector2(0.13, 0.05) * s, Vector2(0.09, 0.06) * s, Vector2(0.10, 0.34) * s, Vector2(0.17, 0.35) * s, Vector2(0.05, 0.50) * s, Vector2(0.02, 0.62) * s], 6, EISEN, 0.1)
	rund(p + UP * -0.56 * s, [Vector2(0.115, 0) * s, Vector2(0.125, 0.14) * s, Vector2(0.115, 0.28) * s], 6, Color(1.0, 0.5, 0.14, 1.0), 0.0)
	meta.get_or_add("lichter", []).append([v(p.x, 0, p.z), licht])

func zeichen(art: String, p: Vector3, s := 1.0) -> void: meta.get_or_add("zeichen", []).append([art, p, s])
func licht(x: float, z: float, ra := 2.6) -> void: meta.get_or_add("lichter", []).append([v(x, 0, z), ra])
func arbeit(x: float, z: float, bx: float, bz: float) -> void: meta["arbeit"] = [v(x, 0, z), v(bx, 0, bz)]

func tuer(p: Vector3, w: float, h: float, b := Basis()) -> void:   # Bohlentür mit Eisen, Spalt glüht
	kiste(p + b * v(0, h * 0.5, -0.02), v(w * 1.08, h * 1.04, 0.05), LICHT, b)
	for i in 4: kiste(p + b * v((i - 1.5) * w * 0.25, h * 0.5, 0.04), v(w * 0.235, h, 0.08), col(HOLZ * 1.5, 0.4), b)
	for y in [0.25, 0.75]: kiste(p + b * v(0, h * y, 0.09), v(w * 0.9, 0.07, 0.03), EISEN, b)
	for s in [-1, 1]: kiste(p + b * v(s * w * 0.6, h * 0.52, 0.04), v(0.16, h * 1.1, 0.2), col(HOLZ), b * dreh(0, 0, s * 0.03))
	kiste(p + b * v(0, h * 1.08, 0.05), v(w * 1.5, 0.18, 0.24), col(HOLZ), b * dreh(0, 0, rnd(-0.05, 0.05)))

func glutbett(o: Vector3, ra: float, n := 26) -> void:
	scheibe(o + UP * 0.02, ra, 12, Color(1.0, 0.22, 0.03, 0.5))
	for i in n:
		var a := rnd(0, TAU); var q := ra * sqrt(r.randf())
		kiste(o + v(cos(a) * q, 0.05, sin(a) * q), Vector3.ONE * rnd(0.1, 0.24), Color(1.0, 0.25, 0.04, rnd(0.25, 0.9)) if r.randf() < 0.6 else col(HOLZ), dreh(rnd(0, 3), rnd(0, 3), 0))

func steinring(o: Vector3, ra: float, h: float, n: int, dicke := 0.2) -> void:
	for i in n: hexp(o + v(cos(i * TAU / n) * ra, 0, sin(i * TAU / n) * ra), dicke * rnd(0.85, 1.15), h * rnd(0.75, 1.2), col(STEIN))

func kerze(p: Vector3, h: float) -> void:
	rund(p, [Vector2(0.055, 0), Vector2(0.05, h), Vector2(0, h + 0.01)], 6, BEIN * 0.9, 0.1)
	rund(p + UP * h, [Vector2(0.0, 0), Vector2(0.035, 0.05), Vector2(0.0, 0.16)], 5, Color(1.0, 0.36, 0.07, 0.9), 0.0)

func tisch(o: Vector3, l: float, sitze := true) -> void:   # langer Tisch entlang x mit zwei Bänken
	kiste(o + UP * 0.62, v(l, 0.09, 0.62), col(HELL)); kiste(o + v(0, 0.34, 0.62), v(l, 0.07, 0.26), col(HELL * 0.8)); kiste(o + v(0, 0.34, -0.62), v(l, 0.07, 0.26), col(HELL * 0.8))
	for s in [-1, 1]:
		kiste(o + v(s * l * 0.4, 0.3, 0), v(0.12, 0.6, 0.5), col(HOLZ)); for z in [-0.62, 0.62]: kiste(o + v(s * l * 0.4, 0.16, z), v(0.1, 0.32, 0.2), col(HOLZ))
	for i in 3: rund(o + v(rnd(-0.4, 0.4) * l, 0.66, rnd(-0.2, 0.2)), [Vector2(0.07, 0), Vector2(0.08, 0.17), Vector2(0.03, 0.15)], 7, EISEN if i else BROT, 0.2)
	if sitze:
		for s in [-1, 1]:
			for z in [-0.62, 0.62]: meta.get_or_add("sitze", []).append([o + v(s * l * 0.25, 0, z), o + v(s * l * 0.25, 0, 0)])

func pultdach(o: Vector3, w: float, d: float, h0: float, h1: float) -> void:   # Unterstand, vorn h0, hinten h1
	for x in [-1, 1]:
		krumm(o + v(x * w * 0.45, 0, d * 0.42), o + v(x * w * 0.45, h0, d * 0.42), 0.09); krumm(o + v(x * w * 0.45, 0, -d * 0.42), o + v(x * w * 0.45, h1, -d * 0.42), 0.09)
	var nei := atan2(h1 - h0, d); var l := Vector2(d + 0.4, h1 - h0).length(); var nz := int(l / 0.26)
	kiste(o + UP * ((h0 + h1) * 0.5 + 0.02), v(w + 0.15, 0.05, l), HOLZ, dreh(nei, 0, 0))
	for i in nz:
		var x := -w * 0.5 - 0.12
		while x < w * 0.5 + 0.1:
			var b := rnd(0.2, 0.36); var t := (i + 0.5) / nz - 0.5
			kiste(o + v(x + b * 0.5, (h0 + h1) * 0.5 + 0.1 - t * (h1 - h0 + 0.05), t * l * cos(nei)), v(b - 0.012, 0.05, l / nz * 1.25), col(DACH, 0.45), dreh(nei + 0.08, 0, rnd(-0.04, 0.04)))
			x += b
	var no := FastNoiseLite.new(); no.seed = r.randi(); no.frequency = 0.8
	var P := func(i: int, k: int) -> Vector3:
		var a := i / 14.0 - 0.5; var t := k / 10.0 - 0.5; var kk := no.get_noise_2d(a * w * 1.3, t * l * 1.3)
		var rand := smoothstep(0.0, 0.12, 0.5 - maxf(absf(a), absf(t)))
		return o + v(a * (w + 0.3), (h0 + h1) * 0.5 + 0.11 - t * (h1 - h0 + 0.05) + smoothstep(-0.25, 0.4, kk) * 0.17 * rand - 0.02, t * l * cos(nei))
	for i in 14:
		for k in 10: quad(P.call(i, k), P.call(i + 1, k), P.call(i + 1, k + 1), P.call(i, k + 1), Color(0.6, 0.6, 1.0, 0.0))

# --- Gotik -------------------------------------------------------------------------------------------------
## Mauerfläche aus Bruchstein: p = Mitte unten, schaut nach b.z. schmal(y) = Breitenfaktor je Höhe (Giebel).
func wand(p: Vector3, w: float, h: float, b := Basis(), c := QUADER, schmal := Callable()) -> void:
	var y := 0.0; var reihe := 0
	while y < h - 0.05:
		var rh := minf(rnd(0.24, 0.31), h - y); var ww: float = w * (schmal.call(y + rh * 0.6) if schmal.is_valid() else 1.0)
		if ww > 0.08: kiste(p + b * v(0, y + rh * 0.5, -0.06), v(ww, rh, 0.1), c * 0.35, b)
		var x := -ww * 0.5
		while x < ww * 0.5 - 0.02:
			var bw := minf(rnd(0.32, 0.62), ww * 0.5 - x)
			if ww * 0.5 - x - bw < 0.14: bw = ww * 0.5 - x
			kiste(p + b * v(x + bw * 0.5, y + rh * 0.5, 0), v(bw - 0.022, rh - 0.022, 0.1 + rnd(0.0, 0.07)), col(c, 0.28), b)
			x += bw
		y += rh; reihe += 1

func eck(p: Vector3, h: float, s := 0.24) -> void:   # Eckquader
	var y := 0.0; var i := 0
	while y < h - 0.1:
		var rh := minf(0.34, h - y); kiste(p + UP * (y + rh * 0.5), v(s * (1.45 if i % 2 else 1.0), rh - 0.02, s * (1.0 if i % 2 else 1.45)), col(WERK, 0.15)); y += rh; i += 1

func mauer(o: Vector3, w: float, d: float, h: float, ecken := true) -> void:
	kiste(o + UP * h * 0.5, v(w - 0.12, h, d - 0.12), QUADER * 0.3)
	for i in 4:
		var b := Basis(UP, i * PI / 2); wand(o + b * v(0, 0, (d if i % 2 == 0 else w) * 0.5), w if i % 2 == 0 else d, h, b)
	kiste(o + UP * 0.15, v(w + 0.3, 0.3, d + 0.3), col(WERK * 0.8, 0.1), Basis(), 0.94)
	kiste(o + UP * (h - 0.04), v(w + 0.24, 0.15, d + 0.24), col(WERK, 0.1))
	if ecken: for x in [-1, 1]: for z in [-1, 1]: eck(o + v(x * w * 0.5, 0.28, z * d * 0.5), h - 0.36)

func dachbreite(y: float, hb: float, hr: float) -> float:   # halbe Breite des Dachs in Höhe y über der Traufe
	var lo := 0.0; var hi := hb
	for i in 12:
		var m := (lo + hi) * 0.5
		if ry(m, hb, hr) > y: lo = m
		else: hi = m
	return lo

## Steinhaus mit steilem Schieferdach, First entlang z.
func haus(o: Vector3, w: float, d: float, h: float, hr: float) -> void:
	asche = -0.12
	mauer(o, w, d, h); var hb := w * 0.5 + 0.32
	var sch := func(y: float) -> float: return minf(dachbreite(y + 0.12, hb, hr) * 2.0 / w, 1.0)
	for s in [0, 1]: wand(o + v(0, h, (0.5 - s) * d), w, hr, Basis(UP, s * PI), QUADER, sch)
	dach(o, d - 0.55, h, hr, hb); firstkamm(o + UP * (h + hr + 0.1), d + 0.3)

func quer(o: Vector3, f: Callable) -> void:   # f baut mit First entlang x
	var alt := at; at = at * Transform3D(Basis(UP, PI / 2), o); f.call(); at = alt

func firstkamm(o: Vector3, l: float) -> void:   # eiserner Kamm auf dem First, Kreuzblumen an den Enden
	kiste(o + UP * 0.02, v(0.05, 0.05, l), EISEN * 0.6)
	var n := int(l / 0.26)
	for i in n: kiste(o + v(0, 0.13 - 0.12 * cos(PI * ((i + 0.5) / n - 0.5)), ((i + 0.5) / n - 0.5) * l), v(0.035, 0.26, 0.035), EISEN * 0.6, Basis(), 0.2)
	spitze(o + v(0, -0.05, l * 0.5), 0.85)

func spitze(p: Vector3, s := 1.0) -> void:   # eiserne Dachspitze
	rohr([p, p + UP * 0.95 * s], 0.05 * s, 0.012, EISEN * 0.7, 5); rund(p + UP * 0.22 * s, [Vector2(0, 0), Vector2(0.09, 0.07), Vector2(0, 0.15)].map(func(q): return q * s), 6, EISEN * 0.8)
	for a in [0.0, PI / 2]: kiste(p + UP * 0.58 * s, v(0.34, 0.05, 0.05) * s, EISEN * 0.7, dreh(0, a, 0))

## Umriss eines Spitzbogens: von unten links über die Spitze nach unten rechts.
func umriss(w: float, h: float) -> Array:
	var out := [Vector2(-w * 0.5, 0)]; var hs := h - 0.866 * w
	for i in 7: var a := i * PI / 18.0; out.append(Vector2(w * 0.5 - w * cos(a), hs + w * sin(a)))
	for i in range(6, -1, -1): out.append(Vector2(-out[i].x, out[i].y))
	return out

func feld(p: Vector3, w: float, h: float, b: Basis, c: Color) -> void:   # Spitzbogenfläche
	var u := umriss(w, h)
	for i in 7: flaeche(p + b * v(u[i].x, u[i].y, 0), p + b * v(-u[i].x, u[i].y, 0), p + b * v(-u[i + 1].x, u[i + 1].y, 0), p + b * v(u[i + 1].x, u[i + 1].y, 0), c, b.z)

func gewaende(p: Vector3, w: float, h: float, b: Basis, dick: float, tief: float, c := WERK) -> void:   # steinerner Rahmen
	var u := umriss(w + dick, h + dick * 0.7)
	for i in u.size() - 1:
		var m := (u[i] as Vector2).lerp(u[i + 1], 0.5); var e: Vector2 = u[i + 1] - u[i]; var n := maxi(1, roundi(e.length() / 0.36))
		for k in n: m = (u[i] as Vector2).lerp(u[i + 1], (k + 0.5) / n); kiste(p + b * v(m.x, m.y, 0), v(e.length() / n + (0.05 if n == 1 else -0.015), dick, tief), col(c, 0.14), b * dreh(0, 0, e.angle()))

func bogenfenster(p: Vector3, w: float, h: float, b := Basis(), c := LICHT) -> void:
	p += b.z * 0.09; feld(p, w, h, b, c); gewaende(p, w, h, b, 0.12, 0.16)
	kiste(p + b * v(0, -0.05, 0.04), v(w + 0.34, 0.1, 0.24), col(WERK, 0.1), b)
	kiste(p + b * v(0, h * 0.42, 0.02), v(0.05, h * 0.84, 0.06), EISEN * 0.6, b); var n := int(h / 0.32)
	for i in range(1, n): kiste(p + b * v(0, h * 0.8 * i / n, 0.02), v(w, 0.035, 0.05), EISEN * 0.6, b)
	if w > 0.5: for s in [-1, 1]: kiste(p + b * v(s * w * 0.2, h - w * 0.62, 0.02), v(0.05, w * 0.55, 0.06), EISEN * 0.6, b * dreh(0, 0, s * 0.62))

func rosette(p: Vector3, ra: float, b := Basis(), c := LICHT) -> void:
	p += b.z * 0.09; scheibe(p, ra, 16, c, b * Z_AUF); var n := 12
	for i in n: var a := i * TAU / n; kiste(p + b * v(cos(a), sin(a), 0) * (ra + 0.06), v(0.14, TAU * ra / n * 1.12, 0.18), col(WERK, 0.14), b * dreh(0, 0, a))
	for i in 4: kiste(p + b * v(0, 0, 0.02), v(ra * 2.0, 0.045, 0.06), col(WERK * 0.6), b * dreh(0, 0, i * PI / 4))
	rund(p, [Vector2(ra * 0.42, 0), Vector2(ra * 0.42, 0.07), Vector2(ra * 0.28, 0.07), Vector2(ra * 0.28, 0)], 12, WERK * 0.7, 0.1, b * Z_AUF)

## Portal: gestufter Spitzbogen; zu = Bohlentür mit Eisenbändern, sonst offen auf c.
func portal(p: Vector3, w: float, h: float, b := Basis(), zu := true, c := LICHT) -> void:
	p += b.z * 0.08; feld(p, w, h, b, c if not zu else Color(1.0, 0.34, 0.06, 1.0))
	gewaende(p + b.z * 0.02, w, h, b, 0.16, 0.2, WERK * 0.75); gewaende(p + b.z * 0.02, w + 0.3, h + 0.24, b, 0.17, 0.36)
	if zu:
		var u := umriss(w, h); var n := 6
		for i in n:
			var x := (i + 0.5) / n * w - w * 0.5; var y := h - 0.866 * w
			for k in 7: if absf(u[k].x) >= absf(x) + 0.02: y = maxf(y, u[k].y)
			kiste(p + b * v(x, y * 0.5, 0.05), v(w / n - (0.04 if i == n / 2 - 1 else 0.01), y, 0.07), col(HOLZ * 1.7, 0.35), b)
		for y in [0.2, 0.62]: for s in [-1, 1]: kiste(p + b * v(s * w * 0.25, h * y, 0.1), v(w * 0.44, 0.07, 0.03), EISEN * 1.2, b)
		for s in [-1, 1]: rund(p + b * v(s * 0.08, h * 0.42, 0.12), [Vector2(0.03, 0), Vector2(0.05, 0.02), Vector2(0.03, 0.04)], 6, EISEN * 1.6, 0.1, b * Z_AUF)
	for i in 2: kiste(p + b * v(0, 0.11 - i * 0.07, 0.24 + i * 0.24), v(w + 0.7 + i * 0.3, 0.14, 0.34), col(WERK * 0.85, 0.12), b)

func strebe(p: Vector3, h: float, b := Basis(), turmchen := false) -> void:   # Strebepfeiler, steht vor der Wand
	var t := 0.62; var y := 0.0
	for k in 2:
		var hh: float = h * [0.52, 0.42][k]
		kiste(p + b * v(0, y + hh * 0.5, t * 0.5), v(0.3, hh, t), QUADER * 0.35, b); var yy := 0.0
		while yy < hh - 0.05: var rh := minf(0.3, hh - yy); kiste(p + b * v(0, y + yy + rh * 0.5, t * 0.5), v(0.36, rh - 0.02, t + 0.05), col(WERK * 0.85, 0.2), b); yy += rh
		y += hh; kiste(p + b * v(0, y + 0.05, t * 0.5 + 0.03), v(0.44, 0.1, t + 0.2), col(WERK, 0.1), b * dreh(0.5, 0, 0)); t *= 0.62
	if turmchen: fiale(p + b * v(0, y, 0.2), 0.9)

func fiale(p: Vector3, s := 1.0) -> void:   # Ziertürmchen
	kiste(p + UP * 0.25 * s, v(0.26, 0.5, 0.26) * s, col(WERK, 0.12)); kiste(p + UP * 0.52 * s, v(0.36, 0.08, 0.36) * s, col(WERK * 1.1, 0.1))
	kiste(p + UP * 0.92 * s, v(0.25, 0.75, 0.25) * s, col(WERK * 0.85, 0.12), Basis(), 0.12); rund(p + UP * 1.24 * s, [Vector2(0, 0), Vector2(0.08, 0.06), Vector2(0, 0.17)].map(func(q): return q * s), 5, WERK)

func achteck(o: Vector3, ra: float, h: float) -> void:   # achteckiger Bau, Seiten schauen u. a. nach +x, +z und zur Kamera
	rund(o, [Vector2(ra * 1.0, 0), Vector2(ra * 1.0, h)], 8, QUADER * 0.3, 0.1, Basis(UP, PI / 8))
	for i in 8: var b := Basis(UP, i * PI / 4); wand(o + b.z * ra, ra * 0.83, h, b); kiste(o + Basis(UP, (i + 0.5) * PI / 4) * v(0, h * 0.5, ra * 1.08), v(0.2, h, 0.2), col(WERK, 0.1), Basis(UP, (i + 0.5) * PI / 4))
	for y in [[0.14, 0.17, 0.28], [h - 0.03, 0.16, 0.14]]: rund(o + UP * (y[0] - y[2] * 0.5), [Vector2(ra * 1.08 + y[1], 0), Vector2(ra * 1.08 + y[1] * 0.8, y[2]), Vector2(ra * 0.9, y[2])], 8, WERK, 0.1, Basis(UP, PI / 8))

func helm(o: Vector3, ra: float, h: float, dick := 0.1) -> void:   # steiler Turmhelm
	dachrund(o, [Vector2(ra * 1.25, 0), Vector2(ra * 0.86, h * 0.17), Vector2(ra * 0.5, h * 0.5), Vector2(ra * 0.2, h * 0.82), Vector2(0.04, h)], DACH, dick, 0.75); spitze(o + UP * (h - 0.1), 0.9)

func kamin(o: Vector3, w: float, h: float, rauch := "rauch", glut := false) -> void:   # gemauerter Schlot
	var y := 0.0
	kiste(o + UP * h * 0.5, v(w * 0.95, h, w * 0.95), QUADER * 0.3)
	for i in 4: var b := Basis(UP, i * PI / 2); wand(o + b.z * w * 0.5, w, h, b)
	y = h; kiste(o + UP * (y + 0.05), v(w + 0.3, 0.14, w + 0.3), col(WERK, 0.1)); kiste(o + UP * (y + 0.2), v(w + 0.12, 0.2, w + 0.12), col(QUADER)); kiste(o + UP * (y + 0.305), v(w - 0.14, 0.02, w - 0.14), Color(1.0, 0.27, 0.04, 0.35) if glut else HOLZ * 0.2)
	for x in [-1, 1]: for z in [-1, 1]: kiste(o + v(x * w * 0.48, y + 0.42, z * w * 0.48), v(0.13, 0.3, 0.13), col(WERK), Basis(), 0.3)
	zeichen(rauch, o + UP * (y + 0.5), 0.8)

func fachwerk(o: Vector3, w: float, d: float, h: float) -> void:   # auskragendes Fachwerkgeschoss
	kiste(o + UP * h * 0.5, v(w, h, d), PUTZ * 0.8)
	for i in 4:
		var b := Basis(UP, i * PI / 2); var l := w if i % 2 == 0 else d; var p := o + b.z * (d if i % 2 == 0 else w) * 0.5; var n := maxi(2, roundi(l / 0.7))
		for k in n: kiste(p + b * v((k + 0.5) / n * l - l * 0.5, h * 0.5, 0.0), v(l / n - 0.06, h - 0.1, 0.04), col(PUTZ, 0.22), b)
		for k in n + 1: kiste(p + b * v(k * l / n - l * 0.5, h * 0.5, 0.03), v(0.13, h, 0.1), col(HOLZ), b)
		for k in n: if k in [0, n - 1]: kiste(p + b * v((k + 0.5) / n * l - l * 0.5, h * 0.5, 0.025), v(0.1, Vector2(l / n, h).length() * 0.95, 0.08), col(HOLZ), b * dreh(0, 0, atan2(l / n, h) * (1 if k == 0 else -1)))
		for y in [0.05, h - 0.05]: kiste(p + b * v(0, y, 0.04), v(l + 0.16, 0.15, 0.14), col(HOLZ), b)

func freibogen(p: Vector3, w: float, h: float, b := Basis(), spitzen := true) -> void:   # frei stehender Bogen auf Pfeilern
	for s in [-1, 1]:
		var q := p + b * v(s * (w * 0.5 + 0.16), 0, 0); var hs := h - 0.866 * w
		kiste(q + UP * 0.12, v(0.5, 0.24, 0.5), col(WERK * 0.8), b); kiste(q + UP * (hs + 0.02), v(0.46, 0.14, 0.46), col(WERK), b); var y := 0.24
		while y < hs - 0.05: var rh := minf(0.34, hs - y); kiste(q + UP * (y + rh * 0.5), v(0.33, rh - 0.02, 0.33), col(WERK, 0.2), b); y += rh
		if spitzen: kiste(q + UP * (hs + (h - hs) * 0.35), v(0.3, (h - hs) * 0.7, 0.32), col(WERK * 0.85), b); fiale(q + UP * (hs + (h - hs) * 0.68), 0.75)
	gewaende(p, w, h, b, 0.24, 0.34)

func banner(p: Vector3, w: float, h: float, b := Basis()) -> void:   # zerrissenes Tuch, hängt von p herab
	kiste(p, v(w + 0.2, 0.05, 0.05), EISEN, b); var n := 5
	for i in n: var hh := h * rnd(0.72, 1.0); kiste(p + b * v((i + 0.5) / n * w - w * 0.5, -hh * 0.5, 0.01 + 0.02 * (i % 2)), v(w / n + 0.01, hh, 0.02), col(ROT * 0.62, 0.2), b)
	kiste(p + b * v(0, -h * 0.35, 0.045), v(0.05, h * 0.36, 0.01), BEIN * 0.7, b); kiste(p + b * v(0, -h * 0.28, 0.045), v(w * 0.4, 0.05, 0.01), BEIN * 0.7, b)

func gitter(a: Vector3, b: Vector3) -> void:   # Eisenzaun auf Sockel, Steinpfeiler an den Enden
	var l := a.distance_to(b); var bs := Basis(UP, atan2(-(b - a).z, (b - a).x)); var m := (a + b) * 0.5
	kiste(m + UP * 0.1, v(l, 0.2, 0.22), col(QUADER * 0.9), bs); for y in [0.32, 0.72]: kiste(m + UP * y, v(l, 0.04, 0.04), EISEN * 0.7, bs)
	var n := int(l / 0.2)
	for i in n: rohr([a.lerp(b, (i + 0.5) / n) + UP * 0.15, a.lerp(b, (i + 0.5) / n) + UP * (0.86 + 0.09 * (i % 2))], 0.026, 0.008, EISEN * 0.7, 4)
	for p in [a, b]: pfeiler(p, 1.0)

func pfeiler(p: Vector3, h: float) -> void:
	kiste(p + UP * h * 0.5, v(0.32, h, 0.32), col(QUADER * 1.1)); kiste(p + UP * h, v(0.44, 0.1, 0.44), col(WERK)); kiste(p + UP * (h + 0.16), v(0.34, 0.24, 0.34), col(WERK * 0.9), Basis(), 0.1)

func hof(front := 3.35) -> void:   # Eisenzaun um den Vorplatz (Stufe 3), vorn links offen
	gitter(v(3.55, 0, 0.6), v(3.55, 0, front)); gitter(v(3.55, 0, front), v(0.8, 0, front))

func amboss(o: Vector3, w := 0.0) -> void:
	var b := dreh(0, w, 0); rund(o, [Vector2(0.3, 0), Vector2(0.26, 0.42), Vector2(0, 0.43)], 9, HELL * 0.6, 0.3)
	kiste(o + UP * 0.48, v(0.36, 0.1, 0.26), EISEN, b); kiste(o + UP * 0.6, v(0.2, 0.16, 0.18), EISEN, b); kiste(o + UP * 0.74, v(0.56, 0.16, 0.24), EISEN * 1.5, b)
	rund(o + UP * 0.75 + b * v(0.28, 0, 0), [Vector2(0.09, 0), Vector2(0.0, 0.3)], 7, EISEN * 1.5, 0.1, b * X_AUF); kiste(o + UP * 0.84 + b * v(-0.05, 0, 0), v(0.42, 0.04, 0.07), Color(1.0, 0.3, 0.05, 0.8), b)

func kessel(o: Vector3, k := 1.0) -> void:   # Kessel am Dreibein über dem Feuer
	for i in 3: var a := i * TAU / 3 + 0.5; rohr([o + v(cos(a) * 0.7, 0, sin(a) * 0.7) * k, o + UP * 1.55 * k], 0.045, 0.04, EISEN, 5)
	rohr([o + UP * 1.5 * k, o + UP * 0.95 * k], 0.02, 0.02, EISEN, 4); steinring(o, 0.5 * k, 0.2, 9, 0.12); glutbett(o + UP * 0.05, 0.4 * k, 12)
	rund(o + UP * 0.45 * k, [Vector2(0.1, 0), Vector2(0.32, 0.1), Vector2(0.38, 0.28), Vector2(0.3, 0.48), Vector2(0.36, 0.53), Vector2(0.28, 0.5)].map(func(q): return q * k), 12, EISEN * 0.8); scheibe(o + UP * 0.9 * k, 0.29 * k, 10, LEDER)
	zeichen("flamme", o + v(0.1, 0.1, 0.25) * k, 0.4 * k); zeichen("dampf", o + UP * 1.1 * k, 0.6 * k); zeichen("glut", o + UP * 0.4 * k, 1.1 * k)

func gitterfenster(p: Vector3, w: float, h: float, b := Basis()) -> void:
	kiste(p, v(w, h, 0.06), LICHT, b)
	for i in 4: kiste(p + b * v((i / 3.0 - 0.5) * w, 0, 0.04), v(0.035 if i in [1, 2] else 0.08, h + 0.08, 0.06), col(HOLZ), b)
	for i in 4: kiste(p + b * v(0, (i / 3.0 - 0.5) * h, 0.04), v(w + 0.1, 0.035 if i in [1, 2] else 0.08, 0.06), col(HOLZ), b)

# --- Enges Dorf (27.12.): Kern höchstens 3,5 × 3,3 m, ausgebaut wird nach oben --------------------------------------
func giebel(o: Vector3, w: float, z: float, h: float, hr: float, hb: float, c := HOLZ * 1.3) -> void:
	for s in [-1, 1]:
		var n := int(w / 0.25)
		for i in n:
			var x := (i + 0.5) * w / n - w * 0.5; var hh := ry(absf(x), hb, hr) - 0.05
			if hh > 0.08: kiste(o + v(x, h + hh * 0.5, s * z), v(w / n - 0.015, hh, 0.08), col(c, 0.4))
	var m := hr * 0.22
	gitterfenster(o + v(0, h + m + 0.28, z + 0.07), 0.52, 0.74)

func satteldach(o: Vector3, w: float, d: float, h: float, hr: float, laengs := false) -> void:   # laengs: First entlang x
	var f := func():
		asche = rnd(-0.2, 0.0); var ww := d if laengs else w; var dd := w if laengs else d
		dach(Vector3.ZERO, dd - 0.45, h, hr, ww * 0.5 + 0.28); firstkamm(UP * (h + hr + 0.08), dd + 0.35)
		giebel(Vector3.ZERO, ww - 0.1, dd * 0.5 - 0.06, h, hr, ww * 0.5 + 0.28)
	var alt := at; at = at * Transform3D(Basis(UP, PI / 2) if laengs else Basis(), o); f.call(); at = alt

func stock(o: Vector3, w: float, d: float, h: float, vorn := 2, seite := 2, licht_ := 0.7) -> void:   # Fachwerkgeschoss, kragt auf Knaggen aus
	fachwerk(o, w, d, h); var fh := minf(h * 0.55, 1.0); var fw := maxf(fh * 0.62, 0.42)
	for q in [[Basis(), w, d, vorn], [R90, d, w, seite]]:
		var b: Basis = q[0]
		for k in 4: kiste(o + b * v((k / 3.0 - 0.5) * (q[1] - 0.3), -0.18, q[2] * 0.5 - 0.12), v(0.13, 0.52, 0.13), col(HOLZ), b * dreh(0.75, 0, 0))
		for k in q[3]:
			var p := o + b * v(((k + 0.5) / q[3] - 0.5) * (q[1] - 0.2), h * 0.52, q[2] * 0.5 + 0.03)
			if r.randf() < licht_: gitterfenster(p, fw, fh, b)
			else:
				kiste(p, v(fw + 0.06, fh + 0.06, 0.05), HOLZ * 0.4, b); for s in [-1, 1]: kiste(p + b * v(s * fw * 0.27, 0, 0.05), v(fw * 0.52, fh + 0.08, 0.05), col(HOLZ * 1.5), b * dreh(0, s * 0.05, 0))
			if r.randf() < 0.35: kiste(p + b * v(0, -fh * 0.5 - 0.11, 0.14), v(fw + 0.16, 0.14, 0.2), col(HOLZ * 1.2), b)

func erker(p: Vector3, w: float, h: float, b := Basis()) -> void:   # Erker mit Spitzdach
	kiste(p + b * v(0, h * 0.5, 0.22), v(w, h, 0.46), PUTZ * 0.9, b)
	for s in [-1, 1]: kiste(p + b * v(s * w * 0.5, h * 0.5, 0.45), v(0.1, h, 0.1), col(HOLZ), b)
	for y in [0.0, h]: kiste(p + b * v(0, y, 0.24), v(w + 0.18, 0.12, 0.56), col(HOLZ), b)
	gitterfenster(p + b * v(0, h * 0.55, 0.47), w * 0.62, h * 0.55, b)
	kiste(p + b * v(0, -0.3, 0.16), v(w * 0.8, 0.5, 0.36), col(HOLZ), b * dreh(PI, 0, 0), 0.25)
	kiste(p + b * v(0, h + 0.42, 0.2), v(w + 0.4, 0.8, 0.75), col(DACH), b, 0.06); kiste(p + b * v(0, h + 0.45, 0.2), v(w + 0.42, 0.72, 0.77), Color(0.6, 0.6, 1.0, 0.0), b * dreh(0, 0, 0.0), 0.05)

func treppe(o: Vector3, h: float, l: float) -> void:   # Außentreppe an der rechten Wand, steigt nach hinten (-z)
	var n := int(h / 0.22)
	for i in n: kiste(o + v(0.32, (i + 1) * h / n - 0.05, -i * l / n), v(0.66, 0.08, l / n + 0.08), col(HELL * 0.8))
	for x in [0.62]: rohr([o + v(x, 0.05, 0.1), o + v(x, h, -l)], 0.06, 0.06, HOLZ, 5); rohr([o + v(x, 0.9, 0.1), o + v(x, h + 0.85, -l)], 0.035, 0.035, HOLZ, 5)
	for i in 4: krumm(o + v(0.62, 0, -l * i / 3.2), o + v(0.62, h * i / 3.2 + 0.85, -l * i / 3.2), 0.05, HOLZ, 0.02)
	kiste(o + v(0.34, h, -l - 0.32), v(0.72, 0.1, 0.75), col(HELL * 0.8))

func turmchen(o: Vector3, ra: float, h: float, hd: float, glas := LICHT) -> void:
	achteck(o, ra, h)
	for i in 3: var b := Basis(UP, i * PI / 4); for y in [h * 0.3, h - 1.0]: bogenfenster(o + UP * y + b.z * ra * 0.98, 0.22, 0.62, b, glas)
	helm(o + UP * h, ra * 1.05, hd, 0.08)

func traufe(p: Vector3, w: float, t: float, b := Basis()) -> void:   # kleines Vordach
	for i in 3: var k := int(w / 0.24); for q in k: kiste(p + b * v((q + 0.5) * w / k - w * 0.5, -i * t * 0.24, (i + 0.5) * t * 0.33), v(w / k - 0.015, 0.05, t * 0.42), col(DACH * 1.1, 0.4), b * dreh(0.6, 0, 0))
	for s in [-1, 1]: rohr([p + b * v(s * w * 0.42, -0.9, 0.02), p + b * v(s * w * 0.42, -t * 0.62, t * 0.8)], 0.045, 0.045, HOLZ, 5)

func gaube(p: Vector3) -> void:   # Dachgaube, schaut nach +x
	kiste(p + v(-0.35, 0.3, 0), v(0.9, 0.7, 0.8), PUTZ * 0.8); gitterfenster(p + v(0.12, 0.3, 0), 0.4, 0.45, R90)
	for s in [-1, 1]: kiste(p + v(-0.3, 0.82, s * 0.25), v(1.25, 0.07, 0.72), col(DACH, 0.4), dreh(s * 0.75, 0, 0))

func zwerchgiebel(o: Vector3, w: float) -> void:   # Quergiebel über der Traufe
	at = at * Transform3D(Basis(), o); stock(Vector3.ZERO, w - 0.1, 1.7, 0.85, 1, 0, 1.0); satteldach(Vector3.ZERO, w, 1.8, 0.85, 0.95); at = at * Transform3D(Basis(), -o)

## Maße (29.12., Max: Proportionen): Menschen sind 1,85 m groß → Türen ab 1,95 m, Erdgeschoss ab 2,3 m, volles Geschoss 2 m.
## Geschoss über dem Erdgeschoss: 0 = keins, sonst Kniestock (1,05 m) oder volles Geschoss (2 m, nur Stufe 3 der hohen Form).
func geschoss(l: int, hoch: bool) -> float:
	return (2.0 if l > 2 else 1.05) if hoch and l > 1 else (0.95 if l > 2 else 0.0)

## Aufgestockte Betriebe (1.1.2027): so viele volle Geschosse kommen unter dem Dach dazu, jedes kragt etwas weiter aus.
var mehr := 0
func mehrstock(h: float, w: float, d: float, licht_ := 0.7) -> float:
	for i in mehr: stock(v(0, h + 0.05, 0.05), w + 0.06 * i, d + 0.05 * i, 2.0, 3, 2, licht_); h += 2.05
	return h

## Alles über dem Erdgeschoss (Oberkante h), gibt die Traufhöhe zurück. Hoch: Stufe 2 Kniestock, Stufe 3 volles Geschoss
## mit Gaube. Sonst (Häuser zur Kamera hin): Stufe 2 ein Quergiebel, Stufe 3 dazu der Kniestock.
func aufbau(w: float, d: float, h: float, hr: float, l: int, hoch: bool, laengs := true, licht_ := 0.7) -> float:
	var g := geschoss(l, hoch)
	if g > 0.0: stock(v(0, h + 0.05, 0.05), w, d, g, 3, 2, licht_); h += g + 0.05; w += 0.12; d += 0.08
	h = mehrstock(h, w, d, licht_)
	satteldach(v(0, 0, 0.05), w, d, h, hr, laengs)
	if laengs and not hoch and l > 1: zwerchgiebel(v(-0.7, h, 0.75), 1.4)
	if not laengs and l > (2 if hoch else 1): gaube(v(w * 0.5 - 0.45, h + 0.35, 0.1))
	return h
