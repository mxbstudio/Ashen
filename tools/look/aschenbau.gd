extends "res://tools/look/aschenhaus.gd"
## Bäckt alle übrigen Gebäude der Aschewelt (24.12., Max: „etwas verrückt und erkennbar, was es ist“): jedes Gebäude IST
## sein Werkzeug oder seine Ware (Hackklotz mit Riesenaxt, Pestmaske, Truhe, Pilz …). Aufruf:
## godot --headless --script tools/look/aschenbau.gd [-- name …] → assets/look/3d/<name>[_<stufe>].res
## Vorn ist +z, die Kamera sieht +x und +z. Haupthaus in x ±1,9, z ±2; Stufe 2 baut links an (x bis −3,5), Stufe 3 füllt
## den Vorplatz (z bis 3,5). Meta: lichter [[Bodenpunkt, Radius]] (an, wenn jemand da ist), zeichen [[Art, Ort, Größe]]
## (immer), fuss [halbe Grundfläche, Höhe] (Schatten, wenn anders als das Standardhaus), arbeit [Stelle, Blickziel], sitze [[Sitz, Tisch] …], fluegel (Nabe der Mühle).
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
const GLUT := Color(1.0, 0.27, 0.04, 0.75)
const PILZ := Color(0.05, 0.90, 0.72, 0.6)
const KRAUT := Color(0.06, 0.62, 0.24, 0.45)
const UP := Vector3.UP
const X_AUF := Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1))     # Drehkörper liegt entlang x
const Z_AUF := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))     # Drehkörper zeigt nach +z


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

func sack(o: Vector3, s: float, c := LEINEN) -> void:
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

func fenster(p: Vector3, w: float, h: float, b := Basis()) -> void:
	kiste(p, v(w, h, 0.06), LICHT, b)
	for x in [-0.5, 0.0, 0.5]: kiste(p + b * v(x * w, 0, 0.04), v(0.07, h + 0.12, 0.08), col(HOLZ), b)
	for y in [-0.5, 0.0, 0.5]: kiste(p + b * v(0, y * h, 0.045), v(w + 0.14, 0.06, 0.08), col(HOLZ), b)

func glutbett(o: Vector3, ra: float, n := 26) -> void:
	scheibe(o + UP * 0.02, ra, 12, Color(1.0, 0.22, 0.03, 0.5))
	for i in n:
		var a := rnd(0, TAU); var q := ra * sqrt(r.randf())
		kiste(o + v(cos(a) * q, 0.05, sin(a) * q), Vector3.ONE * rnd(0.1, 0.24), Color(1.0, 0.25, 0.04, rnd(0.25, 0.9)) if r.randf() < 0.6 else col(HOLZ), dreh(rnd(0, 3), rnd(0, 3), 0))

func steinring(o: Vector3, ra: float, h: float, n: int, dicke := 0.2) -> void:
	for i in n: hexp(o + v(cos(i * TAU / n) * ra, 0, sin(i * TAU / n) * ra), dicke * rnd(0.85, 1.15), h * rnd(0.75, 1.2), col(STEIN))

func kerze(p: Vector3, h: float) -> void:
	rund(p, [Vector2(0.055, 0), Vector2(0.05, h), Vector2(0, h + 0.01)], 6, BEIN * 0.9, 0.1)
	rund(p + UP * h, [Vector2(0.0, 0), Vector2(0.035, 0.05), Vector2(0.0, 0.16)], 5, Color(1.0, 0.5, 0.12, 0.9), 0.0)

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

func hof(front := 3.35) -> void:   # Zaun um den Vorplatz (Stufe 3), vorn links offen
	zaun(v(3.55, 0, 0.4), v(3.55, 0, front)); zaun(v(3.55, 0, front), v(0.6, 0, front))


# --- Gebäude -----------------------------------------------------------------------------------------------
## Kochstelle: Riesenkessel über der Glut unter einem Schindel-Trichter. Stufe 2: Schankstube im liegenden Riesenfass.
func kochstelle(l: int) -> void:
	for i in 5:
		var a := i * TAU / 5.0 + 0.95
		krumm(v(cos(a) * 1.55, 0, sin(a) * 1.45), v(cos(a) * 1.25, 3.25, sin(a) * 1.2), 0.13)
	var hut := [Vector2(1.95, 3.0), Vector2(1.45, 3.35), Vector2(0.95, 3.95), Vector2(0.55, 4.7), Vector2(0.42, 5.3)]
	dachrund(v(0, 0, 0), hut); rund(v(0, 0, 0), [Vector2(0.42, 5.2), Vector2(0.62, 5.5), Vector2(0.5, 5.5), Vector2(0.35, 5.2)], 10, EISEN)
	steinring(v(0, 0, 0.1), 1.02, 0.42, 15); glutbett(v(0, 0.12, 0.1), 0.9)
	rund(v(0, 0.62, 0.1), [Vector2(0.2, 0), Vector2(0.62, 0.12), Vector2(0.88, 0.45), Vector2(0.86, 0.8), Vector2(0.70, 1.02), Vector2(0.84, 1.14), Vector2(0.80, 1.18), Vector2(0.68, 1.05)], 18, EISEN * 0.8, 0.12)
	scheibe(v(0, 1.62, 0.1), 0.74, 14, Color(1.0, 0.42, 0.08, 0.32))
	for i in 5: kiste(v(rnd(-.45, .45), 1.66, 0.1 + rnd(-.45, .45)), v(0.16, 0.1, 0.12), col(BROT), dreh(0, rnd(0, 3), 0.3))
	for s in [-1, 1]: rohr([v(s * 0.86, 1.65, 0.1), v(s * 0.55, 2.5, 0.1), v(0, 3.2, 0.1)], 0.035, 0.035, EISEN, 5)
	rohr([v(0.2, 1.5, 0.3), v(0.75, 2.2, 0.75), v(1.15, 2.75, 1.1)], 0.06, 0.05, HELL, 6)   # Kelle
	zeichen("flamme", v(0.55, 0.25, 0.85), 0.55); zeichen("flamme", v(-0.45, 0.25, 0.95), 0.45); zeichen("dampf", v(0, 1.9, 0.1), 1.0); zeichen("glut", v(0, 0.5, 1.1), 1.4); zeichen("rauch", v(0, 5.5, 0), 0.9)
	arbeit(0.9, 2.1, 0.0, 0.1)
	if l > 1:
		at = Transform3D(Basis(), v(-2.75, 0, -1.55))
		fass(v(0, 1.28, 0), 1.2, 2.5, Z_AUF)
		for z in [0.4, 2.1]: for s in [-1, 1]: kiste(v(s * 0.75, 0.25, z), v(0.9, 0.5, 0.3), col(HOLZ), dreh(0, 0, s * 0.5))
		tuer(v(0, 0.25, 2.42), 0.62, 1.35); fenster(v(0, 2.02, 2.46), 0.5, 0.26)
		rohr([v(0.7, 2.35, 1.4), v(0.72, 3.0, 1.4), v(0.75, 3.3, 1.42)], 0.11, 0.13, EISEN); zeichen("rauch", at * v(0.75, 3.4, 1.4), 0.6)
		aschehaube(v(0, 1.28, 0.1), [Vector2(1.0, 0), Vector2(1.23, 0.7), Vector2(1.24, 1.6), Vector2(1.0, 2.3)], 0.0001, 9.0, Z_AUF)
		licht(-2.75, 1.7)
		at = Transform3D()
		tisch(v(-2.6, 0, 2.6), 1.9)
	if l > 2:
		fass(v(-2.95, 2.75, -1.35), 0.72, 1.6, Z_AUF); fass(v(-1.45, 0, 1.35), 0.32, 0.8)
		tisch(v(0.9, 0, 3.0), 1.7, false); hof(); laterne(v(-2.1, 2.2, 1.25), 1.1)
		for p in [v(3.1, 0, -0.6), v(2.6, 0, -1.2)]: fass(p, 0.36, 0.9)

## Holzfäller: ein riesiger Hackklotz als Hütte, darin steckt die Riesenaxt.
func holzfaeller(l: int) -> void:
	var prof := [Vector2(1.75, 0), Vector2(1.42, 0.45), Vector2(1.3, 1.2), Vector2(1.32, 2.1), Vector2(1.38, 2.5)]
	rund(v(0, 0, 0), prof, 22, HOLZ * 1.2, 0.4)
	for i in 26:   # Rinde
		var a := i * TAU / 26.0 + rnd(-.05, .05); var d := v(cos(a), 0, sin(a))
		if absf(a - PI / 2) < 0.34: continue
		rohr([d * 1.72, d * 1.44 + UP * 0.5, d * 1.33 + UP * 1.3, d * 1.4 + UP * rnd(2.45, 2.75)], 0.13, 0.09, HOLZ, 5, 0.4, 0.15)
	for a in [0.2, 1.05, 2.1, 3.0, 4.2, 5.4]:   # Wurzeln
		var d := v(cos(a), 0, sin(a)); rohr([d * 1.2 + UP * 0.7, d * 1.65 + UP * 0.28, d * 2.0 + UP * 0.02], 0.3, 0.1, HOLZ, 6, 0.3, 0.1)
	for q in [[1.36, 1.0], [1.05, 0.7], [0.75, 0.95], [0.45, 0.68], [0.2, 0.9]]: scheibe(v(0, 2.52 + (1.4 - q[0]) * 0.01, 0), q[0], 22, SCHNITT * q[1])
	kiste(v(0.35, 2.54, 0.62), v(0.04, 0.02, 1.1), HOLZ, dreh(0, 0.3, 0)); kiste(v(-0.6, 2.54, 0.4), v(0.04, 0.02, 0.9), HOLZ, dreh(0, -0.8, 0))
	# Axt
	at = Transform3D(dreh(0, -0.25, 0.62), v(-0.25, 2.5, 0.1))
	rohr([v(0, 0.55, 0), v(0.05, 1.8, 0), v(-0.08, 3.0, 0), v(0.05, 3.5, 0)], 0.12, 0.14, HELL * 1.3, 8)
	kiste(v(0.0, 0.62, 0), v(0.42, 0.62, 0.32), EISEN)
	for s in [-1.0, 1.0]:   # Blatt, zur Schneide hin breit und dünn
		flaeche(v(0.18, 0.95, s * 0.15), v(0.18, 0.32, s * 0.15), v(0.85, -0.12, s * 0.02), v(0.85, 1.4, s * 0.02), EISEN * 0.8, v(0, 0, s))
		flaeche(v(0.85, 1.4, s * 0.02), v(0.85, -0.12, s * 0.02), v(1.05, 0.2, 0), v(1.05, 1.1, 0), KLINGE * 1.3, v(0, 0, s))
	flaeche(v(0.18, 0.95, 0.15), v(0.85, 1.4, 0.02), v(0.85, 1.4, -0.02), v(0.18, 0.95, -0.15), KLINGE, UP)
	kiste(v(-0.36, 0.62, 0), v(0.34, 0.5, 0.28), EISEN * 0.9); for y in [1.3, 1.45, 1.6]: rund(v(0.03, y, 0), [Vector2(0.13, 0), Vector2(0.15, 0.05), Vector2(0.13, 0.1)], 8, ROT)
	at = Transform3D()
	tuer(v(0, 0.05, 1.36), 0.72, 1.5, dreh(-0.04, 0, 0)); fenster(v(1.24, 1.3, 0.35), 0.42, 0.42, dreh(0, 1.3, 0)); licht(0, 2.1); licht(2.0, 0.6, 1.6)
	arbeit(-1.4, 2.3, -1.9, 1.7); rund(v(-1.9, 0, 1.65), [Vector2(0.34, 0), Vector2(0.3, 0.5), Vector2(0, 0.51)], 10, SCHNITT * 0.7)
	if l > 1:
		pultdach(v(-2.6, 0, -0.6), 1.7, 2.0, 1.8, 2.5); stapel(v(-2.6, 0, -0.6), 4, 1.7); stapel(v(2.35, 0, -0.9), 3, 1.5)
	if l > 2:
		hof(); stapel(v(2.5, 0, 1.6), 4, 1.7, 0.17, true); stamm(v(-3.1, 0.7, 2.6), v(-1.2, 0.72, 2.7), 0.24)
		for x in [-2.8, -1.5]: for s in [-1, 1]: krumm(v(x, 0, 2.65 + s * 0.35), v(x, 0.95, 2.65 - s * 0.25), 0.06)

## Sammler: Haus im Riesenpilz, die Punkte auf dem Hut leuchten türkis.
func pilzhaus(o: Vector3, k: float, fleck := 9) -> void:
	rund(o, [Vector2(1.15, 0), Vector2(0.88, 0.4), Vector2(0.78, 1.2), Vector2(0.84, 2.0), Vector2(0.95, 2.35)].map(func(p): return p * k), 16, LEINEN * 0.75, 0.18)
	rund(o + UP * 1.35 * k, [Vector2(0.8, 0), Vector2(1.12, -0.14), Vector2(1.16, -0.2), Vector2(0.8, 0.12)].map(func(p): return p * k), 16, BEIN * 0.8, 0.15)
	var hut := [Vector2(1.95, 2.02), Vector2(2.02, 2.25), Vector2(1.85, 2.7), Vector2(1.45, 3.2), Vector2(0.95, 3.6), Vector2(0.42, 3.85), Vector2(0.0, 3.92)].map(func(p): return p * k)
	rund(o, hut, 26, Color(0.13, 0.045, 0.05, 0.0), 0.16)
	rund(o, [Vector2(0.85, 2.3) * k, Vector2(1.95, 2.02) * k], 30, PILZ, 0.3)
	rund(o, [Vector2(1.93, 1.96) * k, Vector2(2.04, 2.04) * k, Vector2(2.05, 2.12) * k], 30, PILZ * 0.8, 0.2)
	aschehaube(o, hut, 0.10 * k, 0.75)
	for i in fleck:
		var a := i * 2.4 + 0.5; var t := 0.25 + 0.6 * fposmod(i * 0.618, 1.0); var j := int(t * 5.0); var m: Vector2 = (hut[j] as Vector2).lerp(hut[j + 1], t * 5.0 - j)
		var e: Vector2 = ((hut[j + 1] as Vector2) - (hut[j] as Vector2)).normalized(); var d := v(cos(a), 0, sin(a)); var n := (d * e.y - UP * e.x).normalized()
		var tg := v(-sin(a), 0, cos(a)); var s := rnd(0.14, 0.27) * k
		rund(o + d * m.x + UP * m.y, [Vector2(s, -0.02), Vector2(s * 0.85, 0.06), Vector2(0, 0.10)], 9, PILZ, 0.1, Basis(tg, n, tg.cross(n)))

func sammler(l: int) -> void:
	pilzhaus(Vector3.ZERO, 1.0, 13)
	tuer(v(0, 0, 0.98), 0.62, 1.2, dreh(-0.12, 0, 0)); fenster(v(0.78, 1.75, 0.3), 0.3, 0.34, dreh(0, 1.2, 0)); licht(0, 1.9); licht(1.6, 0.6, 1.6)
	zeichen("pilze", v(1.35, 0, 1.45), 1.3); zeichen("pilze", v(-1.45, 0, 1.2), 1.0); zeichen("pilze", v(1.7, 0, -0.5), 0.9); zeichen("sporen", v(0, 2.4, 0.6), 1.6)
	arbeit(-0.9, 2.2, -1.45, 1.2)
	if l > 1:
		pilzhaus(v(-2.65, 0, -0.55), 0.62, 6); pilzhaus(v(2.55, 0, -1.0), 0.36, 4); zeichen("pilze", v(-2.4, 0, 1.2), 1.2)
		for p in [v(-1.75, 0, 1.75), v(2.0, 0, 0.9)]:
			rund(p, [Vector2(0.26, 0), Vector2(0.36, 0.34), Vector2(0.3, 0.34)], 10, STROH * 0.7, 0.4); for i in 5: rund(p + v(rnd(-.18, .18), 0.28, rnd(-.18, .18)), [Vector2(0.04, 0), Vector2(0.04, 0.1), Vector2(0.12, 0.1), Vector2(0, 0.2)], 7, PILZ, 0.1)
	if l > 2:
		hof(); pilzhaus(v(2.5, 0, 2.2), 0.42, 5); pilzhaus(v(-2.9, 0, 2.3), 0.3, 3); zeichen("pilze", v(1.2, 0, 2.9), 1.4); zeichen("pilze", v(-1.7, 0, 2.9), 1.1)

## Lager: eine haushohe Truhe, der Deckel klafft, die Vorräte quellen heraus.
func truhe(o: Vector3, w: float, d: float, h: float, auf: float, tuerig: bool) -> void:
	at = at * Transform3D(Basis(), o)
	kiste(v(0, h * 0.5 + 0.12, 0), v(w - 0.1, h, d - 0.1), HOLZ)
	for i in 5:
		var y := 0.12 + (i + 0.5) * h / 5.0
		for s in [-1, 1]: kiste(v(0, y, s * d * 0.5), v(w, h / 5.0 - 0.02, 0.1), col(HELL * 0.8, 0.4)); kiste(v(s * w * 0.5, y, 0), v(0.1, h / 5.0 - 0.02, d), col(HELL * 0.8, 0.4))
	for x in [-0.5, -0.24, 0.24, 0.5]: for s in [-1, 1]: kiste(v(x * w, h * 0.5 + 0.12, s * (d * 0.5 + 0.05)), v(0.17, h + 0.1, 0.09), EISEN)
	for z in [-0.5, 0.5]: for s in [-1, 1]: kiste(v(s * (w * 0.5 + 0.05), h * 0.5 + 0.12, z * d), v(0.09, h + 0.1, 0.17), EISEN)
	for y in [0.16, h + 0.08]: for s in [-1, 1]: kiste(v(0, y, s * (d * 0.5 + 0.04)), v(w + 0.16, 0.13, 0.1), EISEN); kiste(v(s * (w * 0.5 + 0.04), y, 0), v(0.1, 0.13, d + 0.16), EISEN)
	for x in [-1, 1]: for z in [-1, 1]: rund(v(x * w * 0.47, 0, z * d * 0.47), [Vector2(0.2, 0), Vector2(0.26, 0.12), Vector2(0.16, 0.26)], 8, EISEN)
	# Deckel: halbes Fass, hinten angeschlagen
	var alt := at; at = at * Transform3D(dreh(-auf, 0, 0), v(0, h + 0.14, -d * 0.5))
	var n := 7; var hr := d * 0.5
	for i in n:
		var a0 := i * PI / n; var a1 := (i + 1) * PI / n
		var p := v(0, sin((a0 + a1) * 0.5) * hr * 0.8, hr - cos((a0 + a1) * 0.5) * hr); var b := dreh(-atan2(sin(a1) * 0.8 - sin(a0) * 0.8, cos(a0) - cos(a1)), 0, 0)
		var br := Vector2(sin(a1) * 0.8 - sin(a0) * 0.8, cos(a0) - cos(a1)).length() * hr
		kiste(p, v(w + 0.04, 0.1, br * 0.97), col(HELL * 0.8, 0.4), b)
		for x in [-0.5, -0.24, 0.24, 0.5]: kiste(p + b * v(x * w, 0.07, 0), v(0.18, 0.08, br * 1.03), EISEN, b)
		for s in [-1, 1]: flaeche(v(s * w * 0.5, 0, hr - cos(a0) * hr), v(s * w * 0.5, sin(a0) * hr * 0.8, hr - cos(a0) * hr), v(s * w * 0.5, sin(a1) * hr * 0.8, hr - cos(a1) * hr), v(s * w * 0.5, 0, hr - cos(a1) * hr), HOLZ * 1.3, v(s, 0, 0))
	if tuerig:
		var no := FastNoiseLite.new(); no.seed = r.randi(); no.frequency = 0.7
		var P := func(i: int, k: int) -> Vector3:
			var a := (i / 12.0) * PI; var x := k / 12.0 - 0.5; var e := smoothstep(0.0, 0.12, minf(i / 12.0, 1.0 - i / 12.0)) * smoothstep(0.0, 0.08, 0.5 - absf(x))
			return v(x * (w + 0.2), (sin(a) * 0.8) * hr, hr - cos(a) * hr) + v(0, sin(a), -cos(a)) * (0.05 + 0.16 * smoothstep(-0.2, 0.45, no.get_noise_2d(x * w, a * hr) + 0.35 * sin(a)) * e)
		for i in 12: for k in 12: flaeche(P.call(i, k), P.call(i + 1, k), P.call(i + 1, k + 1), P.call(i, k + 1), Color(0.6, 0.6, 1.0, 0.0), v(0, 1, 0.2))
	at = alt * Transform3D(Basis(), -o)

func vorratslager(l: int) -> void:
	truhe(v(0, 0, -0.1), 3.3, 2.6, 1.75, 0.62, true)
	kiste(v(0, 1.75, -0.1), v(3.0, 0.1, 2.3), Color(1.0, 0.33, 0.06, 0.35))
	for i in 5: sack(v(-1.2 + i * 0.6, 1.65, 0.55 + rnd(-.1, .1)), 0.62)
	for i in 3: holzkiste(v(-1.0 + i * 0.95, 1.7, -0.25), rnd(0.55, 0.75), rnd(-0.5, 0.5))
	fass(v(1.2, 1.7, 0.1), 0.3, 0.75); rund(v(0.2, 2.2, 0.35), [Vector2(0, 0), Vector2(0.24, 0.15), Vector2(0.24, 0.3), Vector2(0, 0.45)], 9, BROT, 0.15)
	for k in 4: rohr([v(-0.9 + k * 0.1, 1.8, 0.95), v(-0.95 + k * 0.12, 2.0, 1.25), v(-0.95 + k * 0.12, 1.3 + k * 0.1, 1.33)], 0.07, 0.05, BROT * (0.6 + 0.1 * k), 5)
	# Schloss als Tür
	kiste(v(0, 0.98, 1.32), v(1.02, 1.75, 0.12), EISEN * 1.2); kiste(v(0, 2.0, 1.36), v(0.55, 0.5, 0.14), EISEN * 1.4)
	tuer(v(0, 0.12, 1.36), 0.62, 1.3); scheibe(v(0, 2.06, 1.44), 0.12, 10, LICHT, Z_AUF); kiste(v(0, 1.9, 1.44), v(0.1, 0.22, 0.02), LICHT)
	licht(0, 2.3); zeichen("glut", v(0, 2.3, 0.6), 0.9); arbeit(-1.4, 2.1, -1.0, 1.0)
	if l > 1:   # Kran links
		krumm(v(-2.55, 0, -1.2), v(-2.5, 4.6, -1.2), 0.17); krumm(v(-2.5, 4.3, -1.35), v(-2.6, 4.9, 1.0), 0.12); krumm(v(-2.52, 3.0, -1.15), v(-2.57, 4.65, 0.1), 0.08)
		rohr([v(-2.6, 4.85, 0.85), v(-2.6, 2.75, 0.85)], 0.03, 0.03, HELL, 4); holzkiste(v(-2.6, 1.85, 0.85), 0.85, 0.3)
		holzkiste(v(-2.9, 0, -0.9), 0.9, 0.15); holzkiste(v(-2.3, 0, 0.9), 0.7, 0.5); holzkiste(v(-3.05, 0, 0.5), 0.75, -0.2); holzkiste(v(-2.85, 0.75, 0.5), 0.55, 0.4)
		fass(v(2.4, 0, -0.9), 0.4, 1.0); fass(v(2.75, 0, -0.1), 0.36, 0.9); sack(v(2.3, 0, 0.6), 0.7)
	if l > 2:
		hof(); truhe(v(2.5, 0, 2.3), 1.3, 0.95, 0.65, 0.9, false); for i in 3: sack(v(2.2 + i * 0.3, 0.55, 2.3), 0.4, BROT * 0.8)
		for p in [v(-3.0, 0, 2.5), v(-2.3, 0, 2.8), v(1.1, 0, 2.9)]: fass(p, 0.34, 0.85)
		holzkiste(v(-1.5, 0, 2.95), 0.6, 0.3)

## Bäckerei: das Haus ist der Ofen; das Brot liegt auf dem Riesenschieber. Ab Stufe 2 mit Windmühle (Flügel drehen sich).
func baeckerei(l: int) -> void:
	var prof := [Vector2(1.75, 0), Vector2(1.82, 0.6), Vector2(1.72, 1.3), Vector2(1.42, 1.95), Vector2(0.98, 2.45), Vector2(0.55, 2.7), Vector2(0.42, 3.1), Vector2(0.38, 3.9)]
	rund(v(0, 0, -0.1), prof.map(func(p): return p * 0.97), 20, HOLZ, 0.1)
	for i in 11:   # Feldsteine in Ringen
		var y := i * 0.255; var ra := 0.0
		for j in 5: if y >= prof[j].y and y <= prof[j + 1].y: ra = lerpf(prof[j].x, prof[j + 1].x, (y - prof[j].y) / (prof[j + 1].y - prof[j].y))
		var n := int(TAU * ra / 0.42)
		for k in n:
			var a := (k + 0.5 * (i % 2)) * TAU / n; var d := v(cos(a), 0, sin(a))
			if d.z > 0.8 and y < 1.35 or ra < 0.3: continue
			kiste(v(0, y + 0.13, -0.1) + d * ra * 0.98, v(0.40, 0.235, 0.24) * rnd(0.88, 1.05), col(STEIN * Color(1.25, 1.1, 0.98, 1), 0.35), Basis(UP, -a + PI / 2) * dreh(-0.55 * smoothstep(0.8, 2.6, y), 0, rnd(-.04, .04)))
	rund(v(0, 0, -0.1), [Vector2(0.45, 2.6), Vector2(0.4, 4.1), Vector2(0.58, 4.25), Vector2(0.58, 4.4), Vector2(0.34, 4.4), Vector2(0.3, 4.0)], 10, STEIN, 0.3)
	aschehaube(v(0, 0, -0.1), prof.slice(2, 6).map(func(p): return Vector2(p.x * 1.05, p.y + 0.05)), 0.13, 0.3)
	# Maul
	kiste(v(0, 0.95, 1.68), v(1.15, 1.0, 0.1), Color(1.0, 0.34, 0.05, 0.85)); scheibe(v(0, 1.42, 1.73), 0.57, 14, Color(1.0, 0.34, 0.05, 0.85), Z_AUF)
	for i in 9:
		var a := i * PI / 8.0; kiste(v(cos(a) * 0.72, 1.38 + sin(a) * 0.72, 1.78), v(0.3, 0.26, 0.5), col(STEIN * 1.4), dreh(0, 0, a))
	for s in [-1, 1]: for y in 3: kiste(v(s * 0.74, 0.3 + y * 0.36, 1.78), v(0.3, 0.33, 0.5), col(STEIN * 1.4))
	kiste(v(0, 0.36, 2.05), v(1.9, 0.18, 0.75), col(STEIN * 1.2)); kiste(v(0, 0.14, 2.05), v(1.6, 0.28, 0.6), col(STEIN))
	var brot := [Vector2(0, 0), Vector2(0.2, 0.05), Vector2(0.22, 0.12), Vector2(0.12, 0.22), Vector2(0, 0.24)]
	for x in [-0.65, -0.2, 0.3]: rund(v(x, 0.45, 2.15), brot, 9, BROT, 0.12)
	at = Transform3D(dreh(-0.22, -0.5, 0.12), v(1.55, 0, 1.75))   # Schieber mit Brot
	kiste(v(0, 1.3, 0), v(0.13, 2.6, 0.1), col(HELL)); kiste(v(0, 3.0, 0), v(0.95, 1.05, 0.09), col(HELL * 1.2)); rund(v(0, 2.95, 0.05), [Vector2(0.38, 0), Vector2(0.36, 0.12), Vector2(0.2, 0.22), Vector2(0, 0.24)], 12, BROT * 1.1, 0.1, Z_AUF)
	for s in [-1, 0, 1]: kiste(v(s * 0.16, 2.95 , 0.25), v(0.04, 0.4, 0.06), BROT * 0.5, dreh(0, 0, 0.5))
	at = Transform3D()
	zeichen("glut", v(0, 1.3, 2.1), 1.3); zeichen("flamme", v(0, 0.55, 1.8), 0.65); zeichen("rauch", v(0, 4.6, -0.1), 1.0); licht(0, 2.4); arbeit(-0.6, 2.75, 0, 1.5)
	if l > 1:
		var m := v(-2.6, 0, -0.75); var t := [Vector2(1.0, 0), Vector2(0.82, 1.4), Vector2(0.7, 2.8), Vector2(0.72, 3.9)]
		rund(m, t, 14, HELL * 0.7, 0.45); for y in [1.0, 2.6]: rund(m, [Vector2(0.93 - y * 0.08, y), Vector2(0.93 - y * 0.08, y + 0.1)], 14, EISEN)
		dachrund(m, [Vector2(0.95, 3.8), Vector2(0.65, 4.25), Vector2(0.3, 4.8), Vector2(0.03, 5.35)], DACH, 0.1, 0.45)
		rohr([m + v(0, 4.05, 0.3), m + v(0, 4.05, 1.12)], 0.1, 0.08, EISEN); meta["fluegel"] = m + v(0, 4.05, 1.12)
		fenster(m + v(0, 2.3, 0.74), 0.3, 0.45); for i in 3: sack(v(-2.9 + i * 0.5, 0, 0.75 + 0.15 * (i % 2)), 0.6)
		sack(v(-2.65, 0.5, 0.75), 0.55)
	if l > 2:
		hof(); kiste(v(2.4, 0.7, 1.9), v(0.8, 0.08, 1.7), col(HELL)); for z in [1.25, 2.55]: kiste(v(2.4, 0.33, z), v(0.6, 0.68, 0.12), col(HOLZ))
		for i in 8: rund(v(2.22 + 0.36 * (i % 2), 0.74, 1.3 + (i / 2) * 0.4), brot, 9, BROT, 0.2)
		fass(v(-1.6, 0, 2.9), 0.34, 0.85); sack(v(-2.4, 0, 2.7), 0.65); sack(v(2.6, 0, -0.5), 0.65)

func fluegel(_l: int) -> void:   # Windmühlenflügel, zerrissenes Tuch
	for i in 4:
		at = Transform3D(dreh(0, 0, i * PI / 2.0), Vector3.ZERO)
		kiste(v(0, 1.15, 0), v(0.09, 2.3, 0.07), col(HOLZ)); for y in 6: kiste(v(0.26, 0.55 + y * 0.33, 0), v(0.55, 0.045, 0.04), col(HOLZ))
		for y in 5: if (y + i) % 4 != 1: kiste(v(0.27, 0.72 + y * 0.33, 0.02), v(0.48, rnd(0.2, 0.31), 0.02), col(LEINEN * 0.8, 0.3), dreh(0, 0, rnd(-0.06, 0.06)))
	at = Transform3D(); rund(Vector3.ZERO, [Vector2(0.16, -0.06), Vector2(0.16, 0.08), Vector2(0, 0.16)], 8, EISEN, 0.1, Z_AUF)

## Heilerstube: das Haus trägt Pestmaske und Hut, die Augen glühen grün, der Schnabel ist das Vordach.
func heilerstube(l: int) -> void:
	schindeln(v(0, 0, -0.2), [Vector2(1.75, 0.1), Vector2(1.6, 0.9), Vector2(1.38, 1.9), Vector2(1.2, 2.6)], LEDER * 1.3, 0.42, 0.4)
	rund(v(0, 0, -0.2), [Vector2(1.7, 0), Vector2(1.55, 0.9), Vector2(1.33, 1.9), Vector2(1.15, 2.7)], 18, HOLZ, 0.15)
	rund(v(0, 0, -0.1), [Vector2(1.1, 2.45), Vector2(1.2, 2.8), Vector2(1.18, 3.4), Vector2(1.0, 3.95)], 18, BEIN * 0.62, 0.1)   # Kopf
	var krempe := [Vector2(1.72, 3.86), Vector2(1.45, 3.98), Vector2(1.08, 4.04)]
	rund(v(0, 0, -0.15), [Vector2(1.0, 3.8), Vector2(1.74, 3.78), Vector2(1.74, 3.88)], 24, HOLZ, 0.15)
	rund(v(0, 0, -0.15), krempe, 24, LEDER, 0.15)
	var krone := [Vector2(1.06, 4.0), Vector2(0.98, 4.5), Vector2(0.94, 4.95), Vector2(0.82, 5.05), Vector2(0.0, 4.92)]
	rund(v(0, 0, -0.15), krone, 20, LEDER, 0.18); rund(v(0, 0, -0.15), [Vector2(1.09, 4.04), Vector2(1.07, 4.27)], 20, ROT, 0.15)
	aschehaube(v(0, 0, -0.15), krempe, 0.07, 0.75); aschehaube(v(0, 0, -0.15), [Vector2(0.95, 4.9), Vector2(0.82, 5.07), Vector2(0.0, 4.96)], 0.09, 0.8)
	# Schnabel
	var s0 := [v(0, 2.95, 0.75), v(0, 2.92, 1.35), v(0, 2.72, 1.95), v(0, 2.35, 2.45), v(0, 1.95, 2.7)]
	rohr(s0, 0.62, 0.05, BEIN, 10, 0.1)
	for t in [0.18, 0.42, 0.62]: rohr([(s0[0] as Vector3).lerp(s0[2], t) , (s0[0] as Vector3).lerp(s0[2], t + 0.07)], 0.63 - 0.32 * t, 0.63 - 0.32 * (t + 0.07), LEDER, 10)
	for i in 6: kiste(v(0, 3.12 - i * i * 0.02, 1.02 + i * 0.22) + v(0, 0.30 - i * 0.065, 0), v(0.12, 0.05, 0.03), HOLZ)
	for s in [-1, 1]:   # Augen
		var b := Basis(UP, s * 0.75) * Z_AUF; var p := v(s * 0.72, 3.18, 0.86)
		rund(p, [Vector2(0.36, -0.1), Vector2(0.38, 0.12), Vector2(0.28, 0.16), Vector2(0.28, 0.08)], 14, EISEN, 0.1, b); rund(p, [Vector2(0.28, 0.09), Vector2(0.17, 0.15)], 14, Color(0.03, 0.34, 0.12, 0.6), 0.3, b); rund(p, [Vector2(0.17, 0.15), Vector2(0.09, 0.17)], 14, Color(0.06, 0.62, 0.22, 0.7), 0.2, b); rund(p, [Vector2(0.09, 0.17), Vector2(0, 0.18)], 14, Color(0.2, 1.0, 0.45, 0.8), 0.0, b)
	zeichen("kraut", v(0.85, 3.2, 1.1), 0.6); zeichen("kraut", v(-0.75, 3.2, 1.15), 0.5)
	tuer(v(0, 0, 1.42), 0.72, 1.6, dreh(-0.08, 0, 0)); fenster(v(1.5, 1.25, 0.2), 0.4, 0.5, dreh(0, 1.45, 0)); licht(0, 2.4); licht(2.2, 0.4, 1.7)
	rohr(bogen(v(0.95, 2.2, 1.1), v(1.75, 2.0, -0.5), v(0.35, -0.15, 0.35), 5), 0.025, 0.025, HELL, 4)
	for i in 5: rund(bogen(v(0.95, 2.2, 1.1), v(1.75, 2.0, -0.5), v(0.35, -0.15, 0.35), 5)[i] + v(0, -0.42, 0), [Vector2(0.15, 0), Vector2(0.12, 0.25), Vector2(0.03, 0.42)], 6, Color(0.10, 0.17, 0.07, 0), 0.4)
	arbeit(-1.2, 2.1, -0.6, 0.8); zeichen("rauch", v(-0.6, 5.1, -0.6), 0.6)
	if l > 1:   # Beete mit Leuchtkraut, Krankenzelt
		pultdach(v(-2.6, 0, -0.75), 1.7, 1.7, 1.9, 2.4); kiste(v(-2.6, 0.4, -0.75), v(0.8, 0.16, 1.5), col(HELL)); kiste(v(-2.6, 0.52, -0.6), v(0.76, 0.1, 1.15), LEINEN); kiste(v(-2.6, 0.56, -1.25), v(0.6, 0.16, 0.3), LEINEN * 1.2)
		beet(v(-2.5, 0, 1.4), 1.6, 0.7); beet(v(2.55, 0, 0.2), 0.7, 1.6)
	if l > 2:
		hof(); beet(v(2.3, 0, 2.3), 1.5, 0.75); zeichen("pollen", v(2.3, 0.5, 2.3), 0.6)
		for i in 4: rund(v(-3.0 + i * 0.42, 0, 2.7), [Vector2(0.12, 0), Vector2(0.2, 0.2), Vector2(0.14, 0.42), Vector2(0.08, 0.46), Vector2(0.11, 0.54)], 8, KRAUT if i % 2 else BEIN * 0.6, 0.1)

func beet(o: Vector3, w: float, d: float) -> void:   # Kasten mit leuchtenden Kräutern
	kiste(o + UP * 0.14, v(w, 0.28, d), HOLZ * 0.6); for s in [-1, 1]: kiste(o + v(0, 0.17, s * d * 0.5), v(w + 0.1, 0.34, 0.08), col(HELL)); kiste(o + v(s * w * 0.5, 0.17, 0), v(0.08, 0.34, d + 0.1), col(HELL))
	for i in int(w * d * 9.0):
		var p := o + v(rnd(-.42, .42) * w, 0.27, rnd(-.4, .4) * d); var h := rnd(0.25, 0.5)
		for k in 3: var a := rnd(0, TAU); rohr([p, p + v(cos(a) * 0.07, h * 0.6, sin(a) * 0.07), p + v(cos(a) * 0.2, h, sin(a) * 0.2)], 0.035, 0.012, Color(0.09, 0.19, 0.08, 0), 3)
		if i % 2 == 0: rund(p + UP * h * 0.85, [Vector2(0, 0), Vector2(0.075, 0.06), Vector2(0, 0.15)], 5, KRAUT, 0.2)

func gerippe(o: Vector3, n: int, w: float, h: float, tief: float) -> void:   # Gewächshaus aus Rippen
	for i in n:
		var z := (float(i) / maxf(n - 1, 1) - 0.5) * tief; var k := 1.0 - 0.25 * absf(float(i) / maxf(n - 1, 1) - 0.4)
		for s in [-1, 1]:
			rohr([o + v(s * w * 0.42, -0.05, z), o + v(s * w * 0.52, h * 0.4 * k, z), o + v(s * w * 0.42, h * 0.78 * k, z), o + v(s * w * 0.2, h * 0.97 * k, z), o + v(0, h * k, z)], 0.06, 0.12, BEIN, 7, 0.12)
		rund(o + v(0, h * k - 0.13, z - 0.16), [Vector2(0.15, 0), Vector2(0.21, 0.13), Vector2(0.15, 0.3)], 8, BEIN * 0.9, 0.12, Z_AUF)
		kiste(o + v(0, h * k + 0.18, z), v(0.09, 0.3, 0.12), BEIN * 0.85, dreh(-0.4, 0, 0), 0.5)

## Kräutergarten: Rippen eines Riesen als Gewächshaus. Ab Stufe 2 knorrige Bäume mit glühenden Früchten.
func kraeutergarten(l: int) -> void:
	meta["fuss"] = [Vector2(1.6, 1.5), 0.5]
	if l == 1:
		gerippe(v(0, 0, -0.1), 6, 3.2, 2.7, 3.0); for x in [-0.8, 0.8]: beet(v(x, 0, -0.1), 0.95, 2.6)
		zeichen("pollen", v(0, 0.8, 0), 0.8); zeichen("kraut", v(0, 0.7, 0.6), 1.0); arbeit(0, 1.9, 0.7, 0.9)
		return
	at = Transform3D(Basis(), v(-1.7, 0, -0.2)); gerippe(Vector3.ZERO, 5, 3.0, 2.8, 2.7); for x in [-0.75, 0.75]: beet(v(x, 0, 0), 0.9, 2.3)
	at = Transform3D()
	zeichen("pollen", v(-1.7, 0.8, 0), 0.8); zeichen("kraut", v(-1.7, 0.7, 0.8), 0.9)
	var orte := [v(1.3, 0, -0.9), v(2.7, 0, 0.3), v(1.0, 0, 1.4)]
	if l > 2: orte += [v(2.6, 0, 2.5), v(-1.2, 0, 2.8)]; hof(); fass(v(-2.8, 0, 2.6), 0.36, 0.85)
	for o in orte: obstbaum(o, rnd(0.85, 1.05))
	for p in [v(0.2, 0, 2.2), v(1.9, 0, 1.5)]:
		rund(p, [Vector2(0.25, 0), Vector2(0.34, 0.3), Vector2(0.28, 0.3)], 10, STROH * 0.7, 0.4); for i in 5: rund(p + v(rnd(-.17, .17), 0.24, rnd(-.17, .17)), [Vector2(0, 0), Vector2(0.1, 0.08), Vector2(0, 0.17)], 6, GLUT, 0.1)
	arbeit(-0.1, 2.0, -0.9, 0.8)

func obstbaum(o: Vector3, k: float) -> void:
	var w := v(rnd(-.15, .15), 1.0 * k, rnd(-.15, .15)); rohr([o, o + w * 0.5 + v(0.08, 0, 0), o + w], 0.2 * k, 0.13 * k, HOLZ, 7, 0.3, 0.12)
	for i in 3: var a := i * 2.1; rohr([o + UP * 0.2, o + v(cos(a) * 0.42, 0.02, sin(a) * 0.42)], 0.1, 0.03, HOLZ, 5)
	for i in 7:
		var a := i * 0.9 + rnd(-.2, .2); var d := v(cos(a), 0, sin(a)); var e := o + w + d * rnd(0.6, 0.95) * k + UP * rnd(0.35, 1.05) * k
		var ast := bogen(o + w, e, UP * 0.15 + d * 0.1, 4); rohr(ast, 0.08 * k, 0.02, HOLZ, 5, 0.3, 0.15)
		for q in 2: var f := e + v(rnd(-.4, .4), rnd(-0.05, 0.35), rnd(-.4, .4)) * k; rohr([ast[3], f], 0.03, 0.01, HOLZ, 3); if q == 0 and i % 2: _frucht(f)
		if i % 2 == 0: _frucht(e)

func _frucht(p: Vector3) -> void: rund(p + UP * -0.24, [Vector2(0, 0), Vector2(0.10, 0.05), Vector2(0.11, 0.12), Vector2(0.03, 0.2), Vector2(0, 0.22)], 7, Color(1.0, 0.36, 0.07, 0.6), 0.35)

## Werkstatt: Riesenhammer über dem Riesenamboss, Zahnräder an der Wand. Ab Stufe 2 Schmiede mit Esse.
func werkstatt(l: int) -> void:
	for x in [-1.6, 1.6]: for z in [-1.35, 0.1]: krumm(v(x, 0, z), v(x * 0.97, 2.35, z), 0.14)
	at = Transform3D(Basis(UP, PI / 2), v(0, 0, -0.65)); dach(Vector3.ZERO, 3.3, 2.15, 1.5, 1.35); at = Transform3D()
	for i in 13: kiste(v(-1.5 + i * 0.25, 1.1, -1.4), v(0.235, 2.2, 0.09), col(HOLZ * 1.3, 0.4))
	kiste(v(-0.3, 0.72, -1.0), v(2.0, 0.1, 0.55), col(HELL)); for x in [-1.1, 0.5]: kiste(v(x, 0.35, -1.0), v(0.12, 0.7, 0.45), col(HOLZ))
	rad(v(1.78, 1.35, -0.55), 0.85, 0.09, 12, X_AUF, HELL); rad(v(1.8, 0.62, 0.42), 0.42, 0.08, 8, X_AUF, EISEN * 1.3)
	# Amboss
	var o := v(0.1, 0, 1.05); kiste(o + UP * 0.2, v(1.1, 0.4, 0.75), EISEN); kiste(o + UP * 0.52, v(0.55, 0.35, 0.42), EISEN); kiste(o + UP * 0.84, v(1.25, 0.32, 0.62), EISEN * 1.5)
	rohr([o + v(0.6, 0.86, 0), o + v(0.95, 0.9, 0), o + v(1.25, 0.97, 0)], 0.26, 0.03, EISEN * 1.5, 8); kiste(o + v(0, 1.02, 0), v(0.7, 0.07, 0.16), Color(1.0, 0.4, 0.07, 0.8))
	# Hammer an der Wippe
	krumm(v(-1.35, 0, 0.75), v(-1.3, 2.6, 0.75), 0.16); krumm(v(-1.35, 0, 1.35), v(-1.3, 2.6, 1.35), 0.16); rohr([v(-1.3, 2.35, 0.55), v(-1.3, 2.35, 1.55)], 0.09, 0.09, EISEN)
	at = Transform3D(dreh(0, 0, 0.30), v(-1.3, 2.35, 1.05)); rohr([v(-0.7, 0, 0), v(1.65, 0, 0)], 0.13, 0.12, HELL * 1.2, 8)
	kiste(v(1.4, -0.1, 0), v(0.62, 1.15, 0.62), EISEN * 1.2); kiste(v(1.4, -0.72, 0), v(0.72, 0.2, 0.72), KLINGE * 0.8); kiste(v(1.4, 0.5, 0), v(0.72, 0.16, 0.72), EISEN * 1.5); at = Transform3D()
	zeichen("glut", o + v(0, 1.1, 0.1), 0.8); zeichen("funken", o + v(0, 1.15, 0.1), 0.5); licht(0.2, 1.9, 2.4); arbeit(0.3, 2.1, 0.1, 1.05)
	if l > 1:   # Esse
		var e := v(-2.6, 0, -0.7)
		for i in 26: var a := i * 2.4; var q := 0.2 * sqrt(i); hexp(e + v(cos(a) * q, 0, sin(a) * q) * 0.95, 0.22, (4.7 - q * 2.9) * rnd(0.9, 1.05), col(STEIN))
		kiste(e + v(0, 0.95, 0.93), v(0.72, 0.8, 0.5), Color(1.0, 0.32, 0.05, 0.85)); for s in [-1, 1]: hexp(e + v(s * 0.52, 0, 1.0), 0.23, 1.6, col(STEIN * 1.3)); kiste(e + v(0, 1.62, 1.02), v(1.45, 0.3, 0.55), col(STEIN * 1.5)); kiste(e + v(0, 0.35, 1.15), v(1.2, 0.35, 0.5), col(STEIN * 1.3))
		hexp(e + UP * 0.2, 0.3, 4.55, Color(1.0, 0.3, 0.05, 0.8)); zeichen("rauch", e + UP * 5.0, 1.2); zeichen("funken", e + UP * 4.8, 1.0); zeichen("glut", e + v(0, 1.0, 1.5), 1.5); zeichen("flamme", e + v(0, 0.6, 1.2), 0.65)
		holzkiste(v(2.6, 0, -0.9), 0.75, 0.2); fass(v(2.5, 0, 0.1), 0.38, 0.85)
	if l > 2:
		hof(); rad(v(2.75, 0.75, 1.5), 0.72, 0.08, 10, dreh(0, 0.2, 0) * Z_AUF * dreh(0.2, 0, 0), HELL)
		kiste(v(-2.4, 0.95, 2.6), v(1.9, 0.1, 0.1), col(HOLZ)); for x in [-3.2, -1.6]: krumm(v(x, 0, 2.6), v(x, 1.1, 2.6), 0.07)
		for i in 5:   # Schwerter im Ständer
			at = Transform3D(dreh(0.22, 0, 0), v(-3.05 + i * 0.32, 0.05, 2.35)); kiste(v(0, 0.62, 0), v(0.09, 1.05, 0.03), KLINGE * 1.2); kiste(v(0, 1.17, 0), v(0.3, 0.06, 0.07), EISEN); kiste(v(0, 1.32, 0), v(0.055, 0.26, 0.055), ROT)
		at = Transform3D(); fass(v(1.2, 0, 2.95), 0.34, 0.8)

## Zimmerei: haushohes Kreissägeblatt frisst sich durch einen Riesenstamm.
func blatt(o: Vector3, ra: float, z: int, b: Basis) -> void:
	for s in [-1, 1]:
		var bb := b if s > 0 else b * Basis(Vector3.RIGHT, PI)
		rund(o, [Vector2(ra, 0.03), Vector2(ra * 0.72, 0.035)], 28, KLINGE * 1.25, 0.12, bb); rund(o, [Vector2(ra * 0.72, 0.035), Vector2(ra * 0.3, 0.04)], 28, KLINGE * 0.75, 0.2, bb); rund(o, [Vector2(ra * 0.3, 0.04), Vector2(ra * 0.3, 0.12), Vector2(0, 0.14)], 12, EISEN, 0.1, bb)
	for i in z:
		var q := b * dreh(0, i * TAU / z, 0); var t := ra * 5.2 / z
		for s in [-1, 1]: flaeche(o + q * v(ra * 0.98, s * 0.03, -t * 0.6), o + q * v(ra * 0.98, s * 0.03, t * 0.6), o + q * v(ra + t * 0.9, 0, t * 0.7), o + q * v(ra + t * 0.9, 0, t * 0.68), KLINGE * 1.5, q * v(0, s, 0))

func zimmerei(l: int) -> void:
	at = Transform3D(Basis(UP, PI / 2), v(0, 0, -1.0)); dach(Vector3.ZERO, 3.2, 2.35, 1.3, 1.1); at = Transform3D()
	for x in [-1.5, 1.5]: for z in [-1.6, -0.35]: krumm(v(x, 0, z), v(x, 2.5, z), 0.14)
	for i in 12: kiste(v(-1.4 + i * 0.255, 1.15, -1.65), v(0.24, 2.3, 0.08), col(HELL * 0.7, 0.4))
	blatt(v(0.25, 1.75, 0.75), 1.5, 22, Z_AUF)
	stamm(v(-1.85, 1.0, 0.72), v(0.55, 1.0, 0.72), 0.42); for s in [-1, 1]: kiste(v(1.15, 1.0 + s * 0.02, 0.72 + s * 0.24), v(1.4, 0.72, 0.34), col(SCHNITT), dreh(0, -s * 0.09, 0))
	for x in [-1.4, 1.3]:
		for s in [-1, 1]: krumm(v(x, 0, 0.72 + s * 0.55), v(x, 0.62, 0.72 + s * 0.3), 0.09)
		kiste(v(x, 0.55, 0.72), v(0.16, 0.14, 1.0), col(HOLZ))
	rad(v(0.25, 1.75, -0.1), 0.5, 0.07, 8, Z_AUF, EISEN); rohr([v(0.25, 1.75, -0.5), v(0.25, 1.75, 1.0)], 0.08, 0.08, EISEN)
	for i in 30: kiste(v(rnd(-.6, 1.2), 0.03, 0.8 + rnd(-.5, .8)), v(0.13, 0.05, 0.1), col(SCHNITT), dreh(0, rnd(0, 3), 0))   # Späne
	rund(v(0.3, 0, 0.95), [Vector2(0.6, 0), Vector2(0.35, 0.2), Vector2(0, 0.32)], 10, SCHNITT * 0.9, 0.2)
	licht(0, 1.9, 2.2); arbeit(-0.9, 1.95, -0.3, 0.8); zeichen("spaene", v(0.45, 1.0, 0.95), 0.6)
	if l > 1:
		pultdach(v(-2.65, 0, -0.7), 1.6, 1.9, 1.7, 2.3); for i in 6: kiste(v(-2.65, 0.1 + i * 0.15, -0.6), v(1.05, 0.11, 1.7), col(SCHNITT * 0.9), dreh(0, rnd(-.06, .06), 0));
		stapel(v(2.4, 0, -0.7), 3, 1.7)
	if l > 2:
		hof(); at = Transform3D(dreh(-0.28, 0.5, 0), v(2.6, 0.62, 1.9)); blatt(Vector3.ZERO, 0.68, 16, Z_AUF); at = Transform3D()
		stapel(v(-2.5, 0, 2.6), 3, 1.5, 0.17, true); for i in 4: kiste(v(1.5, 0.08 + i * 0.13, 2.9), v(1.5, 0.1, 0.6), col(SCHNITT * 0.9), dreh(0, rnd(-.08, .08), 0))

## Eisenmine: ein Maul aus Basalt mit Zähnen, darüber glühende Augen und der Förderturm.
func eisenmine(l: int) -> void:
	for i in 95:
		var a := i * 2.39996; var q := 0.215 * sqrt(i); var p := v(cos(a) * q * 0.95, 0, -0.85 + sin(a) * q * 0.72)
		if absf(p.x) < 0.85 and p.z > -0.6: continue
		hexp(p, 0.235, maxf(0.25, (3.0 - 0.62 * q * q * 0.75) * rnd(0.85, 1.1)), col(STEIN * 0.85, 0.3))
	for i in 7: var x := (i - 3) * 0.3; hexp(v(x, 1.85 + 0.12 * absf(x), -0.25), 0.21, rnd(0.6, 0.95), col(STEIN))
	kiste(v(0, 0.85, -0.45), v(1.7, 1.9, 0.1), HOLZ * 0.15); kiste(v(0, 0.18, -0.4), v(1.4, 0.36, 0.1), Color(1.0, 0.25, 0.04, 0.45))
	for i in 7:   # Zähne
		var x := (i - 3) * 0.27; var h := 0.62 if i in [0, 6] else rnd(0.3, 0.45)
		rund(v(x, 1.95, 0.1), [Vector2(0.0, -h), Vector2(0.09, -h * 0.4), Vector2(0.125, 0.05)], 7, BEIN, 0.1); if absf(x) > 0.5: rund(v(x * 1.05, 0, 0.18), [Vector2(0.13, 0), Vector2(0.09, h * 0.6), Vector2(0, h)], 7, BEIN, 0.1)
	for s in [-1, 1]:   # Augen
		at = Transform3D(dreh(-0.3, 0, s * 0.45), v(s * 0.62, 2.5, 0.02)); kiste(Vector3.ZERO, v(0.52, 0.17, 0.1), GLUT); kiste(v(0, 0.16, 0.06), v(0.75, 0.18, 0.28), col(STEIN * 1.2)); at = Transform3D()
		zeichen("glut", v(s * 0.62, 2.5, 0.25), 0.55)
	# Förderturm
	for s in [-1, 1]: krumm(v(s * 0.8, 1.6, -1.8), v(s * 0.16, 4.6, -1.1), 0.12, HOLZ, 0.03); krumm(v(s * 0.75, 1.9, -0.5), v(s * 0.16, 4.6, -1.0), 0.12, HOLZ, 0.03)
	for y in [2.9, 3.7]: kiste(v(0, y, -1.0), v(1.5 - (y - 1.6) * 0.42, 0.1, 0.5), col(HOLZ))
	rad(v(0, 4.75, -1.0), 0.62, 0.06, 0, X_AUF, EISEN * 1.4); rohr([v(0, 5.3, -0.85), v(0, 1.4, 0.3)], 0.025, 0.025, HELL, 4)
	for s in [-1, 1]: kiste(v(s * 0.32, 0.05, 1.0), v(0.07, 0.07, 2.6), EISEN * 1.5)
	for i in 6: kiste(v(0, 0.02, 0.0 + i * 0.42), v(1.0, 0.06, 0.16), col(HOLZ))
	lore(v(0, 0, 1.35)); arbeit(1.3, 1.9, 0.5, 0.2); licht(0, 1.0, 2.6)
	if l > 1: erzhaufen(v(-2.6, 0, 0.9), 0.85); pultdach(v(-2.6, 0, -0.9), 1.6, 1.7, 1.8, 2.4); holzkiste(v(-2.9, 0, -1.0), 0.65, 0.2); holzkiste(v(-2.2, 0, -0.8), 0.55, 0.6); erzhaufen(v(2.9, 0, -0.7), 0.75)
	if l > 2: hof(); at = Transform3D(Basis(UP, 0.7), v(2.4, 0, 2.3)); lore(Vector3.ZERO); at = Transform3D(); erzhaufen(v(-2.4, 0, 2.6), 0.7); fass(v(1.2, 0, 2.95), 0.33, 0.8)

func erzhaufen(o: Vector3, k: float) -> void:
	for i in 26:
		var a := i * 2.4; var q := 0.19 * sqrt(i) * k; var p := o + v(cos(a) * q, maxf(0.05, (0.62 - q * 0.62) * k), sin(a) * q)
		kiste(p, Vector3.ONE * rnd(0.2, 0.36) * k, Color(1.0, 0.33, 0.07, rnd(0.25, 0.6)) if i % 4 == 0 else col(EISEN * 1.1, 0.4), dreh(rnd(0, 3), rnd(0, 3), rnd(0, 3)))

func lore(o: Vector3) -> void:
	kiste(o + UP * 0.55, v(0.95, 0.6, 1.1), EISEN * 0.9, Basis(Vector3(1, 0, 0), PI), 0.8); for y in [0.32, 0.82]: kiste(o + UP * y, v(1.0, 0.08, 1.15) if y > 0.5 else v(0.82, 0.08, 0.95), EISEN * 1.6)
	for x in [-1, 1]: for z in [-0.32, 0.32]: rad(o + v(x * 0.42, 0.2, z), 0.17, 0.04, 0, X_AUF, EISEN)
	for i in 14: kiste(o + v(rnd(-.32, .32), 0.92 + rnd(0, .14), rnd(-.4, .4)), Vector3.ONE * rnd(0.18, 0.3), Color(1.0, 0.33, 0.07, rnd(0.3, 0.7)) if i % 3 == 0 else col(EISEN), dreh(rnd(0, 3), rnd(0, 3), 0))

## Köhlerei: haushoher Meiler aus Stämmen, die Glut leuchtet durch die Ritzen.
func meiler(o: Vector3, k: float) -> void:
	rund(o, [Vector2(1.7, 0), Vector2(1.45, 0.8), Vector2(0.95, 1.75), Vector2(0.35, 2.5), Vector2(0.2, 2.6)].map(func(p): return p * k), 16, Color(1.0, 0.33, 0.07, 0.6), 0.3)
	for ring in 3:
		var n: int = [34, 26, 14][ring]
		for i in n:
			var a: float = (i + 0.5 * ring) * TAU / n + rnd(-.03, .03); var d := v(cos(a), 0, sin(a)); var q: Array = [[1.92, 0.0, 1.38, 1.15], [1.5, 0.85, 0.85, 2.05], [0.95, 1.7, 0.3, 2.85]][ring]
			if ring == 0 and absf(a - PI / 2) < 0.3: continue
			stamm(o + (d * q[0] + UP * q[1]) * k, o + (d * q[2] + UP * (q[3] + rnd(-.1, .15))) * k, 0.155 * k * rnd(0.85, 1.05), HOLZ * 1.1)
	aschehaube(o, [Vector2(1.45, 1.15), Vector2(1.12, 1.85), Vector2(0.62, 2.55), Vector2(0.32, 2.85)].map(func(p): return p * k), 0.11 * k, 0.55)
	rund(o + UP * 2.7 * k, [Vector2(0.34, 0), Vector2(0.4, 0.2), Vector2(0.24, 0.22), Vector2(0.2, 0.05)].map(func(p): return p * k), 10, EISEN); zeichen("qualm", o + UP * 3.0 * k, k); zeichen("glut", o + UP * 2.8 * k, 0.8 * k)

func koehlerei(l: int) -> void:
	meiler(v(0, 0, -0.15), 1.0); kiste(v(0, 0.55, 1.35), v(0.75, 1.0, 0.3), Color(1.0, 0.32, 0.05, 0.85)); for s in [-1, 1]: hexp(v(s * 0.5, 0, 1.5), 0.2, 1.15, col(STEIN * 1.2)); kiste(v(0, 1.18, 1.5), v(1.35, 0.22, 0.42), col(STEIN * 1.4))
	zeichen("glut", v(0, 0.6, 1.8), 1.3); zeichen("flamme", v(0, 0.12, 1.55), 0.55); licht(0, 2.2, 2.2); arbeit(0.6, 2.4, 0, 1.4)
	for s in [-1, 1]: rohr([v(1.45 + s * 0.17, 0, 1.2), v(0.62 + s * 0.12, 2.35, 0.42)], 0.045, 0.045, HELL, 5)
	for i in 7: var t := (i + 0.7) / 7.6; kiste(v(1.45, 0, 1.2).lerp(v(0.62, 2.35, 0.42), t), v(0.36, 0.05, 0.05), col(HELL))
	if l > 1: meiler(v(-2.55, 0, -0.7), 0.52); kohle(v(2.6, 0, -0.3), 0.75); stapel(v(-2.6, 0, 1.3), 3, 1.1)
	if l > 2: hof(); meiler(v(2.55, 0, 2.2), 0.42); kohle(v(-2.6, 0, 2.8), 0.6); for i in 3: sack(v(0.8 + i * 0.4, 0, 3.0), 0.55, LEDER)

func kohle(o: Vector3, k: float) -> void:
	for i in 34: var a := i * 2.4; var q := 0.17 * sqrt(i) * k; kiste(o + v(cos(a) * q, maxf(0.04, (0.6 - q * 0.65) * k), sin(a) * q), Vector3.ONE * rnd(0.18, 0.3) * k, col(HOLZ * 0.45, 0.4), dreh(rnd(0, 3), rnd(0, 3), 0))

## Festplatz: ein Weidenriese mit Geweih, Glut in der Brust, Laternen in den Händen.
func festplatz(l: int) -> void:
	meta["fuss"] = [Vector2(0.8, 0.5), 3.0]
	var weide := func(pts: Array, a: float, b: float) -> void:
		rohr(pts, a * 0.82, b * 0.82, Color(1.0, 0.27, 0.04, 0.32), 7, 0.6)
		for i in 11: var q := i * TAU / 11.0; rohr(pts.map(func(p): var t := float(pts.find(p)) / (pts.size() - 1); return p + v(cos(q + t * 1.8), 0.25 * sin(q), sin(q + t * 1.8)) * lerpf(a, b, t)), 0.075, 0.06, HELL * 0.8, 4, 0.4)
	for s in [-1, 1]:
		weide.call([v(s * 0.62, 0, 0.1), v(s * 0.55, 0.9, 0), v(s * 0.3, 1.9, -0.1)], 0.3, 0.3)
		weide.call([v(s * 0.55, 3.35, -0.1), v(s * 1.2, 3.55, 0.05), v(s * 1.6, 4.35, 0.25)], 0.24, 0.15); laterne(v(s * 1.62, 4.25, 0.35), 1.35, 3.0)
		var g := [v(s * 0.2, 4.75, -0.1), v(s * 0.55, 5.1, -0.15), v(s * 0.75, 5.5, -0.1), v(s * 0.62, 5.95, 0.0)]; rohr(g, 0.09, 0.02, BEIN, 6)
		for q in [[1, v(s * 0.35, 0.3, 0.2)], [2, v(s * 0.38, 0.18, 0.1)], [2, v(-s * 0.2, 0.35, 0.15)]]: rohr([g[q[0]], (g[q[0]] as Vector3) + q[1]], 0.055, 0.012, BEIN, 5)
	weide.call([v(0, 1.8, -0.1), v(0, 2.6, -0.1), v(0, 3.5, -0.1)], 0.52, 0.72); weide.call([v(0, 3.6, -0.1), v(0, 3.85, -0.05)], 0.25, 0.25)
	rund(v(0, 3.8, 0), [Vector2(0.18, 0), Vector2(0.4, 0.3), Vector2(0.42, 0.65), Vector2(0.28, 0.95), Vector2(0, 1.05)], 10, HELL * 0.7, 0.45)
	for s in [-1, 1]: kiste(v(s * 0.17, 4.35, 0.38), v(0.16, 0.1, 0.1), GLUT, dreh(0, s * 0.3, s * 0.35))
	kiste(v(0, 4.08, 0.36), v(0.34, 0.07, 0.1), GLUT)
	zeichen("glut", v(0, 2.9, 0.6), 1.4); zeichen("funken", v(0, 3.4, 0), 1.2); steinring(Vector3.ZERO, 1.3, 0.25, 16); arbeit(1.0, 2.0, 0, 0)
	for i in 5: for s in [-1, 1]: kiste(v(s * (0.3 + 0.1 * i), 3.35 - 0.28 * i, 0.72 - 0.02 * i), v(0.09, 0.4, 0.03), ROT, dreh(0, 0, s * rnd(0.1, 0.5)))
	if l > 1: tisch(v(-2.3, 0, 1.35), 2.0, false); rund(v(2.45, 0, -0.3), [Vector2(0.7, 0), Vector2(0.78, 0.45), Vector2(0.72, 0.9), Vector2(0.0, 0.92)], 16, LEINEN, 0.08); rund(v(2.45, 0, -0.3), [Vector2(0.74, 0.02), Vector2(0.81, 0.45), Vector2(0.75, 0.84)], 16, ROT * 0.8, 0.3); fass(v(-2.9, 0, -0.4), 0.42, 1.0); fass(v(-2.1, 0, -0.8), 0.42, 1.0)
	if l > 2:
		hof(3.45); tisch(v(2.1, 0, 2.6), 2.0, false); for x in [-3.2, 3.2]: krumm(v(x, 0, 2.95), v(x * 0.98, 2.7, 2.95), 0.08)
		var seil := bogen(v(-3.14, 2.65, 2.95), v(3.14, 2.65, 2.95), v(0, -0.45, 0), 10); rohr(seil, 0.02, 0.02, HELL, 4)
		for i in range(1, 10):
			if i % 3 == 0: laterne(seil[i], 0.8, 1.8)
			else: kiste((seil[i] as Vector3) + UP * -0.2, v(0.26, 0.36, 0.02), ROT if i % 2 else LEINEN, Basis(), 1.0)

## Altar gegen den Wahnsinn: Glutring zwischen Hörnern über der Opferplatte, je Stufe größer.
func altar(l: int) -> void:
	meta["fuss"] = [[Vector2(0.7, 0.3), 0.9], [Vector2(1.1, 0.5), 1.4], [Vector2(1.5, 0.9), 1.6]][l - 1]
	var k: float = [0.62, 0.9, 1.05][l - 1]; var y0: float = [0.0, 0.18, 0.5][l - 1]
	if l > 1: for i in (30 if l == 2 else 60): var a := i * 2.39996; var q := 0.215 * sqrt(i); if q < (1.15 if l == 2 else 1.72): hexp(v(cos(a) * q, 0, sin(a) * q * 0.85), 0.24, (y0 if q < 1.15 else y0 * 0.5) * rnd(0.92, 1.05), col(STEIN))
	at = Transform3D(Basis().scaled(Vector3.ONE * k), v(0, y0, 0))
	for s in [-1, 1]:
		rohr([v(s * 0.62, 0, -0.25), v(s * 1.05, 0.7, -0.3), v(s * 1.15, 1.5, -0.3), v(s * 0.85, 2.3, -0.25), v(s * 0.4, 2.85, -0.2)], 0.24, 0.03, STEIN * 0.9, 8, 0.2, 0.05)
		for q in 3: rohr([v(s * (0.98 + 0.09 * q), 0.55 + q * 0.4, -0.3), v(s * (0.99 + 0.09 * q), 0.63 + q * 0.4, -0.3)], 0.23 - 0.02 * q, 0.23 - 0.02 * q, ROT, 8)
	var ring := []; for i in 21: var a := i * TAU / 20.0; ring.append(v(cos(a) * 0.55, 1.75 + sin(a) * 0.55, -0.25))
	rohr(ring, 0.075, 0.075, Color(1.0, 0.26, 0.04, 0.8), 6, 0.3); for i in 8: var a := i * TAU / 8.0 + 0.2; kiste(v(cos(a) * 0.55, 1.75 + sin(a) * 0.55, -0.25), v(0.17, 0.2, 0.2), EISEN, dreh(0, 0, a))
	kiste(v(0, 0.35, 0.05), v(0.85, 0.7, 0.5), col(STEIN)); kiste(v(0, 0.78, 0.05), v(1.45, 0.18, 0.78), col(STEIN * 1.4)); kiste(v(0, 0.72, 0.45), v(0.42, 0.5, 0.03), ROT, Basis(), 1.0)
	for i in 7: kerze(v(-0.6 + i * 0.2, 0.87, 0.05 + 0.22 * (i % 2) - 0.08), rnd(0.08, 0.32))
	rund(v(0, 0.87, -0.1), [Vector2(0.12, 0), Vector2(0.24, 0.12), Vector2(0.2, 0.12)], 10, EISEN); at = Transform3D()
	zeichen("glut", v(0, y0 + 1.75 * k, 0.1), 0.9 * k); zeichen("glut", v(0, y0 + 1.0 * k, 0.3), 0.7 * k)
	for i in [0, 7, 14][l - 1]: var a: float = i * 2.4 + 0.3; var q: float = 0.95 if l == 2 else 1.45 - 0.2 * (i % 2); if absf(cos(a)) > 0.35: kerze(v(cos(a) * q, y0 * (1.0 if q < 1.15 else 0.5), absf(sin(a)) * q * 0.85), rnd(0.1, 0.3))
	if l > 2: for s in [-1, 1]: krumm(v(s * 1.75, 0, 0.6), v(s * 1.8, 2.5, 0.6), 0.09); kiste(v(s * 1.65, 2.45, 0.6), v(0.5, 0.08, 0.08), col(HOLZ)); laterne(v(s * 1.5, 2.42, 0.6), 1.1)

# --- Ställe: Schuppen hinten (z −2 … −0,5), Pferch davor (pen_size in building_model.gd) ---
func pferch(l: int) -> void:
	var p: float = [1.8, 2.6, 3.3][l - 1]
	for s in [-1, 1]: zaun(v(s * p, 0, -0.4), v(s * p, 0, p))
	zaun(v(-p, 0, p), v(-0.55, 0, p)); zaun(v(0.55, 0, p), v(p, 0, p))
	for s in [-1, 1]: krumm(v(s * 0.55, 0, p), v(s * 0.55, 1.25, p), 0.09)

func schuppen(h: float, hr: float) -> void:   # offener Stall, First quer
	for i in 14: kiste(v(-1.63 + i * 0.25, h * 0.5, -1.85), v(0.235, h, 0.08), col(HOLZ * 1.4, 0.4))
	for s in [-1, 1]: for i in 5: kiste(v(s * 1.7, h * 0.5, -1.8 + i * 0.25), v(0.08, h, 0.235), col(HOLZ * 1.4, 0.4))
	for x in [-1.65, -0.55, 0.55, 1.65]: krumm(v(x, 0, -0.55), v(x, h + 0.1, -0.55), 0.12)
	kiste(v(0, h * 0.4, -1.2), v(3.2, h * 0.8, 0.9), HOLZ * 0.3); rund(v(-1.1, 0, -0.85), [Vector2(0.45, 0), Vector2(0.38, 0.3), Vector2(0, 0.45)], 9, STROH, 0.3)
	at = Transform3D(Basis(UP, PI / 2), v(0, 0, -1.2)); dach(Vector3.ZERO, 2.9, h, hr, 1.05); at = Transform3D(); licht(0, 0.3, 2.4)
	arbeit(0.0, 0.4, -0.6, -0.8)

func heu(o: Vector3, k: float) -> void:
	rund(o + UP * k * 0.5 + v(-k * 0.45, 0, 0), [Vector2(0, 0), Vector2(k * 0.5, 0.001), Vector2(k * 0.52, k * 0.45), Vector2(k * 0.5, k * 0.9), Vector2(k * 0.25, k * 0.91), Vector2(0, k * 0.9)], 14, STROH, 0.35, Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)))

func stall(_l: int) -> void: schuppen(1.7, 1.1); pferch(1); heu(v(1.1, 0, 0.6), 0.8)

func rinderstall(l: int) -> void:   # Riesenschädel mit Hörnern auf dem Dach
	schuppen(1.8, 1.1); pferch(l)
	at = Transform3D(dreh(-0.25, 0, 0), v(0, 2.55, -0.5))
	rund(Vector3.ZERO, [Vector2(0.12, -0.75), Vector2(0.26, -0.7), Vector2(0.24, -0.2), Vector2(0.42, 0.15), Vector2(0.45, 0.4), Vector2(0.3, 0.6), Vector2(0, 0.66)], 10, BEIN, 0.08)
	for s in [-1, 1]:
		kiste(v(s * 0.22, 0.12, 0.36), v(0.2, 0.16, 0.12), GLUT, dreh(0, s * 0.4, s * 0.4)); kiste(v(s * 0.08, -0.55, 0.24), v(0.06, 0.14, 0.04), HOLZ)
		rohr([v(s * 0.3, 0.42, 0), v(s * 0.9, 0.55, 0.02), v(s * 1.4, 0.9, 0.12), v(s * 1.5, 1.45, 0.25), v(s * 1.3, 1.85, 0.4)], 0.2, 0.02, BEIN * 0.75, 9, 0.12)
	at = Transform3D(); zeichen("glut", v(0, 2.7, 0.1), 0.35); trog(v(-0.9, 0, 0.9), 1.2)
	for i in l: heu(v([1.1, -1.7, 2.3][i], 0, [0.5, 1.6, 2.2][i]), 0.85)

func trog(o: Vector3, w: float) -> void:
	stamm(o + v(-w * 0.5, 0.26, 0), o + v(w * 0.5, 0.26, 0), 0.24, HELL * 0.7); kiste(o + v(0, 0.46, 0), v(w * 0.85, 0.08, 0.28), HOLZ * 0.3)

func schafstall(l: int) -> void:   # Widderhörner, Wollballen
	schuppen(1.6, 1.0); pferch(l)
	at = Transform3D(dreh(-0.25, 0, 0), v(0, 2.4, -0.5))
	rund(Vector3.ZERO, [Vector2(0.1, -0.6), Vector2(0.2, -0.55), Vector2(0.3, 0.0), Vector2(0.36, 0.3), Vector2(0.2, 0.5), Vector2(0, 0.52)], 10, BEIN, 0.08)
	for s in [-1, 1]:
		kiste(v(s * 0.18, 0.12, 0.27), v(0.16, 0.12, 0.1), GLUT, dreh(0, s * 0.4, s * 0.4)); var sp := []
		for i in 17: var t := i / 16.0; var a := 1.9 - t * 7.6; var q := 0.62 - 0.4 * t; sp.append(v(s * (0.62 + cos(a) * q * 0.85 + t * 0.45), 0.12 + sin(a) * q, 0.05 + t * 0.35))
		rohr(sp, 0.22, 0.03, BEIN * 0.7, 8, 0.25, 0.08)
	at = Transform3D(); zeichen("glut", v(0, 2.5, 0.0), 0.3); trog(v(0.8, 0, 0.8), 1.1)
	for i in l * 2: wolle(v([-1.2, -0.75, 2.0, 2.05, -2.6, -2.5][i], 0, [0.2, 0.35, 0.4, 1.0, 2.2, 2.75][i]), rnd(0.55, 0.75))

func wolle(o: Vector3, k: float) -> void:
	for i in 7: var a := i * 2.4; var q := 0.0 if i == 0 else 0.3 * k; rund(o + v(cos(a) * q, (0.3 if i == 0 else 0.05) * k, sin(a) * q), [Vector2(0.1, 0), Vector2(0.38, 0.2), Vector2(0.36, 0.42), Vector2(0.15, 0.6), Vector2(0, 0.62)].map(func(p): return p * k), 9, BEIN * 0.95, 0.12)

func schweinestall(l: int) -> void:   # Koben in liegenden Fässern, Hauer und Schlammgrube
	for i in 3:
		var x := (i - 1) * 1.18; fass(v(x, 0.62, -1.95), 0.62, 1.55, Z_AUF); scheibe(v(x, 0.6, -0.38), 0.4, 12, HOLZ * 0.2, Z_AUF); rund(v(x, 0.62, -0.4), [Vector2(0.4, 0), Vector2(0.5, 0.05), Vector2(0.4, 0.1)], 14, HELL, 0.3, Z_AUF)
	fass(v(-0.59, 1.62, -1.85), 0.56, 1.4, Z_AUF); fass(v(0.59, 1.62, -1.85), 0.56, 1.4, Z_AUF)
	at = Transform3D(dreh(-0.15, 0, 0), v(0, 2.55, -0.75))   # Eberschädel obenauf
	rund(Vector3.ZERO, [Vector2(0.0, -0.72), Vector2(0.27, -0.70), Vector2(0.29, -0.6), Vector2(0.21, -0.45), Vector2(0.28, 0.0), Vector2(0.42, 0.35), Vector2(0.3, 0.6), Vector2(0, 0.66)], 10, BEIN, 0.08, dreh(-0.5, 0, 0))
	for s in [-1, 1]: rohr([v(s * 0.2, -0.45, 0.32), v(s * 0.5, -0.35, 0.45), v(s * 0.62, 0.05, 0.5), v(s * 0.5, 0.35, 0.45)], 0.1, 0.015, BEIN * 1.1, 7); kiste(v(s * 0.2, 0.22, 0.3), v(0.15, 0.1, 0.12), GLUT, dreh(0, 0, s * 0.4)); kiste(v(s * 0.52, 0.42, -0.05), v(0.5, 0.26, 0.07), LEDER, dreh(0, 0, -s * 0.55), 0.5)
	at = Transform3D(); zeichen("glut", v(0, 2.7, -0.3), 0.3); pferch(l); licht(0, 0.3, 2.2); arbeit(-1.0, 0.6, -0.4, 0.9)
	var p := v(0.7, 0, 0.75) * (0.7 + 0.35 * l); rund(p, [Vector2(0.75, 0.0), Vector2(0.65, 0.12), Vector2(0.5, 0.05), Vector2(0, 0.05)].map(func(q): return q * (0.8 + 0.2 * l)), 16, LEDER * 0.6, 0.3); trog(v(-1.0, 0, 1.2 + 0.3 * l), 1.0); zeichen("dunst", p + UP * 0.3, 0.7)
	if l > 2: fass(v(2.7, 0, 0.2), 0.36, 0.85); heu(v(-2.5, 0, 2.6), 0.75)

func huehnerstall(l: int) -> void:   # Hütte auf Hühnerbeinen mit Nest auf dem Dach
	for s in [-1, 1]:
		var f := v(s * 0.75, 0, -0.75); rohr([v(s * 0.6, 1.75, -1.2), v(s * 0.85, 1.15, -1.55), v(s * 0.75, 0.25, -0.95), f + UP * 0.1], 0.24, 0.12, Color(0.19, 0.125, 0.06, 0), 8, 0.25, 0.1)
		for a in [-0.6, 0.0, 0.6]: rohr([f + UP * 0.12, f + v(sin(a) * 0.45, 0.14, cos(a) * 0.45), f + v(sin(a) * 0.8, 0.0, cos(a) * 0.8)], 0.11, 0.03, Color(0.19, 0.125, 0.06, 0), 6, 0.2, 0.1)
		rohr([f + UP * 0.12, f + v(0, 0.05, -0.5)], 0.1, 0.03, Color(0.19, 0.125, 0.06, 0), 6)
	kiste(v(0, 1.7, -1.2), v(2.3, 0.14, 1.6), col(HOLZ * 1.2)); at = Transform3D(Basis(), v(0, 1.62, -1.2)); _koerper(Vector3.ZERO, 1.7, 1.25, 0.95, 1.3, false, false); at = Transform3D()
	rund(v(0, 2.45, -0.52), [Vector2(0.27, 0.0), Vector2(0.34, 0.06), Vector2(0.27, 0.1)], 12, HELL, 0.2, Z_AUF); scheibe(v(0, 2.45, -0.49), 0.27, 12, LICHT, Z_AUF)
	for s in [-1, 1]: kiste(v(s * 0.16, 1.05, 0.05), v(0.06, 0.06, 2.0), col(HELL), dreh(0.82, 0, 0));
	for i in 7: kiste(v(0, 0.35 + i * 0.21, 0.72 - i * 0.195), v(0.5, 0.05, 0.08), col(HELL))
	rund(v(0, 3.75, -1.2), [Vector2(0.3, 0), Vector2(0.62, 0.22), Vector2(0.72, 0.42), Vector2(0.5, 0.36), Vector2(0, 0.25)], 14, STROH * 0.8, 0.5)
	for i in 18: var a := i * TAU / 18.0; kiste(v(cos(a) * 0.62, 4.08, -1.2 + sin(a) * 0.62), v(0.62, 0.04, 0.04), col(STROH, 0.4), dreh(0, -a + 1.2 + rnd(-.4, .4), rnd(-.3, .3)))
	for p in [v(-0.22, 4.05, -1.1), v(0.24, 4.05, -1.05), v(0.02, 4.08, -1.4)]: rund(p, [Vector2(0.0, 0), Vector2(0.17, 0.12), Vector2(0.19, 0.26), Vector2(0.1, 0.46), Vector2(0, 0.5)], 10, BEIN * 1.15, 0.05)
	pferch(l); licht(0, 0.3, 2.2); arbeit(-0.9, 0.8, 0.1, 0.0)
	for i in l: var q := v([1.2, -1.9, 2.4][i], 0, [0.9, 1.6, 2.3][i]); rund(q, [Vector2(0.25, 0), Vector2(0.42, 0.18), Vector2(0.32, 0.2), Vector2(0, 0.12)], 12, STROH, 0.4); for e in 3: rund(q + v(cos(e * 2.1) * 0.13, 0.12, sin(e * 2.1) * 0.13), [Vector2(0, 0), Vector2(0.075, 0.06), Vector2(0, 0.2)], 7, BEIN * 1.15, 0.05)

## Farm: ein Heuhaufen so groß wie eine Scheune, darin steckt die Riesen-Mistgabel.
func heuberg(o: Vector3, k: float) -> void:
	var prof := [Vector2(1.7, 0.0), Vector2(1.85, 0.5), Vector2(1.7, 1.4), Vector2(1.3, 2.3), Vector2(0.75, 3.0), Vector2(0.0, 3.35)].map(func(p): return p * k)
	rund(o, prof, 24, STROH * 0.6, 0.4); schindeln(o, prof, STROH * 0.95, 0.42 * maxf(k, 0.6), 0.2, Basis()); aschehaube(o, prof, 0.13 * k, 0.8)

func gabel(p: Vector3, b: Basis, k: float) -> void:
	at = Transform3D(b.scaled(Vector3.ONE * k), p); rohr([v(0, 0.9, 0), v(0.05, 2.2, 0), v(0, 3.3, 0)], 0.1, 0.09, HELL * 1.3, 8); rohr(bogen(v(-0.5, 0.75, 0), v(0.5, 0.75, 0), v(0, 0.22, 0), 6), 0.075, 0.075, EISEN * 1.5, 6)
	for x in [-0.5, -0.17, 0.17, 0.5]: rohr([v(x, 0.8, 0), v(x, 0.2, 0.05), v(x * 0.95, -0.4, 0)], 0.07, 0.02, KLINGE, 6)
	at = Transform3D()

func hofgebaeude(l: int) -> void:
	heuberg(v(0, 0, -0.1), 1.0); gabel(v(0.35, 3.35, 0.35), dreh(0.2, 0.5, -0.4), 0.95); tuer(v(0, 0, 1.9), 0.95, 1.65); kiste(v(0, 0.85, 1.72), v(1.2, 1.75, 0.3), HOLZ * 0.4); fenster(v(0, 2.45, 1.42), 0.45, 0.45, dreh(-0.5, 0, 0))
	at = Transform3D(Basis(), v(0, 0, 1.75)); for s in [-1, 1]: kiste(v(s * 0.36, 2.0, 0.12), v(0.95, 0.12, 0.6), col(DACH), dreh(0, 0, -s * 0.55)); at = Transform3D()
	licht(0, 2.4); licht(2.1, 0.4, 1.6); fenster(v(1.92, 1.2, 0.0), 0.45, 0.5, dreh(0, PI / 2, 0)); arbeit(-1.3, 2.3, -0.8, 1.6)
	kuerbis(v(-1.55, 0, 1.75), 0.34); kuerbis(v(1.5, 0, 1.85), 0.4)
	if l > 1: heuberg(v(-2.6, 0, -0.5), 0.5); heu(v(3.1, 0, -0.2), 0.95); heu(v(2.7, 0, -1.1), 0.85); kuerbis(v(-2.5, 0, 1.2), 0.45); kuerbis(v(-3.0, 0, 1.6), 0.3)
	if l > 2: hof(); scheuche(v(2.6, 0, 2.4)); for p in [v(1.4, 0, 2.9), v(-2.2, 0, 2.7), v(-2.8, 0, 2.5)]: kuerbis(p, rnd(0.3, 0.42))

func kuerbis(o: Vector3, k: float) -> void:
	for i in 8: var a := i * TAU / 8.0; rund(o + v(cos(a), 0, sin(a)) * k * 0.5, [Vector2(0.2, 0.05), Vector2(0.55, 0.45), Vector2(0.45, 1.0), Vector2(0, 1.25)].map(func(p): return p * k), 7, Color(0.215, 0.100, 0.056, 0), 0.15)
	rohr([o + UP * k * 1.1, o + UP * k * 1.5 + v(0.05, 0, 0.05)], 0.05, 0.035, HOLZ, 5)

func scheuche(o: Vector3) -> void:
	krumm(o, o + UP * 2.3, 0.07); krumm(o + v(-0.85, 1.65, 0), o + v(0.85, 1.75, 0), 0.055); rund(o + UP * 0.75, [Vector2(0.45, 0), Vector2(0.3, 0.6), Vector2(0.2, 1.05), Vector2(0, 1.1)], 9, LEDER * 1.6, 0.4)
	for s in [-1, 1]: for i in 3: kiste(o + v(s * (0.35 + i * 0.2), 1.45 + 0.02 * i, 0), v(0.18, rnd(0.35, 0.55), 0.05), col(LEDER * 1.6, 0.4), dreh(0, 0, rnd(-.1, .1)))
	at = Transform3D(Basis().scaled(Vector3.ONE * 0.62), o + UP * 2.15); kuerbis(Vector3.ZERO, 0.42); for s in [-1, 1]: kiste(v(s * 0.17, 0.3, 0.42), v(0.15, 0.12, 0.08), GLUT, dreh(0, 0, s * 0.5)); kiste(v(0, 0.12, 0.44), v(0.34, 0.07, 0.08), GLUT); at = Transform3D()
	rund(o + UP * 2.5, [Vector2(0.52, 0), Vector2(0.25, 0.08), Vector2(0.12, 0.45), Vector2(0, 0.55)], 10, HOLZ, 0.3); zeichen("glut", o + v(0, 2.3, 0.35), 0.45)

## Steinbruch: Basaltwand, eine Riesenspitzhacke steckt darin, davor der Hebekran mit Block.
func steinbruch(l: int) -> void:
	for ix in 11: for iz in 4:
		var x := -2.05 + ix * 0.41; var z := -1.85 + iz * 0.38 + 0.19 * (ix % 2); var h := (3.9 - iz * 0.75 - 0.35 * absf(x - 0.3)) * rnd(0.8, 1.12)
		if iz == 3 and ix % 3 != 0: h = rnd(0.25, 0.7)
		hexp(v(x, 0, z), 0.245, maxf(0.2, h), col(STEIN * 1.25, 0.3))
	at = Transform3D(dreh(0.15, 0.35, -0.75), v(0.75, 2.55, -0.55)); rohr([v(0, 0.2, 0), v(0.05, 1.6, 0), v(0, 3.0, 0)], 0.12, 0.1, HELL * 1.3, 8); rohr(bogen(v(-1.15, -0.25, 0), v(1.15, -0.25, 0), v(0, 0.5, 0), 8), 0.12, 0.12, EISEN * 1.4, 6)
	for s in [-1, 1]: rohr([v(s * 1.05, -0.18, 0), v(s * 1.45, -0.5, 0)], 0.12, 0.01, KLINGE * 1.2, 6)
	kiste(v(0, 0.22, 0), v(0.36, 0.42, 0.34), EISEN); at = Transform3D()
	for a in [0.4, 2.5, 4.6]: krumm(v(-0.85 + cos(a) * 0.85, 0, 1.0 + sin(a) * 0.75), v(-0.85, 2.75, 1.0), 0.09, HOLZ, 0.03)
	rohr([v(-0.85, 2.65, 1.0), v(-0.85, 1.35, 1.0)], 0.03, 0.03, EISEN * 1.5, 4); kiste(v(-0.85, 1.0, 1.0), v(0.7, 0.55, 0.6), col(STEIN * 1.8), dreh(0, 0.5, 0.05)); for b in [0.5, 0.5 + PI / 2]: kiste(v(-0.85, 1.02, 1.0), v(0.75, 0.6, 0.06), EISEN * 0.8, dreh(0, b, 0.05))
	bloecke(v(1.2, 0, 1.2), 4); arbeit(0.3, 1.9, 0.8, 0.6); licht(0, 1.6, 2.4)
	if l > 1: pultdach(v(-2.75, 0, -0.9), 1.4, 1.6, 1.7, 2.3); bloecke(v(-2.7, 0, -0.6), 5); bloecke(v(2.7, 0, 0.1), 4)
	if l > 2:
		hof(); bloecke(v(-2.5, 0, 2.5), 6); rund(v(2.5, 0.72, 2.1), [Vector2(0.14, -0.13), Vector2(0.72, -0.13), Vector2(0.72, 0.13), Vector2(0.14, 0.13), Vector2(0.14, -0.13)], 22, STEIN * 1.9, 0.12, dreh(-0.2, 0.3, 0) * Z_AUF)

func bloecke(o: Vector3, n: int) -> void:
	for i in n: kiste(o + v([0.0, 0.62, 0.3, -0.45, 0.5, 0.05][i], [0.21, 0.21, 0.62, 0.2, 0.2, 1.0][i], [0.0, 0.1, 0.05, 0.4, 0.55, 0.05][i]), v(0.6, 0.41, 0.48) * rnd(0.88, 1.0), col(STEIN * 1.7, 0.2), dreh(0, rnd(-.25, .25), 0))

## Brunnen der Wohnwabe.
func brunnen(_l: int) -> void:
	steinring(v(0, 0, 0.05), 0.6, 0.72, 13, 0.17); scheibe(v(0, 0.5, 0.05), 0.52, 12, HOLZ * 0.3)
	for s in [-1, 1]: krumm(v(s * 0.62, 0, 0.05), v(s * 0.6, 1.75, 0.05), 0.08, HOLZ, 0.04)
	at = Transform3D(Basis(UP, PI / 2), v(0, 0, 0.05)); at = at * Transform3D(Basis().scaled(v(0.62, 0.62, 0.5)), v(0, 1.6, 0)); dach(Vector3.ZERO, 2.0, 0, 1.25, 1.05); at = Transform3D()
	rohr([v(-0.62, 1.45, 0.05), v(0.66, 1.45, 0.05)], 0.07, 0.07, HELL, 6); rohr([v(0.05, 1.42, 0.05), v(0.05, 1.05, 0.05)], 0.02, 0.02, HELL, 4); fass(v(0.05, 0.78, 0.05), 0.15, 0.28)
	fass(v(0.75, 0, 0.72), 0.17, 0.32)

## Fischerhütte: umgedrehtes Boot auf Pfählen, daneben ein Riesengräten-Gerippe zum Trocknen.
func fischerhuette(_l: int) -> void:
	kiste(v(-0.3, 0.35, 0), v(2.6, 0.14, 2.6), HOLZ); for i in 9: kiste(v(-1.45 + i * 0.29, 0.44, 0.1), v(0.27, 0.08, 2.9), col(HELL * 0.8, 0.4))
	for x in [-1.5, 0.9]: for z in [-1.2, 1.35]: krumm(v(x, 0, z), v(x, 0.9, z), 0.12)
	kiste(v(-0.3, 1.1, -0.1), v(1.7, 1.3, 2.1), HOLZ * 1.1)
	at = Transform3D(Basis(), v(-0.3, 1.45, -0.1))   # Rumpf, Kiel oben
	var R := func(i: int, k: int) -> Vector3:
		var t := i / 10.0 * 2.0 - 1.0; var a := k / 8.0 * PI; var b := 1.25 * sqrt(maxf(0.0, 1.0 - t * t * t * t)) * (1.0 - 0.25 * absf(t)); return v(cos(a) * b, pow(sin(a), 0.75) * (1.35 - 0.2 * t * t) + 0.35 * t * t, t * 1.9)
	for i in 10: for k in 8: flaeche(R.call(i, k), R.call(i + 1, k), R.call(i + 1, k + 1), R.call(i, k + 1), col(HELL * 0.7, 0.4), (R.call(i, k) as Vector3) * v(1, 1, 0.2) + UP * 0.2)
	rohr([v(0, 1.75, -1.95), v(0, 1.55, -1.0), v(0, 1.5, 0), v(0, 1.55, 1.0), v(0, 1.85, 1.95)], 0.1, 0.1, HOLZ, 6); at = Transform3D()
	tuer(v(-0.3, 0.48, 0.98), 0.65, 1.2); licht(-0.3, 1.9); krumm(v(1.35, 0, 0.2), v(1.4, 2.9, 0.2), 0.1)
	at = Transform3D(dreh(0, 0.35, 0.1), v(1.4, 1.65, 0.35)); rohr([v(0, 1.15, 0), v(0, 0.2, 0), v(0, -0.9, 0)], 0.09, 0.05, BEIN, 6)
	for i in 6: for s in [-1, 1]: rohr([v(0, 0.75 - i * 0.24, 0), v(s * (0.5 - i * 0.055), 0.55 - i * 0.24, 0.08)], 0.045, 0.012, BEIN, 5)
	rund(v(0, 1.0, 0), [Vector2(0.24, 0), Vector2(0.27, 0.2), Vector2(0.12, 0.55), Vector2(0, 0.62)], 8, BEIN); for s in [-1, 1]: kiste(v(s * 0.2, -1.05, 0), v(0.12, 0.5, 0.04), BEIN, dreh(0, 0, s * 0.6)); kiste(v(s * 0.12, 1.28, 0.2), v(0.1, 0.1, 0.06), HOLZ)
	at = Transform3D(); rund(v(1.1, 0, 1.5), [Vector2(0.28, 0), Vector2(0.38, 0.4), Vector2(0.3, 0.38)], 10, STROH * 0.7, 0.4); for i in 5: rohr([v(1.1 + rnd(-.15, .15), 0.3, 1.5 + rnd(-.15, .15)), v(1.1 + rnd(-.3, .3), 0.65, 1.5 + rnd(-.3, .3))], 0.08, 0.02, KLINGE, 5); arbeit(0.4, 2.2, 1.1, 1.5)


const ARTEN := {"kochstelle": 3, "holzfaeller": 3, "sammler": 3, "vorratslager": 3, "baeckerei": 3, "fluegel": 1, "heilerstube": 3,
		"kraeutergarten": 3, "werkstatt": 3, "zimmerei": 3, "eisenmine": 3, "koehlerei": 3, "festplatz": 3, "altar": 3, "stall": 1,
		"rinderstall": 3, "schafstall": 3, "schweinestall": 3, "huehnerstall": 3, "hof": 3, "steinbruch": 3, "brunnen": 1, "fischerhuette": 1}

func _initialize() -> void:
	var nur := OS.get_cmdline_user_args()
	for art in ARTEN:
		if not nur.is_empty() and not art in nur: continue
		for l in range(1, ARTEN[art] + 1):
			r.seed = hash(art); at = Transform3D(); meta = {}; st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
			call("hofgebaeude" if art == "hof" else art, l)
			st.index(); sichern(st.commit(null, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES), art + ("_%d" % l if l > 1 else ""))
	quit()
