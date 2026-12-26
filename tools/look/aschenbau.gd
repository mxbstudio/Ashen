extends "res://tools/look/baukasten.gd"
## Bäckt alle Gebäude außer den Wohnhäusern (24.12., Max: „düster, Gothic / Diablo Style, aber erkennbar“): Stein, Spitzbögen,
## Schiefer. Was es ist, sagen Bauform und Arbeitsgerät in echter Größe. Aufruf:
## godot --headless --script tools/look/aschenbau.gd [-- name …] → assets/look/3d/<name>[_<stufe>].res
## Vorn ist +z, die Kamera sieht +x und +z. Haupthaus in x ±1,9, z ±2; Stufe 2 baut links an (x bis −3,5), Stufe 3 füllt
## den Vorplatz (z bis 3,5). Meta: lichter [[Bodenpunkt, Radius]] (an, wenn jemand da ist), zeichen [[Art, Ort, Größe]]
## (immer), fuss [halbe Grundfläche, Höhe] (Schatten, wenn anders als das Standardhaus), arbeit [Stelle, Blickziel],
## sitze [[Sitz, Tisch] …], betten [[Fußende, Kopfende] …], fluegel (Nabe der Mühle).
const R90 := Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0))   # schaut nach +x


## Werkstatt: Schmiede mit offenem Spitzbogen, dahinter die Esse, hoher Schlot.
func werkstatt(l: int) -> void:
	haus(v(-0.1, 0, -0.35), 2.9, 2.7, 1.9, 2.3)
	portal(v(-0.1, 0, 1.0), 1.5, 2.25, Basis(), false, Color(1.0, 0.30, 0.05, 0.42))
	kiste(v(-0.1, 0.45, 1.12), v(1.0, 0.5, 0.2), col(QUADER)); kiste(v(-0.1, 0.72, 1.12), v(0.86, 0.08, 0.2), Color(1.0, 0.33, 0.06, 0.9))
	bogenfenster(v(1.35, 0.75, -0.75), 0.42, 0.95, R90); bogenfenster(v(1.35, 0.75, 0.25), 0.42, 0.95, R90)
	for z in [-1.4, -0.25, 0.8]: strebe(v(1.38, 0, z), 1.75, R90)
	bogenfenster(v(-0.1, 2.65, 1.0), 0.4, 0.85)
	kamin(v(0.75, 1.6, -1.1), 0.72, 3.3, "rauch", true)
	amboss(v(0.95, 0, 1.75), 0.5); arbeit(0.45, 2.35, 0.95, 1.75)
	fass(v(-1.45, 0, 1.4), 0.27, 0.62); schleifstein(v(1.95, 0, 1.35))
	zeichen("funken", v(0.95, 0.9, 1.75), 0.5); zeichen("glut", v(-0.1, 0.9, 1.3), 1.4); licht(-0.1, 1.9)
	if l > 1:
		quer(v(-2.5, 0, -0.55), func(): haus(Vector3.ZERO, 1.9, 1.7, 1.45, 1.35))
		bogenfenster(v(-2.6, 0.5, 0.4), 0.5, 0.9); staender(v(-2.6, 0, 1.0)); licht(-2.6, 1.3, 1.8)
	if l > 2:
		hof(); staender(v(2.4, 0, 2.4)); amboss(v(-2.2, 0, 2.5), -0.4); holzkiste(v(-3.0, 0, 2.2), 0.6, 0.2); laterne(v(-1.6, 1.6, 1.15), 0.9)
		rad(v(3.0, 0.55, 0.4), 0.55, 0.06, 0, dreh(0, 0, 1.25)); fass(v(1.5, 0, 2.9), 0.3, 0.75)

func schleifstein(o: Vector3) -> void:
	rund(o + UP * 0.55, [Vector2(0.05, -0.07), Vector2(0.36, -0.07), Vector2(0.36, 0.07), Vector2(0.05, 0.07)], 14, WERK * 1.1, 0.1, X_AUF)
	for s in [-1, 1]: for t in [-1, 1]: krumm(o + v(s * 0.16, 0, t * 0.3), o + v(s * 0.13, 0.6, 0), 0.04)

func staender(o: Vector3) -> void:   # Waffenständer
	for s in [-1, 1]: krumm(o + v(s * 0.65, 0, 0.1), o + v(s * 0.65, 1.15, 0), 0.05)
	for y in [0.35, 1.0]: kiste(o + v(0, y, 0.02), v(1.4, 0.08, 0.08), col(HOLZ * 1.4))
	for i in 5:
		var x := -0.5 + i * 0.25
		if i % 2 == 0: kiste(o + v(x, 0.62, 0.1), v(0.075, 1.0, 0.025), KLINGE * 1.1, dreh(-0.1, 0, 0)); kiste(o + v(x, 1.13, 0.05), v(0.24, 0.05, 0.05), EISEN * 1.4); kiste(o + v(x, 1.25, 0.04), v(0.045, 0.2, 0.045), LEDER)
		else: rohr([o + v(x, 0, 0.18), o + v(x, 1.55, -0.02)], 0.028, 0.028, HELL, 5); kiste(o + v(x, 1.65, -0.03), v(0.13, 0.36, 0.03), KLINGE, Basis(), 0.05)

## Heilerstube: Hospitalkapelle mit Rosette und Glockenturm; grünes Kräuterlicht.
func heilerstube(l: int) -> void:
	haus(v(0.25, 0, -0.35), 2.3, 3.1, 1.9, 2.5)
	portal(v(0.25, 0, 1.2), 0.85, 1.7); rosette(v(0.25, 2.65, 1.2), 0.42, Basis(), GLAS)
	for z in [-1.7, -0.85, 0.0, 0.95]: strebe(v(1.42, 0, z), 1.85, R90, true)
	for z in [-1.28, -0.42, 0.48]: bogenfenster(v(1.4, 0.55, z), 0.38, 1.15, R90)
	achteck(v(-1.25, 0, 0.55), 0.62, 3.6)
	for b in [Basis(), Basis(UP, PI / 4), R90]: bogenfenster(v(-1.25, 2.55, 0.55) + b.z * 0.6, 0.24, 0.72, b, GLAS)
	bogenfenster(v(-1.25, 1.0, 1.15), 0.24, 0.7)
	helm(v(-1.25, 3.6, 0.55), 0.68, 2.3)
	licht(0.25, 2.1); licht(2.1, -0.4, 1.8); zeichen("kraut", v(-1.25, 3.0, 1.0), 0.8)
	krug(v(1.25, 0, 1.75), 0.45); krug(v(1.55, 0, 1.5), 0.32); kerze(v(-0.45, 0.14, 1.55), 0.22); kerze(v(0.95, 0.14, 1.55), 0.16)
	arbeit(-0.6, 2.2, 0.2, 1.3)
	if l > 1:
		quer(v(-2.55, 0, -0.85), func(): haus(Vector3.ZERO, 1.7, 1.6, 1.4, 1.2)); bogenfenster(v(-2.75, 0.45, 0.0), 0.36, 0.85); bogenfenster(v(-2.15, 0.45, 0.0), 0.36, 0.85); licht(-2.5, 0.8, 1.8)
		beet(v(-2.6, 0, 1.6), 1.5, 0.75); zeichen("pollen", v(-2.6, 0.5, 1.6), 0.6)
	if l > 2:
		hof(); beet(v(2.6, 0, 2.5), 1.3, 0.7); bahre(v(1.4, 0, 2.6)); bahre(v(2.6, 0, 1.2)); krug(v(-2.9, 0, 2.6), 0.5); krug(v(-2.5, 0, 2.8), 0.35); laterne(v(-0.35, 1.7, 1.4), 0.9)

func krug(o: Vector3, k: float) -> void: rund(o, [Vector2(0.3, 0), Vector2(0.5, 0.45), Vector2(0.42, 0.85), Vector2(0.22, 1.05), Vector2(0.3, 1.2), Vector2(0.2, 1.18)].map(func(p): return p * k), 10, LEDER * 1.2, 0.15)

func bahre(o: Vector3) -> void:   # Trage mit einem Toten unter dem Tuch
	kiste(o + UP * 0.3, v(0.62, 0.06, 1.5), col(HOLZ * 1.4)); for x in [-1, 1]: rohr([o + v(x * 0.31, 0.3, -1.0), o + v(x * 0.31, 0.3, 1.0)], 0.035, 0.035, HELL, 5); for z in [-0.5, 0.5]: kiste(o + v(x * 0.28, 0.14, z), v(0.07, 0.28, 0.07), col(HOLZ))
	rohr([o + v(0, 0.38, -0.72), o + v(0, 0.43, -0.5), o + v(0, 0.45, -0.2), o + v(0, 0.42, 0.3), o + v(0, 0.42, 0.72)], 0.13, 0.12, LEINEN * 0.75, 7, 0.1, 0.25); kiste(o + v(0, 0.35, 0), v(0.56, 0.06, 1.4), LEINEN * 0.6)

func beet(o: Vector3, w: float, d: float) -> void:   # steinernes Hochbeet mit Leuchtkraut
	kiste(o + UP * 0.14, v(w, 0.28, d), HOLZ * 0.6); for s in [-1, 1]: kiste(o + v(0, 0.16, s * d * 0.5), v(w + 0.16, 0.32, 0.13), col(WERK * 0.8)); kiste(o + v(s * w * 0.5, 0.16, 0), v(0.13, 0.32, d + 0.16), col(WERK * 0.8))
	for i in int(w * d * 9.0):
		var p := o + v(rnd(-.42, .42) * w, 0.27, rnd(-.4, .4) * d); var h := rnd(0.25, 0.5)
		for k in 3: var a := rnd(0, TAU); rohr([p, p + v(cos(a) * 0.07, h * 0.6, sin(a) * 0.07), p + v(cos(a) * 0.2, h, sin(a) * 0.2)], 0.035, 0.012, Color(0.075, 0.13, 0.07, 0), 3)
		if i % 3 == 0: rund(p + UP * h * 0.85, [Vector2(0, 0), Vector2(0.06, 0.05), Vector2(0, 0.13)], 5, KRAUT, 0.2)

## Eisenmine: gemauertes Portal im Basalthang, darüber der Förderturm; Gleis und Loren.
func eisenmine(l: int) -> void:
	for i in 100:
		var a := i * 2.39996; var q := 0.22 * sqrt(i); var p := v(cos(a) * q * 0.95, 0, -0.75 + sin(a) * q * 0.7)
		if absf(p.x) < 0.95 and p.z > -0.55: continue
		hexp(p, 0.25, maxf(0.25, (3.1 - 0.55 * q * q) * rnd(0.82, 1.12)), col(STEIN * 0.8, 0.3))
	mauer(v(0, 0, -0.35), 2.1, 0.9, 2.1); portal(v(0, 0, 0.1), 1.15, 1.85, Basis(), false, Color(0.012, 0.010, 0.010, 0.0))
	feld(v(0, 0.02, 0.2), 0.8, 0.75, Basis(), Color(1.0, 0.25, 0.04, 0.22))
	kiste(v(0, 2.32, -0.1), v(2.5, 0.2, 0.9), col(WERK)); for s in [-1, 1]: fiale(v(s * 1.0, 2.4, 0.0), 1.1); strebe(v(s * 1.0, 0, 0.08), 1.9)
	# Stützwerk im Portal
	for s in [-1, 1]: krumm(v(s * 0.5, 0, 0.42), v(s * 0.46, 1.35, 0.42), 0.08, HOLZ, 0.02)
	kiste(v(0, 1.4, 0.42), v(1.3, 0.16, 0.18), col(HOLZ)); laterne(v(0.3, 1.32, 0.5), 0.6, 2.4)
	# Förderturm
	for s in [-1, 1]: krumm(v(s * 0.85, 2.0, -1.7), v(s * 0.2, 5.0, -1.05), 0.12, HOLZ, 0.02); krumm(v(s * 0.8, 2.2, -0.35), v(s * 0.2, 5.0, -0.95), 0.12, HOLZ, 0.02)
	for y in [3.0, 3.9]: for z in [-1.0]: kiste(v(0, y, z), v(1.7 - (y - 2.0) * 0.42, 0.11, 0.6), col(HOLZ))
	for s in [-1, 1]: krumm(v(-s * 0.62, 3.0, -0.7), v(s * 0.42, 3.9, -0.75), 0.05)
	rad(v(0, 5.0, -1.0), 0.6, 0.06, 0, X_AUF, EISEN * 1.3); rohr([v(0, 5.55, -0.8), v(0, 2.4, 0.0)], 0.025, 0.025, HELL, 4)
	gleis(v(0, 0, 0.6), 2.0); lore(v(0, 0, 1.6)); arbeit(1.3, 1.9, 0.5, 0.2); zeichen("glut", v(0, 0.5, 0.5), 0.6)
	erzhaufen(v(1.75, 0, 1.0), 0.75)
	if l > 1:
		quer(v(-2.55, 0, -0.9), func(): haus(Vector3.ZERO, 1.7, 1.6, 1.4, 1.2)); portal(v(-2.55, 0, -0.05), 0.6, 1.15); licht(-2.55, 0.8, 1.8); erzhaufen(v(-2.5, 0, 1.4), 0.8); erzhaufen(v(2.8, 0, -0.5), 0.7)
	if l > 2:
		hof(); at = Transform3D(Basis(UP, 0.7), v(2.3, 0, 2.2)); lore(Vector3.ZERO); at = Transform3D(); erzhaufen(v(-2.3, 0, 2.7), 0.7); fass(v(1.3, 0, 2.9), 0.3, 0.75); holzkiste(v(-3.1, 0, 2.2), 0.6, 0.3)

func gleis(o: Vector3, d: float) -> void:
	for s in [-1, 1]: kiste(o + v(s * 0.32, 0.07, d * 0.5), v(0.06, 0.07, d), EISEN * 1.5)
	for i in int(d / 0.4): kiste(o + v(0, 0.03, 0.2 + i * 0.4), v(0.95, 0.06, 0.15), col(HOLZ))

func erzhaufen(o: Vector3, k: float) -> void:
	for i in 26:
		var a := i * 2.4; var q := 0.19 * sqrt(i) * k; var p := o + v(cos(a) * q, maxf(0.05, (0.62 - q * 0.62) * k), sin(a) * q)
		kiste(p, Vector3.ONE * rnd(0.2, 0.36) * k, Color(1.0, 0.33, 0.07, rnd(0.2, 0.4)) if i % 9 == 4 else col(EISEN * 1.0, 0.4), dreh(rnd(0, 3), rnd(0, 3), rnd(0, 3)))

func lore(o: Vector3) -> void:
	kiste(o + UP * 0.5, v(0.8, 0.5, 1.0), EISEN * 0.9, Basis(Vector3(1, 0, 0), PI), 0.8); for y in [0.3, 0.74]: kiste(o + UP * y, v(0.86, 0.07, 1.05) if y > 0.5 else v(0.7, 0.07, 0.85), EISEN * 1.6)
	for x in [-1, 1]: for z in [-0.3, 0.3]: rad(o + v(x * 0.38, 0.17, z), 0.15, 0.04, 0, X_AUF, EISEN)
	for i in 14: kiste(o + v(rnd(-.27, .27), 0.8 + rnd(0, .12), rnd(-.36, .36)), Vector3.ONE * rnd(0.16, 0.27), Color(1.0, 0.33, 0.07, 0.35) if i % 6 == 0 else col(EISEN), dreh(rnd(0, 3), rnd(0, 3), 0))


## Kochstelle: achteckige Klosterküche mit offenen Feuerbögen und Rauchhaube; Stufe 2 die Schankstube daneben.
func kochstelle(l: int) -> void:
	var o := v(0.1, 0, -0.35)
	achteck(o, 1.6, 1.95)
	for i in 3:
		var b := Basis(UP, i * PI / 4); portal(o + b.z * 1.6, 0.86, 1.6, b, false, Color(1.0, 0.31, 0.05, 0.38))
		for k in 12: kiste(o + b * v(rnd(-.36, .36), 0.24 + rnd(0, .14), 1.72), Vector3.ONE * rnd(0.08, 0.18), Color(1.0, 0.33, 0.06, rnd(0.5, 0.9)) if k % 3 else HOLZ, b * dreh(rnd(0, 3), 0, rnd(0, 3)))
	for i in 8: strebe(o + Basis(UP, (i + 0.5) * PI / 4) * v(0, 0, 1.75), 1.6, Basis(UP, (i + 0.5) * PI / 4))
	dachrund(o, [Vector2(2.05, 1.9), Vector2(1.6, 2.35), Vector2(1.1, 3.1), Vector2(0.62, 4.1)], DACH, 0.1, 0.7)
	achteck(o + UP * 3.95, 0.5, 0.85); for i in 3: bogenfenster(o + UP * 4.1 + Basis(UP, i * PI / 4).z * 0.5, 0.2, 0.5, Basis(UP, i * PI / 4), Color(1.0, 0.30, 0.05, 0.4))
	helm(o + UP * 4.8, 0.5, 1.25, 0.06)
	zeichen("rauch", o + UP * 5.0, 1.0); zeichen("glut", o + v(1.2, 0.6, 1.2), 1.4)
	kessel(v(-0.75, 0, 2.1), 0.85); arbeit(0.1, 2.75, -0.75, 2.1); fass(v(2.0, 0, 1.35), 0.27, 0.65); sack(v(1.65, 0, 1.75), 0.5)
	if l > 1:
		quer(v(-2.7, 0, -0.75), func():
			mauer(Vector3.ZERO, 2.0, 1.7, 1.25); fachwerk(UP * 1.25, 2.2, 1.9, 1.0); asche = -0.12; dach(Vector3.ZERO, 1.7, 2.2, 1.6, 1.4); firstkamm(UP * 3.9, 2.3))
		portal(v(-2.35, 0, 0.27), 0.55, 1.1); bogenfenster(v(-3.05, 0.4, 0.27), 0.4, 0.7); for x in [-3.05, -2.35]: gitterfenster(v(x, 1.75, 0.38), 0.42, 0.5)
		schild(v(-1.75, 1.9, 0.45)); licht(-2.5, 1.2, 2.2); tisch(v(-2.6, 0, 2.6), 1.7)
	if l > 2:
		hof(); tisch(v(1.9, 0, 2.7), 1.7, false); laterne(v(-1.6, 1.7, 1.0), 0.9); fass(v(-3.3, 0, 1.0), 0.3, 0.75); fass(v(-3.35, 0, 1.6), 0.27, 0.65)

func gitterfenster(p: Vector3, w: float, h: float, b := Basis()) -> void:
	kiste(p, v(w, h, 0.06), LICHT, b)
	for i in 4: kiste(p + b * v((i / 3.0 - 0.5) * w, 0, 0.04), v(0.035 if i in [1, 2] else 0.08, h + 0.08, 0.06), col(HOLZ), b)
	for i in 4: kiste(p + b * v(0, (i / 3.0 - 0.5) * h, 0.04), v(w + 0.1, 0.035 if i in [1, 2] else 0.08, 0.06), col(HOLZ), b)

func schild(p: Vector3) -> void:   # Wirtshausschild am Eisenarm
	kiste(p + v(0, 0.3, 0.3), v(0.05, 0.05, 0.75), EISEN); rohr([p, p + v(0, 0.28, 0.55)], 0.02, 0.02, EISEN, 4)
	rund(p + v(0, 0.0, 0.42), [Vector2(0.24, -0.03), Vector2(0.24, 0.03), Vector2(0, 0.031)], 8, HELL, 0.1, X_AUF); rund(p + v(0.04, 0.0, 0.42), [Vector2(0.13, 0), Vector2(0, 0.01)], 7, BEIN, 0.05, X_AUF)

## Holzfäller: Blockhaus auf Bruchstein, Geweih über der Tür, Holzstöße, Hackklotz.
func blockhaus(o: Vector3, w: float, d: float, h: float, hr: float) -> void:
	mauer(o, w + 0.05, d + 0.05, 0.5, false); kiste(o + UP * h * 0.5, v(w - 0.2, h, d - 0.2), HOLZ * 0.5); var hb := w * 0.5 + 0.45; var y := 0.62
	while y < h + hr - 0.35:
		var lg: float = w * 0.5 + 0.18 if y <= h else minf(dachbreite(y - h + 0.2, hb, hr), w * 0.5)
		if lg > 0.15: for s in [-1, 1]: stamm(o + v(-lg, y, s * d * 0.5), o + v(lg, y, s * d * 0.5), 0.135, HOLZ * 1.5)
		if y <= h: for s in [-1, 1]: stamm(o + v(s * w * 0.5, y + 0.12, -d * 0.5 - 0.18), o + v(s * w * 0.5, y + 0.12, d * 0.5 + 0.18), 0.135, HOLZ * 1.5)
		y += 0.255
	asche = -0.05; dach(o, d - 0.3, h, hr, hb)

func holzfaeller(l: int) -> void:
	blockhaus(v(0, 0, -0.35), 2.7, 2.7, 1.8, 2.3); tuer(v(0, 0.3, 1.15), 0.8, 1.45); kiste(v(0, 0.12, 1.45), v(1.3, 0.24, 0.6), col(WERK * 0.8))
	at = Transform3D(Basis(), v(0, 2.35, 1.2))   # Geweih
	rund(Vector3.ZERO, [Vector2(0.05, -0.28), Vector2(0.09, -0.1), Vector2(0.12, 0.08), Vector2(0, 0.14)], 7, BEIN)
	for s in [-1, 1]:
		var g := [v(s * 0.07, 0.1, 0), v(s * 0.35, 0.3, 0.1), v(s * 0.5, 0.65, 0.12), v(s * 0.42, 0.95, 0.15)]; rohr(g, 0.045, 0.012, BEIN, 5); rohr([g[1], g[1] + v(s * 0.02, 0.32, 0.15)], 0.03, 0.01, BEIN, 4); rohr([g[2], g[2] + v(s * 0.25, 0.2, 0.08)], 0.03, 0.01, BEIN, 4)
	at = Transform3D(); gitterfenster(v(1.5, 1.2, -0.35), 0.6, 0.5, R90); kamin(v(-0.75, 1.5, -1.0), 0.6, 2.7)
	licht(0, 2.1); licht(2.1, -0.3, 1.6); stapel(v(2.05, 0, -0.55), 4, 1.7, 0.15); hackklotz(v(-1.35, 0, 1.75)); arbeit(-0.75, 2.4, -1.35, 1.75)
	for i in 7: kiste(v(-1.7 + rnd(-.35, .7), 0.06, 2.2 + rnd(-.2, .3)), v(0.1, 0.1, 0.36), col(SCHNITT * 0.7, 0.3), dreh(0, rnd(0, 3), 0))
	if l > 1: pultdach(v(-2.6, 0, -0.6), 1.7, 2.0, 1.8, 2.5); stapel(v(-2.6, 0, -0.6), 5, 1.7, 0.15); stamm(v(-3.3, 0.2, 1.3), v(-1.9, 0.2, 1.1), 0.2)
	if l > 2:
		hof(); stapel(v(2.4, 0, 1.75), 5, 1.9, 0.16, true); stamm(v(-3.2, 0.66, 2.6), v(-1.2, 0.68, 2.7), 0.2)
		for x in [-2.8, -1.6]: for s in [-1, 1]: krumm(v(x, 0, 2.65 + s * 0.35), v(x, 0.95, 2.65 - s * 0.25), 0.05)

func hackklotz(o: Vector3) -> void:
	stamm(o, o + UP * 0.5, 0.34, HOLZ * 1.3); at = Transform3D(dreh(0.1, 0.5, -0.75), o + v(0.02, 0.5, 0)); rohr([v(0, 0.05, 0), v(0, 0.95, 0)], 0.03, 0.035, HELL * 1.3, 5); kiste(v(0.08, 0.06, 0), v(0.3, 0.2, 0.06), KLINGE); at = Transform3D()

## Sammler: Fachwerkhaus über einem Gewölbekeller, in dem die Leuchtpilze wachsen.
func sammler(l: int) -> void:
	mauer(v(0, 0, -0.4), 2.9, 2.5, 1.25); fachwerk(v(0, 1.25, -0.4), 3.1, 2.7, 1.1); asche = -0.12; dach(v(0, 0, -0.4), 2.3, 2.3, 2.1, 1.95); firstkamm(v(0, 4.5, -0.4), 3.1)
	for i in 12: var x := -1.4 + i * 0.255; var hh := ry(absf(x), 1.95, 2.1) - 0.05; if hh > 0.1: kiste(v(x, 2.35 + hh * 0.5, 0.93), v(0.24, hh, 0.08), col(HOLZ * 1.3, 0.4))
	gitterfenster(v(0, 2.85, 1.0), 0.4, 0.5)
	portal(v(-0.55, 0, 0.85), 1.15, 1.25, Basis(), false, PILZ * Color(0.9, 0.8, 0.8, 1.0)); portal(v(1.45, 0, -0.4), 0.95, 1.1, R90, false, PILZ * Color(0.9, 0.8, 0.8, 1.0))
	for x in [-0.9, 0.0, 0.9]: gitterfenster(v(x, 1.85, 1.0), 0.45, 0.55)
	for z in [-1.0, 0.2]: gitterfenster(v(1.6, 1.85, z), 0.45, 0.55, R90)
	kamin(v(-0.85, 2.0, -1.1), 0.5, 2.6); licht(0.6, 1.9)
	for p in [[v(-0.55, 0, 1.55), 1.1], [v(-1.5, 0, 1.4), 0.8], [v(1.95, 0, -0.35), 1.0], [v(1.8, 0, 0.7), 0.7]]: zeichen("pilze", p[0], p[1])
	zeichen("sporen", v(0, 0.8, 1.6), 1.2); arbeit(0.5, 2.1, -0.4, 1.4); korb(v(1.15, 0, 1.45))
	if l > 1:
		darre(v(-2.65, 0, -0.9)); darre(v(-2.65, 0, 0.3)); zeichen("pilze", v(-2.7, 0, 1.5), 1.2); korb(v(-1.95, 0, 1.6)); beetpilz(v(2.75, 0, -0.6))
	if l > 2:
		hof(); beetpilz(v(2.6, 0, 2.2)); beetpilz(v(-2.7, 0, 2.6)); zeichen("pilze", v(1.2, 0, 2.8), 1.1); laterne(v(-1.7, 1.6, 1.2), 0.9)

func korb(p: Vector3) -> void:
	rund(p, [Vector2(0.24, 0), Vector2(0.33, 0.3), Vector2(0.27, 0.3)], 10, STROH * 0.6, 0.4); for i in 5: rund(p + v(rnd(-.17, .17), 0.24, rnd(-.17, .17)), [Vector2(0.03, 0), Vector2(0.03, 0.1), Vector2(0.11, 0.1), Vector2(0, 0.18)], 7, PILZ, 0.1)

func darre(o: Vector3) -> void:   # Trockengestell mit aufgefädelten Pilzen
	for s in [-1, 1]: krumm(o + v(s * 0.7, 0, 0), o + v(s * 0.7, 1.7, 0), 0.06)
	for y in [0.75, 1.2, 1.62]:
		rohr([o + v(-0.8, y, 0), o + v(0.8, y, 0)], 0.035, 0.035, HOLZ, 5)
		for i in 6: rund(o + v(-0.55 + i * 0.22, y - 0.2 - rnd(0, .06), 0), [Vector2(0.02, 0), Vector2(0.09, 0.02), Vector2(0.05, 0.1), Vector2(0.01, 0.2)], 6, PILZ if (i + int(y * 5)) % 4 == 0 else LEINEN * 0.6, 0.2)

func beetpilz(o: Vector3) -> void:   # Pilzbeet in Stein
	kiste(o + UP * 0.12, v(1.3, 0.24, 0.8), HOLZ * 0.5); for s in [-1, 1]: kiste(o + v(0, 0.14, s * 0.42), v(1.45, 0.28, 0.13), col(WERK * 0.8)); kiste(o + v(s * 0.67, 0.14, 0), v(0.13, 0.28, 0.9), col(WERK * 0.8))
	zeichen("pilze", o + UP * 0.2, 0.9)

## Lager: Zehntscheuer mit Strebepfeilern, großes Tor, Ladeluke mit Kran.
func vorratslager(l: int) -> void:
	quer(v(0, 0, -0.45), func(): haus(Vector3.ZERO, 2.5, 3.5, 1.95, 2.3))
	portal(v(0, 0, 0.8), 1.35, 1.75); for x in [-1.65, -0.95, 0.95, 1.65]: strebe(v(x, 0, 0.82), 1.8)
	for x in [-1.3, 1.3]: bogenfenster(v(x, 0.75, 0.8), 0.26, 0.8)
	portal(v(1.75, 2.0, -0.45), 0.7, 1.15, R90); bogenfenster(v(1.75, 0.55, -0.45), 0.4, 0.9, R90)   # Ladeluke
	kiste(v(2.2, 3.5, -0.45), v(1.2, 0.13, 0.13), col(HOLZ)); rohr([v(2.65, 3.45, -0.45), v(2.65, 1.35, -0.45)], 0.025, 0.025, HELL, 4); holzkiste(v(2.65, 0.75, -0.45), 0.55, 0.3)
	licht(0, 2.0); licht(2.3, -0.4, 1.5); holzkiste(v(-1.5, 0, 1.75), 0.62, 0.2); holzkiste(v(-1.0, 0, 2.1), 0.48, 0.6); fass(v(1.25, 0, 1.8), 0.3, 0.75); fass(v(1.75, 0, 1.6), 0.28, 0.7); sack(v(0.95, 0, 2.2), 0.5); arbeit(-0.3, 2.0, -1.2, 1.8)
	if l > 1:
		kran(v(-2.7, 0, -0.9)); holzkiste(v(-3.1, 0, 0.8), 0.7, -0.2); holzkiste(v(-2.4, 0, 1.0), 0.6, 0.4); holzkiste(v(-2.85, 0.7, 0.8), 0.5, 0.4); fass(v(-3.2, 0, 1.6), 0.3, 0.75)
	if l > 2:
		hof(); for p in [v(2.9, 0, 1.4), v(2.4, 0, 1.55), v(2.8, 0, 2.0)]: fass(p, 0.3, 0.75)
		for i in 4: sack(v(1.7 + i * 0.4, 0, 2.8 + 0.12 * (i % 2)), 0.5)
		fass(v(-2.6, 0.3, 2.6), 0.3, 0.8, X_AUF); fass(v(-2.6, 0.3, 3.2), 0.3, 0.8, X_AUF); laterne(v(-1.1, 1.75, 1.6), 0.9)

func kran(o: Vector3) -> void:
	krumm(o, o + UP * 3.9, 0.15, HOLZ, 0.02); krumm(o + v(0, 3.7, -0.5), o + v(-0.05, 4.0, 1.7), 0.1, HOLZ, 0.02); krumm(o + v(0, 2.5, 0.05), o + v(-0.02, 3.8, 0.95), 0.07, HOLZ, 0.02)
	for s in [-1, 1]: krumm(o + v(s * 0.55, 0, 0), o + v(0, 1.1, 0), 0.07); krumm(o + v(0, 0, s * 0.55), o + v(0, 1.1, 0), 0.07)
	rad(o + v(0.22, 1.3, 0), 0.42, 0.05, 0, X_AUF); rohr([o + v(-0.05, 3.95, 1.6), o + v(-0.05, 1.6, 1.6)], 0.028, 0.028, HELL, 4); holzkiste(o + v(-0.05, 0.95, 1.6), 0.62, 0.3)

## Bäckerei: Steinhaus mit Kuppelofen; ab Stufe 2 eine düstere Turmwindmühle (Flügel drehen sich).
func baeckerei(l: int) -> void:
	haus(v(-0.65, 0, -0.45), 2.1, 2.6, 1.8, 2.0); portal(v(-0.75, 0, 0.85), 0.75, 1.45); bogenfenster(v(-0.65, 2.3, 0.85), 0.34, 0.7)
	var o := v(1.1, 0, 0.35); var prof := [Vector2(1.12, 0.0), Vector2(1.12, 0.75), Vector2(0.98, 1.2), Vector2(0.68, 1.58), Vector2(0.3, 1.78), Vector2(0.0, 1.82)]
	rund(o, prof.map(func(p): return p * 0.95), 18, QUADER * 0.3)
	for i in 7:
		var y := i * 0.25; var ra := 0.0
		for j in 5: if y >= prof[j].y and y <= prof[j + 1].y: ra = lerpf(prof[j].x, prof[j + 1].x, (y - prof[j].y) / (prof[j + 1].y - prof[j].y))
		var n := int(TAU * ra / 0.4)
		for k in n: var a := (k + 0.5 * (i % 2)) * TAU / n; var d := v(cos(a), 0, sin(a)); if d.z < 0.85 or y > 1.1: kiste(o + UP * (y + 0.12) + d * ra * 0.96, v(0.38, 0.23, 0.2), col(QUADER * 1.15, 0.3), Basis(UP, -a + PI / 2) * dreh(-0.9 * smoothstep(0.7, 1.7, y), 0, 0))
	aschehaube(o, prof.slice(1).map(func(p): return p * 1.03), 0.08, 0.75)
	portal(o + v(0, 0.35, 1.0), 0.62, 0.72, Basis(), false, Color(1.0, 0.33, 0.05, 0.85)); kiste(o + v(0, 0.17, 1.2), v(1.3, 0.34, 0.5), col(WERK * 0.85)); kiste(o + v(0, 0.36, 1.3), v(1.5, 0.08, 0.55), col(WERK))
	kamin(v(0.85, 1.0, -0.75), 0.75, 3.7, "rauch"); zeichen("glut", o + v(0, 0.75, 1.35), 1.2); zeichen("flamme", o + v(0, 0.42, 1.05), 0.4)
	for i in 3: laib(o + v(-0.5 + i * 0.42, 0.4, 1.42))
	rohr([v(2.15, 0.0, 1.5), v(1.95, 1.9, 1.0)], 0.035, 0.03, HELL, 5); kiste(v(1.94, 2.05, 0.97), v(0.3, 0.45, 0.04), col(HELL * 1.2), dreh(-0.25, 0, 0.1))
	licht(-0.75, 1.9); arbeit(1.0, 2.35, 1.1, 1.3); sack(v(-1.75, 0, 1.2), 0.55); sack(v(-1.4, 0, 1.5), 0.48)
	if l > 1:
		var m := v(-2.75, 0, -0.7); rund(m, [Vector2(0.98, 0), Vector2(0.72, 3.9)], 12, QUADER * 0.3)
		for i in 14: var y := i * 0.28; var ra := lerpf(1.0, 0.74, y / 3.9); for k in 14: var a := (k + 0.5 * (i % 2)) * TAU / 14; kiste(m + v(cos(a) * ra, y + 0.14, sin(a) * ra), v(TAU * ra / 14 - 0.02, 0.26, 0.12), col(QUADER, 0.28), Basis(UP, -a + PI / 2))
		rund(m + UP * 3.85, [Vector2(0.74, 0), Vector2(0.92, 0.12), Vector2(0.92, 0.24), Vector2(0.7, 0.24)], 12, WERK); helm(m + UP * 4.0, 0.76, 1.7, 0.07)
		rohr([m + v(0, 3.75, 0.5), m + v(0, 3.75, 1.2)], 0.1, 0.08, EISEN); meta["fluegel"] = m + v(0, 3.75, 1.2)
		portal(m + v(0, 0, 0.92), 0.5, 1.05); bogenfenster(m + v(0.6, 1.9, 0.6), 0.24, 0.55, Basis(UP, PI / 4)); licht(-2.75, 1.0, 1.8)
	if l > 2:
		hof(); kiste(v(2.5, 0.68, 2.0), v(0.8, 0.08, 1.6), col(HELL)); for z in [1.4, 2.6]: kiste(v(2.5, 0.33, z), v(0.6, 0.66, 0.12), col(HOLZ))
		for i in 8: laib(v(2.32 + 0.36 * (i % 2), 0.72, 1.4 + (i / 2) * 0.38))
		for i in 4: sack(v(-3.0 + i * 0.42, 0, 2.5 + 0.2 * (i % 2)), 0.55)
		laterne(v(0.05, 1.6, 1.25), 0.8)

func laib(p: Vector3) -> void: rund(p, [Vector2(0, 0), Vector2(0.17, 0.04), Vector2(0.19, 0.1), Vector2(0.1, 0.18), Vector2(0, 0.2)], 9, BROT * 0.8, 0.15)

func fluegel(_l: int) -> void:   # Windmühlenflügel, zerrissenes Tuch
	for i in 4:
		at = Transform3D(dreh(0, 0, i * PI / 2.0), Vector3.ZERO)
		kiste(v(0, 1.15, 0), v(0.09, 2.3, 0.07), col(HOLZ)); for y in 6: kiste(v(0.26, 0.55 + y * 0.33, 0), v(0.55, 0.045, 0.04), col(HOLZ))
		for y in 5: if (y * 3 + i) % 4 != 1: kiste(v(0.27, 0.72 + y * 0.33, 0.02), v(0.48, rnd(0.14, 0.31), 0.02), col(LEINEN * 0.45, 0.3), dreh(0, 0, rnd(-0.06, 0.06)))
	at = Transform3D(); rund(Vector3.ZERO, [Vector2(0.16, -0.06), Vector2(0.16, 0.08), Vector2(0, 0.16)], 8, EISEN, 0.1, Z_AUF)

## Kräutergarten: gotisches Glashaus aus Eisenbögen. Ab Stufe 2 ein ummauerter Garten mit kahlen Obstbäumen.
func glashaus(o: Vector3, w: float, d: float, h: float) -> void:
	for i in 4: var b := Basis(UP, i * PI / 2); wand(o + b * v(0, 0, (d if i % 2 == 0 else w) * 0.5), w if i % 2 == 0 else d, 0.5, b); kiste(o + b * v(0, 0.52, (d if i % 2 == 0 else w) * 0.5), v((w if i % 2 == 0 else d) + 0.2, 0.1, 0.24), col(WERK), b)
	var u := umriss(w, h); var n := roundi(d / 0.5)
	for i in n + 1:
		var z := (float(i) / n - 0.5) * d; var pts := []; for q in u: pts.append(o + v(q.x, 0.55 + q.y, z))
		rohr(pts, 0.055 if i in [0, n] else 0.035, 0.055 if i in [0, n] else 0.035, EISEN * 0.8, 4)
	for q in [2, 4, 6]: for s in [-1, 1]: kiste(o + v(u[q].x * s, 0.55 + u[q].y, 0), v(0.05, 0.05, d), EISEN * 0.8)
	for i in n: for k in 6: if r.randf() < 0.42: for s in [-1, 1]:   # erhaltene Scheiben
		var z0 := (float(i) / n - 0.5) * d; var z1 := z0 + d / n - 0.03; var a: Vector2 = u[k + 1]; var e: Vector2 = u[k + 2] if k < 5 else u[7]; flaeche(o + v(a.x * s, 0.55 + a.y, z0), o + v(a.x * s, 0.55 + a.y, z1), o + v(e.x * s, 0.55 + e.y, z1), o + v(e.x * s, 0.55 + e.y, z0), col(Color(0.045, 0.085, 0.075, 0), 0.3), v(s, 0.6, 0))
	for y in [1.0, 1.7]: kiste(o + v(0, y, d * 0.5), v(w * (1.0 if y < 1.2 else 0.86), 0.05, 0.05), EISEN * 0.8)
	for x in [-0.32, 0.32]: kiste(o + v(x, 0.55 + h * 0.42, d * 0.5), v(0.05, h * 0.84, 0.05), EISEN * 0.8)
	firstkamm(o + UP * (0.55 + h), d); for x in [-1, 1]: fiale(o + v(x * w * 0.5, 0.5, d * 0.5), 0.85)

func kraeutergarten(l: int) -> void:
	meta["fuss"] = [Vector2(1.6, 1.5), 0.5]; var x0 := 0.0 if l == 1 else -1.75
	glashaus(v(x0, 0, -0.3), 2.8, 3.0, 2.7); for x in [-0.72, 0.72]: beet(v(x0 + x, 0.25, -0.3), 0.85, 2.4)
	zeichen("pollen", v(x0, 1.0, 0), 0.8); zeichen("kraut", v(x0, 1.0, 0.5), 1.0); arbeit(x0, 2.0, x0 + 0.6, 0.9); krug(v(x0 + 1.0, 0, 1.7), 0.42); krug(v(x0 + 1.4, 0, 1.55), 0.32)
	if l == 1: return
	var orte := [v(1.2, 0, -0.9), v(2.6, 0, 0.2), v(1.0, 0, 1.4)]
	if l > 2: orte += [v(2.5, 0, 2.3), v(-1.2, 0, 2.9)]; hof(); beet(v(-2.8, 0, 2.7), 1.2, 0.7); laterne(v(-0.35, 1.0, 1.5), 0.8)
	for o in orte: obstbaum(o, rnd(0.85, 1.05))
	gitter(v(0.2, 0, -1.9), v(3.4, 0, -1.9))

func obstbaum(o: Vector3, k: float) -> void:
	steinring(o, 0.42, 0.16, 9, 0.12)
	var w := v(rnd(-.15, .15), 1.0 * k, rnd(-.15, .15)); rohr([o, o + w * 0.5 + v(0.08, 0, 0), o + w], 0.2 * k, 0.13 * k, HOLZ, 7, 0.3, 0.12)
	for i in 7:
		var a := i * 0.9 + rnd(-.2, .2); var d := v(cos(a), 0, sin(a)); var e := o + w + d * rnd(0.6, 0.95) * k + UP * rnd(0.35, 1.05) * k
		var ast := bogen(o + w, e, UP * 0.15 + d * 0.1, 4); rohr(ast, 0.08 * k, 0.02, HOLZ, 5, 0.3, 0.15)
		for q in 2: rohr([ast[3], e + v(rnd(-.4, .4), rnd(-0.05, 0.35), rnd(-.4, .4)) * k], 0.03, 0.01, HOLZ, 3)
		if i % 2 == 0: rund(e + UP * -0.22, [Vector2(0, 0), Vector2(0.075, 0.05), Vector2(0.08, 0.1), Vector2(0, 0.17)], 6, Color(0.20, 0.03, 0.02, 0) if i % 4 else Color(1.0, 0.33, 0.07, 0.4), 0.2)

## Zimmerei: offene Sägehalle auf Steinpfeilern, Stamm auf dem Schlitten vor dem Sägeblatt, Bretterstapel.
func zimmerei(l: int) -> void:
	for x in [-1.6, 0.0, 1.6]: for z in [-1.5, 0.85]: pfeilerstumpf(v(x, 0, z), 0.75); krumm(v(x, 0.7, z), v(x, 2.0, z), 0.12, HOLZ, 0.02)
	for z in [-1.5, 0.85]: kiste(v(0, 2.0, z), v(3.7, 0.2, 0.2), col(HOLZ)); for x in [-1.6, 0.0, 1.6]: for s in [-1, 1]: if absf(x + s * 0.3) < 1.7: kiste(v(x + s * 0.28, 1.72, z), v(0.1, 0.75, 0.1), col(HOLZ), dreh(0, 0, -s * 0.8))
	wand(v(0, 0, -1.55), 3.3, 1.9, Basis())
	quer(v(0, 0, -0.32), func():
		asche = -0.12; dach(Vector3.ZERO, 3.0, 2.05, 2.1, 1.6); firstkamm(UP * 4.25, 3.8)
		for i in 9: var x := -1.1 + i * 0.27; var hh := ry(absf(x), 1.6, 2.1) - 0.1; if hh > 0.1 and i % 4 != 3: kiste(v(x, 2.05 + hh * 0.5, 1.6), v(0.25, hh, 0.07), col(HOLZ * 1.4, 0.4)))
	for z in [0.0, 0.42]: kiste(v(-0.2, 0.42, z + 1.5), v(3.4, 0.1, 0.1), col(HOLZ * 1.4)); for x in [-1.6, -0.6, 0.6, 1.3]: kiste(v(x, 0.2, z + 1.5), v(0.12, 0.4, 0.12), col(HOLZ))
	stamm(v(-1.75, 0.75, 1.7), v(0.45, 0.75, 1.7), 0.27, HOLZ * 1.5); kiste(v(1.05, 0.62, 1.7), v(1.1, 0.3, 0.42), col(SCHNITT * 0.8))
	blatt(v(0.62, 0.75, 1.7), 0.62, 20, Z_AUF); kiste(v(0.62, 0.35, 1.52), v(0.5, 0.6, 0.14), EISEN); zeichen("spaene", v(0.7, 0.9, 1.9), 1.0)
	arbeit(-0.4, 2.6, -0.4, 1.7); licht(0, 1.4); laterne(v(-1.6, 1.8, 1.05), 0.8); bretter(v(-0.8, 0, -0.5), 6, 1.4); bretter(v(0.9, 0, -0.3), 4, 1.2); stapel(v(2.35, 0, -0.6), 4, 1.8, 0.16)
	if l > 1: pultdach(v(-2.75, 0, -0.7), 1.4, 1.9, 1.7, 2.3); bretter(v(-2.75, 0, -0.75), 7, 1.2, true); stapel(v(-2.7, 0, 1.5), 3, 1.2, 0.17)
	if l > 2: hof(); bretter(v(2.4, 0, 2.4), 6, 1.6); bretter(v(-2.4, 0, 2.7), 4, 1.5); hackklotz(v(1.0, 0, 2.8))

func pfeilerstumpf(p: Vector3, h: float) -> void: kiste(p + UP * h * 0.5, v(0.42, h, 0.42), col(QUADER * 1.1), Basis(), 0.85); kiste(p + UP * h, v(0.46, 0.1, 0.46), col(WERK)); kiste(p + UP * 0.1, v(0.55, 0.2, 0.55), col(WERK * 0.8))

func bretter(o: Vector3, n: int, lang: float, tief := false) -> void:
	for y in n:
		for k in 3: var q := (k - 1) * 0.25; kiste(o + (v(q, 0.1 + y * 0.12, rnd(-.05, .05)) if tief else v(rnd(-.05, .05), 0.1 + y * 0.12, q)), v(0.23, 0.07, lang) if tief else v(lang, 0.07, 0.23), col(SCHNITT * 0.62, 0.25))
		for s in [-1, 1]: kiste(o + (v(0, 0.04 + y * 0.12, s * lang * 0.35) if tief else v(s * lang * 0.35, 0.04 + y * 0.12, 0)), v(0.8, 0.05, 0.07) if tief else v(0.07, 0.05, 0.8), HOLZ)

func blatt(o: Vector3, ra: float, z: int, b: Basis) -> void:
	rund(o, [Vector2(0.0, -0.02), Vector2(ra, -0.02), Vector2(ra, 0.02), Vector2(0, 0.021)], z * 2, KLINGE * 0.8, 0.12, b); rund(o, [Vector2(ra * 0.24, -0.06), Vector2(ra * 0.24, 0.06), Vector2(0, 0.07)], 10, EISEN, 0.1, b)
	for i in z: var q := b * dreh(0, i * TAU / z, 0); kiste(o + q * v(ra + 0.03, 0, 0.02), v(0.13, 0.035, 0.13), KLINGE, q * dreh(0, 0.7, 0))

## Köhlerei: steinerne Schachtöfen mit glühendem Mundloch, eiserne Reifen, dichter Qualm.
func brennofen(o: Vector3, k: float) -> void:
	var prof := [Vector2(1.3, 0), Vector2(1.34, 0.9), Vector2(1.12, 1.8), Vector2(0.7, 2.7), Vector2(0.46, 3.4), Vector2(0.44, 4.0)].map(func(p): return p * k)
	rund(o, prof.map(func(p): return Vector2(p.x * 0.94, p.y)), 16, QUADER * 0.3); var h: float = prof[-1].y; var y := 0.0; var i := 0
	while y < h - 0.1:
		var ra := 0.0; var nei := 0.0
		for j in 5: if y >= prof[j].y - 0.001 and y <= prof[j + 1].y: ra = lerpf(prof[j].x, prof[j + 1].x, (y - prof[j].y) / (prof[j + 1].y - prof[j].y)); nei = atan2(prof[j].x - prof[j + 1].x, prof[j + 1].y - prof[j].y)
		var n := maxi(8, int(TAU * ra / 0.4))
		for q in n: var a := (q + 0.5 * (i % 2)) * TAU / n; kiste(o + v(cos(a) * ra * 0.97, y + 0.13, sin(a) * ra * 0.97), v(TAU * ra / n - 0.02, 0.25, 0.16), col(QUADER * 0.95, 0.3), Basis(UP, -a + PI / 2) * dreh(-nei, 0, 0))
		y += 0.265; i += 1
	for e in [[0.95, 1.36], [1.85, 1.13], [2.75, 0.73]]: rund(o + UP * e[0] * k, [Vector2(e[1] * k + 0.03, -0.05), Vector2(e[1] * k + 0.09, -0.05), Vector2(e[1] * k + 0.07, 0.05), Vector2(e[1] * k, 0.05)], 16, EISEN)
	rund(o + UP * h, [Vector2(0.44 * k, -0.1), Vector2(0.6 * k, 0), Vector2(0.6 * k, 0.13), Vector2(0.36 * k, 0.13), Vector2(0.34 * k, 0)], 12, WERK)
	portal(o + v(0, 0, 1.28 * k), 0.75 * k, 1.15 * k, Basis(), false, Color(1.0, 0.32, 0.05, 0.7)); zeichen("qualm", o + UP * (h + 0.3), k); zeichen("glut", o + v(0, 0.6 * k, 1.5 * k), 1.2 * k)
	for a in [0.0, 0.9]: for yy in [0.55, 1.4]: var ra2: float = (1.36 if yy < 1 else 1.2) * k; kiste(o + v(cos(a) * ra2, yy * k, sin(a) * ra2), v(0.14, 0.14, 0.1), Color(1.0, 0.30, 0.05, 0.6), Basis(UP, -a + PI / 2))

func koehlerei(l: int) -> void:
	brennofen(v(-0.2, 0, -0.5), 1.0); kohle(v(1.6, 0, 1.0), 0.9); stapel(v(1.9, 0, -0.7), 4, 1.6, 0.15); arbeit(-0.9, 2.0, -0.2, 0.8); licht(-0.2, 1.8, 2.2)
	rohr([v(1.35, 0.4, 1.3), v(1.1, 1.35, 1.75)], 0.03, 0.03, HELL, 5); kiste(v(1.42, 0.3, 1.2), v(0.26, 0.34, 0.05), EISEN * 1.3, dreh(0.4, 0.5, 0))
	if l > 1: brennofen(v(-2.6, 0, -0.75), 0.68); stapel(v(-2.7, 0, 1.2), 3, 1.1, 0.15)
	if l > 2: hof(); brennofen(v(2.5, 0, 1.9), 0.52); kohle(v(-2.4, 0, 2.6), 0.8); for p in [v(1.2, 0, 2.7), v(1.6, 0, 2.95)]: sack(p, 0.5, LEDER * 0.6)

func kohle(o: Vector3, k: float) -> void:
	for i in 34: var a := i * 2.4; var q := 0.17 * sqrt(i) * k; kiste(o + v(cos(a) * q, maxf(0.04, (0.6 - q * 0.65) * k), sin(a) * q), Vector3.ONE * rnd(0.18, 0.3) * k, col(HOLZ * 0.45, 0.4), dreh(rnd(0, 3), rnd(0, 3), 0))

## Festplatz: Ruine eines Kreuzgangs um ein großes Feuer, lange Tische, Banner.
func festplatz(l: int) -> void:
	meta["fuss"] = [Vector2(1.4, 0.4), 0.6]
	for i in 3: freibogen(v(-1.45 + i * 1.45, 0, -1.7), 1.05, [2.7, 3.0, 2.7][i]); banner(v(-1.45 + i * 1.45, 1.75, -1.55), 0.5, 1.0)
	freibogen(v(-1.95, 0, -0.75), 1.05, 2.4, R90)
	for k in 3: rund(v(0, k * 0.14, 0.1), [Vector2(1.35 - k * 0.25, 0), Vector2(1.35 - k * 0.25, 0.14), Vector2(0, 0.141)], 8, WERK * (0.7 + 0.1 * k), 0.15, Basis(UP, PI / 8))
	rund(v(0, 0.42, 0.1), [Vector2(0.18, 0), Vector2(0.14, 0.35), Vector2(0.55, 0.62), Vector2(0.62, 0.8), Vector2(0.52, 0.78)], 10, EISEN); glutbett(v(0, 1.12, 0.1), 0.5, 18)
	zeichen("flamme", v(0, 1.2, 0.1), 1.15); zeichen("glut", v(0, 1.4, 0.3), 2.2); licht(0, 1.2, 3.0); tisch(v(0.2, 0, 2.15), 1.8)
	if l > 1:
		at = Transform3D(Basis(UP, PI / 2), v(-2.6, 0, 1.2)); tisch(Vector3.ZERO, 1.9, false); at = Transform3D(); freibogen(v(2.0, 0, -0.75), 1.05, 2.4, R90); fass(v(1.85, 0, 0.9), 0.3, 0.75); fass(v(2.3, 0, 0.6), 0.3, 0.75); fass(v(2.1, 0.75, 0.75), 0.25, 0.5)
	if l > 2:
		hof(); for x in [-3.0, 2.9]: feuerschale(v(x, 0, 2.7 if x < 0 else 1.3))
		at = Transform3D(Basis(UP, PI / 2), v(2.6, 0, 2.5)); tisch(Vector3.ZERO, 1.2, false); at = Transform3D()

func feuerschale(o: Vector3) -> void:
	for i in 3: var a := i * TAU / 3; rohr([o + v(cos(a) * 0.3, 0, sin(a) * 0.3), o + v(cos(a) * 0.08, 0.5, sin(a) * 0.08), o + v(cos(a) * 0.28, 0.95, sin(a) * 0.28)], 0.035, 0.03, EISEN, 5)
	rund(o + UP * 0.75, [Vector2(0.12, 0), Vector2(0.3, 0.12), Vector2(0.34, 0.24), Vector2(0.27, 0.2)], 9, EISEN); glutbett(o + UP * 0.9, 0.24, 8); zeichen("flamme", o + UP * 0.95, 0.5); zeichen("glut", o + UP * 1.0, 0.9)

## Altar: gotischer Schrein auf Stufen, trauernde Steinfiguren, Glut im Bogen, Kerzen.
func altar(l: int, kern := Color(1.0, 0.31, 0.05, 0.75)) -> void:
	meta["fuss"] = [Vector2(1.0, 0.5), 0.6]
	for k in 3: kiste(v(0, 0.08 + k * 0.16, -0.1 - k * 0.12), v(3.0 - k * 0.5, 0.17, 2.7 - k * 0.5), col(WERK * (0.62 + 0.1 * k), 0.1))
	at = Transform3D(Basis(), v(0, 0.48, -0.75)); freibogen(Vector3.ZERO, 0.95, 2.7); feld(v(0, 0, -0.12), 0.95, 2.7, Basis(), HOLZ * 0.5)
	gewaende(v(0, 0.75, -0.05), 0.42, 1.35, Basis(), 0.1, 0.14); feld(v(0, 0.75, 0.0), 0.42, 1.35, Basis(), kern); fiale(v(0, 2.85, 0), 1.3)
	for s in [-1, 1]: trauernde(v(s * 1.02, 0, 0.1), 1.0, -s)
	at = Transform3D(); kiste(v(0, 0.78, 0.05), v(1.25, 0.6, 0.55), col(QUADER)); kiste(v(0, 1.1, 0.05), v(1.45, 0.1, 0.7), col(WERK)); kiste(v(0, 1.0, 0.36), v(0.42, 0.35, 0.02), col(ROT * 0.6))
	rund(v(0, 1.15, 0.05), [Vector2(0.1, 0), Vector2(0.24, 0.12), Vector2(0.2, 0.12)], 9, EISEN); zeichen("flamme", v(0, 1.25, 0.05), 0.35); zeichen("glut", v(0, 1.6, 0.3), 1.6)
	for i in 14 + l * 5: var a := rnd(0.1, PI - 0.1); var q := rnd(1.05, 1.5); kerze(v(cos(a) * q, 0.16 if q < 1.25 else 0.0, sin(a) * q * 0.95 + 0.05), rnd(0.12, 0.34))
	for s in [-1, 1]: kerze(v(s * 0.5, 1.15, 0.05), 0.3)
	arbeit(0, 2.1, 0, 0); licht(0, 1.4, 2.6)
	if l > 1: for s in [-1, 1]: freibogen(v(s * 1.75, 0, -0.9), 0.75, 2.2); feuerschale(v(s * 1.8, 0, 0.9))
	if l > 2: for s in [-1, 1]: banner(v(s * 1.75, 1.45, -0.72), 0.45, 0.95); trauernde(v(s * 2.6, 0.3, -0.5), 1.1, -s); kiste(v(s * 2.6, 0.15, -0.5), v(0.8, 0.3, 0.8), col(WERK * 0.8)); gitter(v(s * 1.0, 0, 2.3), v(s * 2.8, 0, 2.3))

func trauernde(o: Vector3, k: float, s: int) -> void:   # verhüllte Steinfigur, Kopf geneigt
	var c := WERK * 0.95; rund(o, [Vector2(0.27, 0), Vector2(0.23, 0.4), Vector2(0.18, 0.9), Vector2(0.24, 1.15), Vector2(0.2, 1.32), Vector2(0.09, 1.42)].map(func(p): return p * k), 9, c, 0.15)
	rund(o + v(s * 0.03, 1.36, 0.06) * k, [Vector2(0.1, 0), Vector2(0.15, 0.1), Vector2(0.13, 0.24), Vector2(0.03, 0.34)].map(func(p): return p * k), 8, c, 0.12, dreh(0.35, 0, 0)); scheibe(o + v(s * 0.03, 1.48, 0.2) * k, 0.085 * k, 7, HOLZ * 0.3, dreh(0.3, 0, 0) * Z_AUF)
	for t in [-1, 1]: rohr([o + v(t * 0.22, 1.18, 0.02) * k, o + v(t * 0.2, 0.92, 0.18) * k, o + v(t * 0.02, 0.98, 0.27) * k], 0.075 * k, 0.05 * k, c, 6)

# --- Ställe: Steinstall hinten (z −2 … −0,5), Pferch davor (pen_size in building_model.gd) ---
func pferch(l: int) -> void:
	var p: float = [1.8, 2.6, 3.3][l - 1]
	for s in [-1, 1]: zaun(v(s * p, 0, -0.4), v(s * p, 0, p))
	zaun(v(-p, 0, p), v(-0.6, 0, p)); zaun(v(0.6, 0, p), v(p, 0, p)); for s in [-1, 1]: pfeiler(v(s * 0.6, 0, p), 1.0)

func stallbau(h: float, hr: float, bogen_n: int) -> void:   # Bruchsteinstall mit Bogenreihe, First quer
	quer(v(0, 0, -1.25), func(): haus(Vector3.ZERO, 1.35, 3.3, h, hr))
	for i in bogen_n: portal(v((i - (bogen_n - 1) * 0.5) * 3.1 / bogen_n, 0, -0.57), 2.0 / bogen_n, h * 0.78, Basis(), false, HOLZ * 0.12)
	bogenfenster(v(1.65, h * 0.35, -1.25), 0.34, 0.75, R90); licht(0, 0.3, 2.4); laterne(v(0.0, h * 0.98, -0.3), 0.6, 1.6); arbeit(0.0, 0.4, -0.6, -0.8)

func heu(o: Vector3, k: float) -> void:
	rund(o + UP * k * 0.5 + v(-k * 0.45, 0, 0), [Vector2(0, 0), Vector2(k * 0.5, 0.001), Vector2(k * 0.52, k * 0.45), Vector2(k * 0.5, k * 0.9), Vector2(k * 0.25, k * 0.91), Vector2(0, k * 0.9)], 14, STROH * 0.7, 0.35, Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)))

func trog(o: Vector3, w: float) -> void: kiste(o + UP * 0.2, v(w, 0.4, 0.5), col(WERK * 0.8)); kiste(o + UP * 0.4, v(w - 0.16, 0.02, 0.34), HOLZ * 0.3); kiste(o + UP * 0.42, v(w - 0.3, 0.03, 0.26), col(STROH * 0.5))

func stall(_l: int) -> void: stallbau(1.6, 1.4, 3); pferch(1); heu(v(1.1, 0, 0.6), 0.7)

func rinderstall(l: int) -> void:   # hoher Stall, Heuraufe, Milchkannen, Rinderschädel am Giebel
	stallbau(1.85, 1.6, 2); pferch(l); trog(v(-0.9, 0, 0.9), 1.2)
	at = Transform3D(R90.scaled(Vector3.ONE * 0.7), v(1.78, 2.35, -1.25)); rund(Vector3.ZERO, [Vector2(0.09, -0.5), Vector2(0.14, -0.3), Vector2(0.2, 0.0), Vector2(0.22, 0.2), Vector2(0, 0.35)], 8, BEIN * 0.85); for s in [-1, 1]: rohr([v(s * 0.15, 0.2, 0), v(s * 0.55, 0.25, 0.05), v(s * 0.75, 0.6, 0.1)], 0.07, 0.01, BEIN * 0.7, 6); kiste(v(s * 0.1, 0.02, 0.17), v(0.09, 0.09, 0.05), HOLZ * 0.2)
	at = Transform3D()
	for i in l: heu(v([1.1, -1.7, 2.3][i], 0, [0.5, 1.6, 2.2][i]), 0.8)
	for i in l + 1: rund(v(1.5 - i * 0.32, 0, -0.1 + 0.1 * (i % 2)), [Vector2(0.14, 0), Vector2(0.15, 0.3), Vector2(0.08, 0.42), Vector2(0.11, 0.5), Vector2(0, 0.51)], 8, EISEN * 1.6)

func schafstall(l: int) -> void:   # langer niedriger Stall, Vliese auf der Stange, Wollsäcke
	stallbau(1.35, 1.5, 4); pferch(l); trog(v(0.9, 0, 0.9), 1.0)
	for n in l:
		var o := v([-1.0, 1.9, -2.2][n], 0, [0.6, 1.6, 2.2][n]); for s in [-1, 1]: krumm(o + v(s * 0.65, 0, 0), o + v(s * 0.65, 1.15, 0), 0.05)
		rohr([o + v(-0.75, 1.1, 0), o + v(0.75, 1.1, 0)], 0.04, 0.04, HOLZ, 5); for k in 2: vlies(o + v(-0.32 + k * 0.64, 1.14, 0.02))
	for i in l + 1: sack(v(1.45 - i * 0.42, 0, -0.1 + 0.12 * (i % 2)), 0.55, LEINEN * 0.85)

func vlies(p: Vector3) -> void: for y in 4: for x in 3: rund(p + v((x - 1) * 0.17 + rnd(-.03, .03), -0.14 - y * 0.16, 0.05), [Vector2(0, -0.1), Vector2(0.12, 0), Vector2(0.1, 0.12), Vector2(0, 0.17)], 6, BEIN * 0.75, 0.2)

func schweinestall(l: int) -> void:   # gedrungener Koben, Schlammloch, Futterfässer
	stallbau(1.15, 1.15, 3); pferch(l); trog(v(-1.0, 0, 0.35), 1.1)
	scheibe(v(0.55, 0.02, 1.0), 0.75, 12, LEDER * 0.16); steinring(v(0.55, 0, 1.0), 0.8, 0.09, 16, 0.1); zeichen("dunst", v(0.55, 0.2, 1.0), 0.45)
	for i in l: fass(v([1.5, -2.1, 2.7][i], 0, [0.0, 0.9, 1.9][i]), 0.28, 0.7); if i: trog(v([0, 1.9, -2.2][i], 0, [0, 0.4, 2.4][i]), 1.0)

func huehnerstall(l: int) -> void:   # runder Taubenturm mit Einfluglöchern, Leiter und Nestern
	achteck(v(0.55, 0, -1.0), 0.95, 2.5); helm(v(0.55, 2.5, -1.0), 1.0, 2.1); tuer(v(0.55, 0, 0.0), 0.5, 1.05)
	for i in 3: var b := Basis(UP, i * PI / 4); for y in [1.35, 1.85]: for x in [-0.2, 0.2]: feld(v(0.55, y, -1.0) + b * v(x, 0, 1.09), 0.2, 0.32, b, HOLZ * 0.12); kiste(v(0.55, y - 0.04, -1.0) + b * v(x, 0, 1.14), v(0.28, 0.05, 0.2), col(WERK), b)
	quer(v(-1.05, 0, -1.2), func(): haus(Vector3.ZERO, 1.2, 1.3, 1.0, 0.95)); feld(v(-1.05, 0.05, -0.5), 0.4, 0.55, Basis(), HOLZ * 0.12)
	kiste(v(-1.05, 0.16, -0.05), v(0.42, 0.05, 1.0), col(HELL), dreh(0.28, 0, 0)); for i in 4: kiste(v(-1.05, 0.08 + i * 0.075, 0.28 - i * 0.24), v(0.42, 0.04, 0.05), HOLZ)
	pferch(l); licht(0.4, 0.6, 2.2); laterne(v(0.95, 1.5, 0.05), 0.6, 1.4); arbeit(0.2, 0.9, 0.6, 0.0)
	for i in l + 1: nest(v([1.2, -0.9, 1.9, -2.3][i], 0, [0.9, 1.1, 1.9, 2.2][i]))

func nest(o: Vector3) -> void: rund(o, [Vector2(0.36, 0), Vector2(0.4, 0.14), Vector2(0.26, 0.2), Vector2(0.18, 0.08), Vector2(0, 0.07)], 11, STROH * 0.7, 0.45); for i in 3: rund(o + v(cos(i * 2.1) * 0.09, 0.08, sin(i * 2.1) * 0.09), [Vector2(0, 0), Vector2(0.075, 0.07), Vector2(0.05, 0.17), Vector2(0, 0.2)], 6, BEIN, 0.05)

## Farm: Bauernhaus aus Fachwerk über Bruchstein, Heuboden im Giebel, Heuballen, Vogelscheuche.
func hofgebaeude(l: int) -> void:
	mauer(v(0, 0, -0.4), 2.9, 2.8, 1.35); fachwerk(v(0, 1.35, -0.4), 3.1, 3.0, 0.85); asche = -0.12; dach(v(0, 0, -0.4), 2.6, 2.15, 2.6, 2.0); firstkamm(v(0, 4.85, -0.4), 3.4)
	for i in 12: var x := -1.4 + i * 0.255; var hh := ry(absf(x), 2.0, 2.6) - 0.05; if hh > 0.1: kiste(v(x, 2.2 + hh * 0.5, 1.08), v(0.24, hh, 0.08), col(HOLZ * 1.3, 0.4))
	kiste(v(0, 2.7, 1.12), v(0.8, 0.8, 0.06), HOLZ * 0.15); for i in 9: rund(v(rnd(-.33, .33), 2.3 + rnd(0, .3), 1.12), [Vector2(0, 0), Vector2(0.17, 0.1), Vector2(0, 0.25)], 6, STROH * 0.75, 0.4)   # Heuluke
	kiste(v(0, 3.55, 1.45), v(0.12, 0.12, 0.9), col(HOLZ)); rohr([v(0, 3.5, 1.8), v(0, 2.5, 1.8)], 0.02, 0.02, HELL, 4)
	portal(v(0, 0, 1.0), 1.15, 1.35); for z in [-1.1, 0.3]: gitterfenster(v(1.6, 1.75, z), 0.45, 0.45, R90)
	bogenfenster(v(1.45, 0.35, -0.4), 0.42, 0.75, R90); kamin(v(-0.9, 2.0, -1.2), 0.55, 2.9)
	licht(0, 2.1); licht(2.1, -0.2, 1.6); arbeit(-1.3, 2.3, -0.8, 1.6); heu(v(1.75, 0, 1.55), 0.7); heu(v(-1.6, 0, 1.5), 0.65); gabel(v(1.45, 0, 1.95))
	if l > 1:
		quer(v(-2.6, 0, -0.9), func(): haus(Vector3.ZERO, 1.6, 1.6, 1.3, 1.3)); portal(v(-2.6, 0, -0.1), 0.85, 1.1, Basis(), false, HOLZ * 0.12); heu(v(-2.9, 0, 1.2), 0.7); heu(v(2.6, 0, -0.7), 0.8); heu(v(2.7, 0, 0.3), 0.7); karren(v(-2.2, 0, 1.9))
	if l > 2: hof(); scheuche(v(2.6, 0, 2.5)); garbe(v(1.5, 0, 2.9)); for i in 3: garbe(v(-3.1 + i * 0.6, 0, 2.9))

func gabel(p: Vector3) -> void:   # Mistgabel, lehnt
	at = Transform3D(dreh(-0.25, 0.4, 0.1), p); rohr([v(0, 0, 0), v(0, 1.35, 0)], 0.025, 0.025, HELL, 5); kiste(v(0, 1.35, 0), v(0.26, 0.04, 0.04), EISEN * 1.4); for x in [-0.12, 0.0, 0.12]: rohr([v(x, 1.35, 0), v(x, 1.72, 0.03)], 0.016, 0.006, EISEN * 1.4, 4)
	at = Transform3D()

func garbe(o: Vector3) -> void: rund(o, [Vector2(0.24, 0), Vector2(0.11, 0.45), Vector2(0.24, 0.85), Vector2(0, 0.9)], 9, STROH * 0.7, 0.4); rund(o + UP * 0.42, [Vector2(0.13, 0), Vector2(0.13, 0.08)], 8, LEDER)

func karren(o: Vector3) -> void:
	at = Transform3D(dreh(0.12, 0.5, 0), o); kiste(v(0, 0.55, 0), v(0.8, 0.07, 1.3), col(HELL)); for s in [-1, 1]: kiste(v(s * 0.4, 0.72, 0), v(0.05, 0.3, 1.3), col(HELL * 0.8)); rad(v(s * 0.5, 0.42, -0.1), 0.42, 0.04, 0, X_AUF); rohr([v(s * 0.3, 0.55, 0.6), v(s * 0.3, 0.5, 1.4)], 0.035, 0.03, HOLZ, 5)
	for i in 9: rund(v(rnd(-.25, .25), 0.55, rnd(-.45, .45)), [Vector2(0, 0), Vector2(0.24, 0.1), Vector2(0, 0.36)], 6, STROH * 0.65, 0.4)
	at = Transform3D()

func scheuche(o: Vector3) -> void:   # leere Kutte am Kreuz
	krumm(o, o + UP * 2.1, 0.06); krumm(o + v(-0.8, 1.6, 0), o + v(0.8, 1.66, 0), 0.05); rund(o + UP * 0.6, [Vector2(0.38, 0), Vector2(0.27, 0.6), Vector2(0.22, 1.02), Vector2(0.06, 1.12)], 9, LEDER * 0.8, 0.4)
	for s in [-1, 1]: for i in 3: kiste(o + v(s * (0.3 + i * 0.17), 1.42, 0), v(0.16, rnd(0.3, 0.55), 0.05), col(LEDER * 0.8, 0.4), dreh(0, 0, rnd(-.1, .1)))
	rund(o + UP * 1.68, [Vector2(0.15, 0), Vector2(0.18, 0.14), Vector2(0.12, 0.32), Vector2(0, 0.42)], 8, LEDER * 0.7, 0.2); scheibe(o + v(0, 1.83, 0.17), 0.1, 7, HOLZ * 0.2, Z_AUF)

## Steinbruch: Bruchwand mit Stufen, Tretkran, behauene Blöcke und halbfertige Säulen.
func steinbruch(l: int) -> void:
	for ix in 11: for iz in 4:
		var x := -2.05 + ix * 0.41; var z := -1.85 + iz * 0.38 + 0.19 * (ix % 2); var h := (3.9 - iz * 0.75 - 0.35 * absf(x - 0.3)) * rnd(0.8, 1.12)
		if iz == 3 and ix % 3 != 0: h = rnd(0.25, 0.7)
		hexp(v(x, 0, z), 0.245, maxf(0.2, h), col(STEIN * 1.1, 0.3))
	for y in [1.35, 2.3]: kiste(v(0.9, y, -0.35 - y * 0.12), v(2.0, 0.07, 0.5), col(HELL * 0.8))
	for x in [0.0, 1.8]: krumm(v(x, 0, -0.2), v(x, 2.7, -0.45), 0.05, HOLZ, 0.02)   # Gerüst
	for i in 7: kiste(v(1.45, 0.2 + i * 0.2, 0.16 - i * 0.055), v(0.4, 0.04, 0.05), HELL)
	for s in [-1, 1]: rohr([v(1.45 + s * 0.2, 0, 0.22), v(1.45 + s * 0.2, 1.6, -0.22)], 0.03, 0.03, HELL, 5)
	kiste(v(-1.15, 0.12, 0.6), v(1.2, 0.24, 1.2), col(WERK * 0.7)); krumm(v(-1.15, 0.2, 0.5), v(-1.15, 3.3, 0.5), 0.13, HOLZ, 0.01); krumm(v(-1.2, 3.1, 0.2), v(-0.75, 3.7, 2.0), 0.1, HOLZ, 0.01); krumm(v(-1.15, 1.9, 0.5), v(-0.9, 3.45, 1.4), 0.07, HOLZ, 0.01)
	rad(v(-1.45, 1.05, 0.5), 0.75, 0.16, 0, X_AUF); rohr([v(-0.77, 3.65, 1.9), v(-0.77, 1.5, 1.9)], 0.03, 0.03, HELL, 4); kiste(v(-0.77, 1.2, 1.9), v(0.62, 0.45, 0.5), col(WERK), dreh(0, 0.4, 0)); for b in [0.4, 0.4 + PI / 2]: kiste(v(-0.77, 1.21, 1.9), v(0.66, 0.5, 0.05), EISEN * 0.8, dreh(0, b, 0))
	bloecke(v(1.0, 0, 1.2), 4); arbeit(0.3, 1.9, 0.8, 1.2); licht(0, 1.6, 2.4); laterne(v(0.02, 1.9, -0.3), 0.7, 1.6)
	if l > 1: pultdach(v(-2.85, 0, -0.9), 1.3, 1.6, 1.7, 2.3); bloecke(v(-2.8, 0, -0.6), 5); saeule(v(2.6, 0, -0.4), 1.5); saeule(v(3.0, 0, 0.3), 0.9)
	if l > 2: hof(); bloecke(v(-2.5, 0, 2.5), 6); at = Transform3D(dreh(0, 0.6, PI / 2), v(3.0, 0.26, 2.0)); saeule(Vector3.ZERO, 1.4); at = Transform3D(); trauernde(v(1.6, 0, 2.7), 0.95, 1)

func saeule(o: Vector3, h: float) -> void: rund(o, [Vector2(0.32, 0), Vector2(0.32, 0.14), Vector2(0.22, 0.2), Vector2(0.21, h)], 8, WERK, 0.12); scheibe(o + UP * h, 0.21, 8, WERK * 1.1)

func bloecke(o: Vector3, n: int) -> void:
	for i in n: kiste(o + v([0.0, 0.62, 0.3, -0.45, 0.5, 0.05][i], [0.21, 0.21, 0.62, 0.2, 0.2, 1.0][i], [0.0, 0.1, 0.05, 0.4, 0.55, 0.05][i]), v(0.6, 0.41, 0.48) * rnd(0.88, 1.0), col(WERK * 1.05, 0.2), dreh(0, rnd(-.25, .25), 0))

## Brunnen der Wohnwabe: achteckige Brüstung, Steinpfeiler, Turmhelm.
func brunnen(_l: int) -> void:
	kiste(v(0, 0.05, 0.05), v(1.7, 0.1, 1.7), col(WERK * 0.7)); achteck(v(0, 0.08, 0.05), 0.55, 0.62); scheibe(v(0, 0.71, 0.05), 0.42, 10, HOLZ * 0.12)
	for x in [-1, 1]: for z in [-1, 1]: kiste(v(x * 0.52, 0.95, 0.05 + z * 0.52), v(0.16, 1.75, 0.16), col(WERK * 0.9)); kiste(v(x * 0.52, 1.72, 0.05 + z * 0.52), v(0.26, 0.1, 0.26), col(WERK))
	for i in 4: var b := Basis(UP, i * PI / 2); kiste(v(0, 1.85, 0.05) + b * v(0, 0, 0.52), v(1.3, 0.16, 0.18), col(HOLZ), b)
	dachrund(v(0, 1.88, 0.05), [Vector2(0.98, 0), Vector2(0.66, 0.35), Vector2(0.32, 0.95), Vector2(0.03, 1.6)], DACH, 0.07, 0.6); spitze(v(0, 3.4, 0.05), 0.7)
	rohr([v(0.05, 1.85, 0.05), v(0.05, 1.05, 0.05)], 0.02, 0.02, EISEN, 4); fass(v(0.05, 0.8, 0.05), 0.14, 0.26); fass(v(0.95, 0, 0.8), 0.17, 0.32)

## Fischerhütte: Bretterhaus auf Pfählen, Netze und Fische am Gestell, Kahn daneben.
func fischerhuette(_l: int) -> void:
	kiste(v(-0.5, 0.55, -0.2), v(2.5, 0.12, 2.9), HOLZ); for i in 9: kiste(v(-1.6 + i * 0.275, 0.63, -0.1), v(0.255, 0.07, 3.1), col(HELL * 0.7, 0.4))
	for x in [-1.6, 0.6]: for z in [-1.4, 0.0, 1.3]: krumm(v(x, 0, z), v(x, 0.9 if z > 1 else 0.6, z), 0.11)
	at = Transform3D(Basis(), v(-0.5, 0.62, -0.6)); kiste(v(0, 0.75, 0), v(1.8, 1.5, 1.7), HOLZ * 0.5)
	for i in 8: for s in [0, 1]: var b := Basis(UP, s * PI / 2); kiste(b * v(-0.84 + i * 0.24, 0.75, 0.9 if s == 0 else 0.94), v(0.225, 1.5, 0.08), col(HOLZ * 1.4, 0.4), b)
	for i in 8: var x := -0.84 + i * 0.24; var hh := ry(absf(x), 1.25, 1.9) - 0.05; if hh > 0.1: kiste(v(x, 1.5 + hh * 0.5, 0.9), v(0.225, hh, 0.08), col(HOLZ * 1.4, 0.4))
	asche = -0.12; dach(Vector3.ZERO, 1.5, 1.5, 1.9, 1.25); firstkamm(UP * 3.5, 2.2); tuer(v(-0.1, 0, 0.95), 0.6, 1.2); gitterfenster(v(0.98, 0.9, 0.0), 0.45, 0.45, R90); at = Transform3D()
	laterne(v(0.55, 1.75, 0.75), 0.7); licht(-0.5, 1.7)
	for i in 4: kiste(v(-0.6, 0.12 + i * 0.14, 1.95 - i * 0.12), v(0.8, 0.05, 0.16), col(HELL * 0.7))
	for z in [-0.9, 0.7]: krumm(v(1.55, 0, z), v(1.55, 1.75, z), 0.06)
	rohr([v(1.55, 1.7, -1.05), v(1.55, 1.7, 0.85)], 0.04, 0.04, HOLZ, 5); for i in 5: fisch(v(1.55, 1.62, -0.7 + i * 0.32))
	at = Transform3D(dreh(0, 0.55, 0.12), v(0.95, 0.28, 2.0))   # Kahn
	var R := func(i: int, k: int) -> Vector3: var t := i / 8.0 * 2.0 - 1.0; var a := PI + k / 6.0 * PI; var b := 0.42 * (1.0 - t * t * 0.95); return v(cos(a) * b, sin(a) * 0.32 + 0.28 + 0.2 * t * t, t * 1.15)
	for i in 8: for k in 6: var m := ((R.call(i, k) + R.call(i + 1, k + 1)) as Vector3) * 0.5; flaeche(R.call(i, k), R.call(i + 1, k), R.call(i + 1, k + 1), R.call(i, k + 1), col(HELL * 0.7, 0.35), v(m.x, m.y - 0.35, 0)); flaeche(R.call(i, k), R.call(i + 1, k), R.call(i + 1, k + 1), R.call(i, k + 1), col(HOLZ), v(-m.x, 0.35 - m.y, 0))
	for z in [-0.4, 0.4]: kiste(v(0, 0.24, z), v(0.72, 0.05, 0.18), col(HELL))
	at = Transform3D()
	korbfisch(v(-1.75, 0, 1.9)); arbeit(0.4, 1.6, 1.4, 0.3)

func fisch(p: Vector3) -> void: rund(p, [Vector2(0.01, 0), Vector2(0.03, -0.06), Vector2(0.085, -0.25), Vector2(0.06, -0.42), Vector2(0, -0.5)], 6, KLINGE * 0.7, 0.15); kiste(p + UP * -0.02, v(0.03, 0.12, 0.14), KLINGE * 0.6, Basis(), 1.6)

func korbfisch(p: Vector3) -> void: rund(p, [Vector2(0.26, 0), Vector2(0.35, 0.34), Vector2(0.28, 0.33)], 10, STROH * 0.55, 0.4); for i in 4: rohr([p + v(rnd(-.12, .12), 0.28, rnd(-.12, .12)), p + v(rnd(-.26, .26), 0.52, rnd(-.26, .26))], 0.06, 0.015, KLINGE * 0.7, 5)


# --- Tor (gate.gd): Mitte am Boden, +z = Dorfseite. Öffnung 5,2 m, Steg 6,8 m und Oberdeck 8,4 m hoch (gate_nest.gd) ---
const TOR_W := 5.2
const TOR_H := 6.15
const SCHNEE := Color(0.6, 0.6, 1.0, 0.0)

func tor(l: int) -> void:
	torbau(l)
	for s in [-1, 1]: torfluegel(l, s)
	if l > 1: riegel(2.5, l)
	if l > 3: riegel(4.0, l)

func tor_offen(l: int) -> void:   # aufgebrochen: Flügel liegen im Dorf, Splitter in den Angeln
	torbau(l)
	for s in [-1, 1]:
		at = Transform3D(dreh(1.5, s * 0.16, 0) * Basis(UP, PI), v(s * 0.12, 0.2 + 0.1 * s, 0.7 + s * 0.35)); torfluegel(l, -s); at = Transform3D()
		for i in 5: kiste(v(s * (2.5 - i * 0.12), rnd(0.4, 5.0), -0.1), v(rnd(0.12, 0.3), rnd(0.4, 1.1), 0.1), col(HOLZ), dreh(0, 0, rnd(-0.3, 0.3)), 0.2)

func bogenhoehe(x: float) -> float:   # Höhe des Torbogens an der Stelle x
	return TOR_H - 0.866 * TOR_W + sqrt(maxf(TOR_W * TOR_W - pow(absf(x) + TOR_W * 0.5, 2), 0.0))

func torfluegel(l: int, s: int) -> void:
	var n := 7 if l == 1 else 9; var b := TOR_W * 0.5 / n
	var c := EISEN * 0.9 if l > 3 else HOLZ * (1.9 if l == 1 else 1.6)
	for i in n:
		var x := (i + 0.5) * b; var h := bogenhoehe(x) - (rnd(0.25, 0.8) if l == 1 else 0.05)
		kiste(v(s * x, h * 0.5 + 0.06, -0.1), v(b - (0.05 if l == 1 else 0.015), h, 0.16), col(c, 0.35), dreh(0, 0, rnd(-0.012, 0.012) if l == 1 else 0.0))
		if l == 1: kiste(v(s * x, h + 0.2, -0.1), v(b - 0.05, 0.34, 0.16), col(c, 0.3), Basis(), 0.1)
	var m := s * TOR_W * 0.25
	if l < 3:
		for y in [0.6, 3.9] if l == 1 else [0.6, 2.2, 3.8]: kiste(v(m, y, 0.05), v(TOR_W * 0.47, 0.26, 0.14), col(HOLZ * 1.3), dreh(0, 0, rnd(-0.02, 0.02)))
		kiste(v(m, 2.25, 0.03), v(0.22, 3.9, 0.1), col(HOLZ * 1.3), dreh(0, 0, -s * 0.6))
	for y in [0.45, 2.0, 3.55, 4.6] if l > 1 else []:   # Eisenbänder mit Spitzen und Nägeln
		var w := minf(TOR_W * 0.5, sqrt(TOR_W * TOR_W - pow(maxf(y + 0.15 - TOR_H + 0.866 * TOR_W, 0.0), 2)) - TOR_W * 0.5) - 0.12
		kiste(v(s * (w * 0.5 + 0.06), y, 0.03 if l > 2 else 0.12), v(w, 0.16 if l == 2 else 0.26, 0.06), EISEN * 1.2)
		if l > 2: for i in int(w / 0.3): kiste(v(s * (i * 0.3 + 0.25), y, 0.12), v(0.08, 0.1, 0.08), EISEN * 1.5, Z_AUF, 0.1)
	if l > 3:   # Blendmaßwerk und Dornen auf dem Eisen
		for q in [[0.62, 2.85], [1.85, 2.45]]: gewaende(v(s * q[0], 0.75, 0.02), 0.85, q[1], Basis(), 0.08, 0.08, EISEN * 1.25)
		for y in [1.25, 2.8]: for x in [0.62, 1.85]: rund(v(s * x, y, 0.0), [Vector2(0.17, 0), Vector2(0.13, 0.09), Vector2(0.05, 0.14), Vector2(0, 0.3)], 6, EISEN * 1.2, 0.1, Z_AUF)
	rund(v(s * 0.24, 1.5, 0.1), [Vector2(0.11, -0.02), Vector2(0.15, 0.0), Vector2(0.11, 0.02), Vector2(0.11, -0.02)], 10, EISEN * 1.2, 0.1, Z_AUF)

func riegel(y: float, l: int) -> void:
	kiste(v(0, y, 0.34), v(4.7, 0.3, 0.24), col(HOLZ * 1.7) if l < 5 else EISEN * 1.2, dreh(0, 0, 0.01))
	for x in [-1.9, -0.55, 0.55, 1.9]: kiste(v(x, y - 0.12, 0.3), v(0.13, 0.42, 0.42), EISEN * 1.3)

func torbau(l: int) -> void:
	if l == 1:   # krumme Stämme, Spitzbogen aus Knaggen
		for s in [-1, 1]:
			krumm(v(s * 2.95, 0, 0), v(s * 2.9, 6.6, 0), 0.27); krumm(v(s * 3.1, 0, 0.75), v(s * 2.95, 3.4, 0.15), 0.14)
			rohr([v(s * 2.8, 2.6, 0.12), v(s * 2.35, 4.4, 0.12), v(s * 1.4, 5.7, 0.12), v(0, 6.5, 0.12)], 0.17, 0.14, HOLZ * 1.2, 6, 0.25, 0.08)
			for y in [1.1, 3.2]: rund(v(s * 2.93, y, 0), [Vector2(0.31, 0), Vector2(0.31, 0.14)], 8, EISEN, 0.1)
	else:
		var y := 0.0; var tief := 0.8 + 0.1 * l
		while y < 6.5:
			var rh := minf(0.37, 6.5 - y); var ym := y + rh * 0.5; var hs := TOR_H - 0.866 * TOR_W
			var hw := TOR_W * 0.5 if ym < hs else maxf(sqrt(maxf(TOR_W * TOR_W - pow(ym - hs, 2), 0.0)) - TOR_W * 0.5, 0.0)
			for s in [-1, 1]:
				var x := hw
				kiste(v(s * (hw + 3.3) * 0.5, ym, 0), v(3.3 - hw, rh, tief - 0.12), QUADER * 0.35)
				while x < 3.28:
					var bw := minf(rnd(0.4, 0.75), 3.3 - x)
					if 3.3 - x - bw < 0.2: bw = 3.3 - x
					kiste(v(s * (x + bw * 0.5), ym, 0), v(bw - 0.025, rh - 0.025, tief + rnd(0.0, 0.1)), col(QUADER, 0.28)); x += bw
			y += rh
		gewaende(v(0, 0, tief * 0.5 + 0.04), TOR_W, TOR_H, Basis(), 0.26, 0.24)
		if l > 2: gewaende(v(0, 0, tief * 0.5 - 0.02), TOR_W + 0.5, TOR_H + 0.3, Basis(), 0.2, 0.42, WERK * 0.8)
		for s in [-1, 1]: strebe(v(s * 3.35, 0, tief * 0.5 - 0.05), 5.4 if l > 2 else 3.6)
	var deep: float = [1.2, 1.8, 2.6][mini(l, 3) - 1]; var vorn := -1.4 + deep
	steg(6.8, 6.6, -1.4, vorn, l)
	if l == 1:
		for x in [-3.0, -1.5, 0.0, 1.5, 3.0]: krumm(v(x, 6.7, -1.32), v(x + rnd(-.05, .05), 7.95, -1.36), 0.075)
		for h in [7.3, 7.8]: kiste(v(0, h, -1.32), v(6.5, 0.13, 0.07), col(HOLZ * 1.6), dreh(0, 0, 0.012))
	else: zinnen(6.8, 6.6, l)
	if l > 2:
		for h in [7.1, 7.4]: kiste(v(0, h, vorn - 0.08), v(6.4, 0.035, 0.035), EISEN)
		for i in 27: rohr([v(-3.2 + i * 0.246, 6.8, vorn - 0.08), v(-3.2 + i * 0.246, 7.52, vorn - 0.08)], 0.022, 0.008, EISEN, 4)
		fass(v(2.75, 6.8, 0.55), 0.24, 0.6); for i in 5: rohr([v(2.75 + rnd(-.1, .1), 7.2, 0.55 + rnd(-.1, .1)), v(2.75 + rnd(-.2, .2), 7.95, 0.55 + rnd(-.2, .2))], 0.018, 0.018, HELL, 4)
	if l > 3:
		for s in [-1, 1]:
			fiale(v(s * 3.2, 6.75, vorn - 0.05), 1.15); banner(v(s * 3.0, 6.45, vorn + 0.02), 0.62, 2.3)
			if l == 4: pfeiler(v(s * 3.4, 0, 1.75), 2.1); trauernde(v(s * 3.4, 2.3, 1.75), 1.15, -s)
	if l > 4:   # Torhaus: zwei Türme, darüber das Oberdeck auf einer Bogenreihe
		for s in [-1, 1]:
			var o := v(s * 3.95, 0, 1.35); achteck(o, 0.7, 8.9); helm(o + UP * 8.9, 0.76, 3.0)
			for y in [3.9, 7.3]: for b in [Basis(), R90, Basis(UP, PI / 4)]: bogenfenster(o + UP * y + b.z * 0.68, 0.26, 0.9, b, Color(1.0, 0.36, 0.07, 0.8))
		steg(8.4, 7.0, -1.4, 0.15, l); zinnen(8.4, 7.0, l)
		for x in [-3.0, -1.5, 0.0, 1.5, 3.0]: for z in [-1.2, 0.0]: kiste(v(x, 7.5, z), v(0.15, 1.4, 0.15), col(WERK * 0.9)); kiste(v(x, 8.1, z), v(0.32, 0.12, 0.28), col(WERK))
	kiste(v(0, 5.75, 0.35), v(0.05, 1.3, 0.05), EISEN)   # Kette der Laterne (gate_lamp.gd)
	for h in range(1, 13): kiste(v(-2.85, h * 0.54, 0.95), v(0.06, 0.06, 0.55), EISEN * 1.4 if l > 2 else col(HELL))   # Leiter
	for z in [0.68, 1.22]: kiste(v(-2.85, 3.5, z), v(0.09, 7.0, 0.08), EISEN if l > 2 else col(HELL * 0.8))
	for s in [-1, 1]:   # Feuer außen, Fackeln an beiden Seiten (Flammen: gate_lamp.gd)
		feuerkorb(v(s * 3.6, 0, -3.6), 0.85)
		for z in [-2.9, 2.9]: rohr([v(s * 4.0, 0, z), v(s * 4.0, 3.45, z)], 0.05, 0.04, EISEN, 6); rund(v(s * 4.0, 3.4, z), [Vector2(0.05, 0), Vector2(0.2, 0.28), Vector2(0.17, 0.3)], 6, EISEN * 1.3); kiste(v(s * 4.0, 0.08, z), v(0.4, 0.16, 0.4), col(WERK * 0.7))

func steg(y: float, w: float, z0: float, z1: float, l: int) -> void:   # begehbare Fläche, Oberkante y
	var n := int(w / (0.3 if l == 1 else 0.82)); var m := (z0 + z1) * 0.5
	for i in n: kiste(v((i + 0.5) / n * w - w * 0.5, y - 0.1, m), v(w / n - 0.02, 0.2, z1 - z0 + (rnd(-0.12, 0.12) if l == 1 else 0.0)), col(HOLZ * 1.8 if l == 1 else WERK * 0.75, 0.3))
	for z in [z0 + 0.12, z1 - 0.12]: kiste(v(0, y - 0.31, z), v(w, 0.24, 0.24), col(HOLZ if l == 1 else WERK, 0.1))
	if l > 1: for i in 9: kiste(v(-w * 0.46 + i * w * 0.115, y - 0.56, z1 - 0.2), v(0.2, 0.3, 0.3), col(WERK * 0.85), dreh(PI, 0, 0), 0.5)   # Konsolen
	for i in 5: verwehung(v(rnd(-0.45, 0.45) * w, y, z0 + rnd(0.15, 0.45)), rnd(0.4, 0.8), 0.24)

func zinnen(y: float, w: float, l: int) -> void:   # Brustwehr zur Feindseite
	kiste(v(0, y + 0.45, -1.34), v(w, 0.9, 0.1), QUADER * 0.35); wand(v(0, y, -1.3), w, 0.9); kiste(v(0, y + 0.94, -1.33), v(w + 0.1, 0.1, 0.34), col(WERK))
	if l > 2: for i in 6:
		var x := -w * 0.5 + (i + 0.5) * w / 6.0; wand(v(x, y + 0.98, -1.3), 0.62, 0.42); kiste(v(x, y + 1.55, -1.33), v(0.74, 0.34, 0.36), col(WERK), Basis(), 0.12)

func verwehung(p: Vector3, a: float, t: float, h := 0.09) -> void:   # flacher Aschehaufen
	rund(p, [Vector2(1, -0.02), Vector2(0.75, 0.55), Vector2(0.4, 0.9), Vector2(0, 1)], 10, SCHNEE, 0.0, Basis().scaled(v(a, h, t)))

func feuerkorb(o: Vector3, k: float) -> void:   # Steinsockel mit eiserner Krallenschale
	kiste(o + UP * 0.1, v(0.85, 0.2, 0.85) * k, col(WERK * 0.75)); kiste(o + UP * 0.42 * k, v(0.5, 0.6, 0.5) * k, col(QUADER), Basis(), 0.75); kiste(o + UP * 0.74 * k, v(0.62, 0.1, 0.62) * k, col(WERK))
	rund(o + UP * 0.78 * k, [Vector2(0.16, 0), Vector2(0.42, 0.22), Vector2(0.46, 0.34), Vector2(0.38, 0.3)].map(func(q): return q * k), 8, EISEN * 1.2); glutbett(o + UP * 1.02 * k, 0.38 * k, 14)
	for i in 6: var d := v(cos(i * PI / 3), 0, sin(i * PI / 3)) * k; rohr([o + d * 0.42 + UP * 0.95 * k, o + d * 0.62 + UP * 1.2 * k, o + d * 0.5 + UP * 1.5 * k], 0.04 * k, 0.01, EISEN * 1.3, 5)

## Das Feuer der Festung (fire.gd): achteckiger Steinring, Eisenkrallen, Scheite.
func feuerstelle(_l: int) -> void:
	rund(Vector3.ZERO, [Vector2(1.62, 0), Vector2(1.6, 0.1), Vector2(1.3, 0.1), Vector2(1.28, 0.2), Vector2(0.7, 0.2)], 8, WERK * 0.75, 0.2, Basis(UP, PI / 8))
	for i in 16: var b := Basis(UP, (i + 0.5) * TAU / 16); for y in 2: kiste(b * v(0, 0.3 + y * 0.19, 1.0 - 0.03 * y), v(0.38, 0.18, 0.28), col(QUADER * 1.2, 0.3), b * dreh(0, rnd(-.05, .05), 0))
	for i in 8:
		var b := Basis(UP, (i + 0.5) * PI / 4)
		kiste(b * v(0, 0.42, 1.06), v(0.26, 0.6, 0.34), col(WERK), b); kiste(b * v(0, 0.84, 1.06), v(0.24, 0.3, 0.3), col(WERK), b, 0.1)
		if i % 2 == 0: rohr([b * v(0, 0.6, 1.2), b * v(0, 1.15, 1.32), b * v(0, 1.6, 1.12), b * v(0, 1.85, 0.8)], 0.07, 0.012, EISEN * 1.2, 6)
	glutbett(UP * 0.3, 0.86, 46)
	for i in 7: var a := i * TAU / 7; stamm(v(cos(a) * 0.72, 0.3, sin(a) * 0.72), v(cos(a + 0.4) * 0.12, 1.15, sin(a + 0.4) * 0.12), 0.1, HOLZ * 0.8)

## Aschefänger: eisernes Becken auf vier Steinpfeilern fängt die Asche, ein Rohr führt sie in den Steintrog.
func aschefaenger(l: int) -> void:
	kiste(UP * 0.08, v(3.5, 0.16, 3.3), col(WERK * 0.7)); kiste(UP * 0.22, v(3.0, 0.14, 2.8), col(WERK * 0.8))
	for x in [-1, 1]:
		for z in [-1, 1]:
			var p := v(x * 1.15, 0.28, z * 1.05); kiste(p + UP * 1.1, v(0.36, 2.2, 0.36), col(QUADER * 1.1)); eck(p, 2.2, 0.3); kiste(p + UP * 2.24, v(0.56, 0.14, 0.56), col(WERK)); fiale(p + UP * 2.3, 1.1)
	for b in [Basis(), R90, Basis(UP, PI), Basis(UP, -PI / 2)]: gewaende(b * v(0, 0, 1.05 if absf(b.x.x) > 0.5 else 1.15) + UP * 0.28, 1.75, 2.15, b, 0.2, 0.26)
	rund(UP * 1.7, [Vector2(0.16, -0.7), Vector2(0.16, 0), Vector2(0.4, 0.3), Vector2(1.0, 0.82), Vector2(1.28, 1.0), Vector2(1.34, 1.12), Vector2(1.2, 1.12), Vector2(1.05, 0.95)], 12, EISEN * 1.25, 0.15)
	verwehung(UP * 2.62, 1.12, 1.12, 0.32)
	for i in 12: var b := Basis(UP, i * TAU / 12); rohr([b * v(0, 2.75, 1.28), b * v(0, 3.05, 1.45), b * v(0, 3.4 + 0.15 * (i % 2), 1.36)], 0.05, 0.01, EISEN * 1.3, 5)
	achteck(UP * 0.28, 0.5, 0.62); scheibe(UP * 0.92, 0.42, 10, HOLZ * 0.2); verwehung(UP * 0.9, 0.42, 0.42, 0.22); rohr([UP * 1.7, UP * 0.95], 0.05, 0.09, SCHNEE, 6, 0.0)
	krug(v(1.2, 0.28, 1.65), 0.42); krug(v(0.72, 0.16, 1.85), 0.34); krug(v(1.6, 0.16, 1.3), 0.3); verwehung(v(-0.9, 0.16, 1.75), 0.45, 0.3, 0.24); kerze(v(-1.5, 0.28, 1.6), 0.2); kerze(v(-1.3, 0.28, 1.68), 0.13)
	arbeit(0.1, 2.3, 0, 0); licht(0, 1.9)
	if l > 1:   # Urnenkammer
		quer(v(-2.65, 0, -0.6), func(): haus(Vector3.ZERO, 1.6, 1.6, 1.4, 1.3)); bogenfenster(v(-2.65, 0.5, 0.2), 0.5, 0.95); licht(-2.65, 1.2, 1.8)
		for i in 3: krug(v(-3.1 + i * 0.5, 0, 0.75 + 0.15 * (i % 2)), 0.36 + 0.05 * i)
	if l > 2:
		hof(); laterne(v(-1.6, 1.6, 0.9), 0.9); verwehung(v(2.7, 0, 2.5), 0.75, 0.55, 0.5); krug(v(-2.9, 0, 2.3), 0.5); krug(v(-2.4, 0, 2.6), 0.4); trauernde(v(2.75, 0, 0.9), 1.0, 1)

## Friedhof: Gruftkapelle hinten, davor die Gräber (Plätze: village_life.gd _grave_pos), ringsum Eisenzaun.
func friedhof(l: int) -> void:
	haus(v(0, 0, -1.5), 1.45, 1.0, 1.25, 1.35); portal(v(0, 0, -1.0), 0.55, 1.05); rosette(v(0, 1.62, -1.0), 0.2)
	trauernde(v(1.35, 0.3, -1.25), 0.95, -1); kiste(v(1.35, 0.15, -1.25), v(0.62, 0.3, 0.62), col(WERK * 0.8)); totbaum(v(-1.45, 0, -1.6), 1.0)
	kerze(v(0.55, 0, -0.72), 0.2); kerze(v(0.7, 0, -0.8), 0.12); kerze(v(-0.6, 0, -0.75), 0.16)
	var links := -1.95 if l == 1 else -3.65; var vorn := 1.95 if l < 3 else 3.55
	gitter(v(1.95, 0, -1.95), v(1.95, 0, vorn)); gitter(v(1.95, 0, vorn), v(0.65, 0, vorn)); gitter(v(-0.65, 0, vorn), v(links, 0, vorn)); gitter(v(links, 0, vorn), v(links, 0, -1.95))
	freibogen(v(0, 0, vorn), 0.95, 2.0); laterne(v(0, 1.75, vorn), 0.8, 2.2); licht(0, -0.4, 1.6); arbeit(0, vorn + 0.6, 0, 0)
	if l > 1: totbaum(v(-3.3, 0, -1.75), 0.8)
	if l > 2: for s in [-1, 1]: kiste(v(s * 0.95 - 0.0, 0.2, vorn + 0.42), v(0.5, 0.4, 0.5), col(WERK * 0.8)); trauernde(v(s * 0.95, 0.4, vorn + 0.42), 0.85, -s)

func totbaum(o: Vector3, k: float) -> void:
	var c := HOLZ * 1.2; rohr([o, o + v(0.08, 0.8, 0) * k, o + v(-0.05, 1.6, 0.08) * k, o + v(0.1, 2.3, 0) * k], 0.17 * k, 0.07 * k, c, 7, 0.3, 0.12)
	for i in 9:
		var a := i * 2.4 + rnd(-.3, .3); var h := rnd(1.0, 2.25); var p := o + UP * h * k; var d := v(cos(a), 0, sin(a)) * k; var g := rnd(0.55, 1.0)
		rohr([p, p + d * 0.4 * g + UP * 0.25 * k, p + d * 0.75 * g + UP * 0.3 * k, p + d * g + UP * 0.65 * k], 0.06 * k, 0.012, c, 5, 0.3, 0.1)
		rohr([p + d * 0.6 * g + UP * 0.28 * k, p + d.rotated(UP, 0.6) * 0.95 * g + UP * 0.35 * k], 0.03 * k, 0.008, c, 4)

func grabstein(l: int) -> void:   # vier Formen: Spitzbogen, Kreuz, Obelisk, gebrochen
	var c := WERK * rnd(0.85, 1.1); var b := dreh(rnd(-0.08, 0.04), rnd(-0.1, 0.1), rnd(-0.09, 0.09)); kiste(v(0, 0.06, 0), v(0.6, 0.14, 0.32), col(c * 0.8))
	if l == 1 or l == 4:
		var u := umriss(0.46, 0.8 if l == 1 else 0.6)
		for z in [-0.07, 0.07]: feld(b * v(0, 0.08, z), 0.46, 0.8 if l == 1 else 0.6, b, col(c, 0.1))
		for i in u.size() - 1: var p: Vector2 = u[i]; var q: Vector2 = u[i + 1]; flaeche(b * v(p.x, p.y + 0.08, -0.07), b * v(q.x, q.y + 0.08, -0.07), b * v(q.x, q.y + 0.08, 0.07), b * v(p.x, p.y + 0.08, 0.07), col(c * 1.25, 0.1), b * v((p + q).x, 0.6, 0))
		for y in [0.3, 0.38]: kiste(b * v(0, y, 0.075), v(0.28, 0.025, 0.01), c * 0.4, b)
		if l == 4: kiste(v(0.42, 0.05, 0.25), v(0.24, 0.1, 0.3), col(c), dreh(0.3, 0.6, 0.2))
	elif l == 2: kiste(b * v(0, 0.5, 0), v(0.13, 0.9, 0.12), col(c), b); kiste(b * v(0, 0.66, 0), v(0.46, 0.13, 0.12), col(c), b); rund(b * v(0, 0.66, 0), [Vector2(0.14, -0.04), Vector2(0.19, -0.04), Vector2(0.19, 0.04), Vector2(0.14, 0.04)], 10, c, 0.1, b * Z_AUF)
	else: kiste(b * v(0, 0.3, 0), v(0.3, 0.36, 0.26), col(c), b); kiste(b * v(0, 0.75, 0), v(0.24, 0.6, 0.22), col(c), b, 0.4); kiste(b * v(0, 1.09, 0), v(0.1, 0.1, 0.1), col(c), b, 0.1)
	verwehung(v(0, 0.0, 0.34), 0.27, 0.24, 0.12)
	if l < 3: kerze(v(0.24, 0.02, 0.24), 0.13)

# --- Vierte Stufe: a = heller Weg, b = dunkler Weg (BuildingData.PATHS) ---------------------------------------------
const MORGEN := Color(1.0, 0.60, 0.24, 0.8)     # Morgenlicht
const GLUTGLAS := Color(1.0, 0.15, 0.04, 0.85)
const WAHN := Color(0.56, 0.06, 0.64, 0.7)      # Lila gehört dem Wahnsinn; viel Blau hielte aschewelt.gdshader für Asche

## Mercy Ward: Laternenturm über dem First, Krankenlaube mit drei Betten an der Seite.
func heilerstube_4a() -> void:
	heilerstube(3)
	achteck(v(0.25, 3.3, -1.15), 0.72, 2.9)
	for i in 3: bogenfenster(v(0.25, 4.2, -1.15) + Basis(UP, i * PI / 4).z * 0.70, 0.40, 1.55, Basis(UP, i * PI / 4), Color(1.0, 0.62, 0.22, 1.0))
	for i in 8: fiale(v(0.25, 6.15, -1.15) + Basis(UP, (i + 0.5) * PI / 4) * v(0, 0, 0.80), 0.75)
	helm(v(0.25, 6.2, -1.15), 0.72, 2.9, 0.05); zeichen("glut", v(0.25, 5.2, -0.4), 1.5)
	quer(v(2.35, 0, -0.5), func(): pultdach(Vector3.ZERO, 2.9, 1.3, 1.85, 2.35))
	for z in [-1.45, -0.5, 0.45]: freibogen(v(3.0, 0, z), 0.62, 1.75, R90, false)
	for z in [-1.45, -0.5, 0.45]: bett(v(2.3, 0, z))
	laterne(v(3.15, 1.75, -0.98), 0.8, 2.4); laterne(v(3.15, 1.75, 0.92), 0.8, 2.4); licht(0.25, 2.2, 3.4)

func bett(o: Vector3) -> void:   # Krankenbett, Kopf zur Wand; belegt wird es im Spiel (betten: Fußende, Kopfende)
	kiste(o + UP * 0.24, v(1.65, 0.12, 0.66), col(HOLZ * 1.3)); for x in [-0.8, 0.8]: kiste(o + v(x, 0.26, 0), v(0.07, 0.52, 0.7), col(HOLZ))
	kiste(o + v(0, 0.32, 0), v(1.55, 0.08, 0.58), col(LEINEN * 0.8)); kiste(o + v(-0.62, 0.38, 0), v(0.28, 0.09, 0.46), col(LEINEN))
	kiste(o + v(0.42, 0.37, 0), v(0.66, 0.05, 0.62), col(ROT * 0.55, 0.2)); meta.get_or_add("betten", []).append([o + v(0.78, 0.4, 0), o + v(-0.78, 0.4, 0)])

## House of the Risen: rotes Glas, zwei Schlote, Eingehüllte am Galgen, Glutgrube mit Händen.
func heilerstube_4b() -> void:
	heilerstube(3)
	rosette(v(0.25, 2.65, 1.23), 0.44, Basis(), GLUTGLAS)
	for i in 3: var b := Basis(UP, i * PI / 4); bogenfenster(v(-1.25, 2.55, 0.55) + b.z * 0.63, 0.26, 0.76, b, GLUTGLAS)
	kamin(v(0.9, 2.2, -1.35), 0.8, 3.6, "rauch", true); kamin(v(-0.45, 2.6, -1.6), 0.6, 2.5, "rauch", true)
	stamm(v(2.95, 0, 0.55), v(2.95, 4.3, 0.55), 0.13, HOLZ * 1.3); stamm(v(2.95, 4.05, -0.45), v(2.95, 4.05, 3.2), 0.1, HOLZ * 1.3); rohr([v(2.95, 2.9, 0.55), v(2.95, 4.0, 1.7)], 0.07, 0.07, HOLZ * 1.3); spitze(v(2.95, 4.25, 0.55), 0.9)
	for q in [[1.35, 2.55, 0.5], [2.15, 2.2, 1.0], [2.95, 2.65, 0.2]]: gehenkter(v(2.95, q[1], q[0]), 4.0 - q[1], q[2])
	steinring(v(0.55, 0, 2.45), 0.92, 0.34, 15, 0.19); glutbett(v(0.55, 0.05, 2.45), 0.80, 34); zeichen("glut", v(0.55, 0.4, 2.45), 1.5); zeichen("flamme", v(0.5, 0.15, 2.3), 0.4)
	for a in [0.5, 1.2, 2.4, 3.3]: hand(v(0.55 + cos(a) * 0.62, 0.1, 2.45 + sin(a) * 0.62), a, 1.0)
	banner(v(1.0, 2.45, 1.45), 0.45, 1.5); banner(v(-0.5, 2.45, 1.45), 0.45, 1.5); licht(0.55, 2.5, 3.2); licht(2.4, 1.6, 2.0)

func gehenkter(p: Vector3, kette: float, w: float) -> void:   # im Leichentuch, an den Schultern aufgehängt, Kopf auf der Brust; p = Schulterhöhe
	var alt := at; at = at * Transform3D(Basis(UP, w).scaled(v(0.92, 1, 0.92)), p); var c := LEINEN * 0.72
	for s in [-1, 1]: rohr([v(s * 0.13, -0.02, 0), v(0, 0.35, 0), v(0, kette, 0)], 0.014, 0.014, EISEN, 4)
	var flach := at; at = at * Transform3D(Basis().scaled(v(1, 1, 0.6)), Vector3.ZERO)
	rund(UP * -1.42, [Vector2(0.02, -0.12), Vector2(0.07, 0.02), Vector2(0.085, 0.12), Vector2(0.12, 0.45), Vector2(0.17, 0.75), Vector2(0.155, 0.95), Vector2(0.23, 1.28), Vector2(0.2, 1.38), Vector2(0.08, 1.46), Vector2(0, 1.47)], 11, c, 0.3)
	for y in [-1.22, -0.92, -0.5, -0.24]: rund(UP * y, [Vector2(0.10 + 0.115 * smoothstep(-1.3, -0.2, y), -0.012), Vector2(0.115 + 0.115 * smoothstep(-1.3, -0.2, y), 0), Vector2(0.10 + 0.115 * smoothstep(-1.3, -0.2, y), 0.014)], 11, LEDER * 0.6, 0.2, dreh(0.12 * sin(y * 40.0), 0, 0.14 * cos(y * 30.0)))
	at = flach; rund(v(0, 0.0, 0.09), [Vector2(0, -0.08), Vector2(0.085, -0.02), Vector2(0.115, 0.1), Vector2(0.08, 0.2), Vector2(0, 0.23)], 9, c * 0.9, 0.25, dreh(0.55, 0, 0.12))
	for i in 5: kiste(v(rnd(-0.1, 0.1), -1.45 - rnd(0, 0.12), rnd(-0.03, 0.05)), v(0.04, rnd(0.2, 0.42), 0.012), col(c * 0.8, 0.3), dreh(0, rnd(-1, 1), rnd(-0.12, 0.12)), 0.4)   # Fetzen
	at = alt

func hand(o: Vector3, a: float, k: float) -> void:   # verbrannter Arm greift aus der Glut
	var d := v(cos(a), 0, sin(a)); var q := v(-d.z, 0, d.x); var h := o + (d * 0.16 + UP * 0.52) * k; var c := HOLZ * 0.7
	rohr([o, o + (d * 0.02 + UP * 0.3) * k, h], 0.055 * k, 0.034 * k, c, 6); kiste(h + (d * 0.03 + UP * 0.03) * k, v(0.09, 0.05, 0.1) * k, c, Basis(UP, -a))
	for i in 4: var w := (i - 1.5) * 0.028; rohr([h + (d * 0.05 + q * w) * k, h + (d * 0.12 + q * w * 1.7 + UP * 0.08) * k, h + (d * 0.2 + q * w * 2.1 + UP * 0.02) * k], 0.014 * k, 0.007 * k, c, 4)

## Chapel of Dawn: Chorwand mit Fenstern voll Morgenlicht, davor stehen nur noch die Rippen des Gewölbes.
func altar_4a() -> void:
	altar(3)
	wand(v(0, 0, -1.75), 3.9, 3.3); wand(v(0, 0, -1.9), 3.9, 3.3, Basis(UP, PI)); kiste(v(0, 1.65, -1.83), v(3.8, 3.3, 0.1), QUADER * 0.3)
	var gi := func(y: float) -> float: return 1.0 - y / 2.9
	for s in [0, 1]: wand(v(0, 3.3, -1.75 - s * 0.15), 3.9, 2.8, Basis(UP, s * PI), QUADER, gi)
	kiste(v(0, 3.3, -1.75), v(4.1, 0.14, 0.4), col(WERK))
	for s in [-1, 1]:
		bogenfenster(v(s * 1.25, 0.9, -1.72), 0.62, 2.15, Basis(), MORGEN)
		for i in 9: kiste(v(s * (1.95 - i * 0.22), 3.45 + i * 0.32, -1.8), v(0.42, 0.13, 0.42), col(WERK, 0.12), dreh(0, 0, s * -0.96)); if i % 2: kiste(v(s * (2.05 - i * 0.22), 3.68 + i * 0.32, -1.8), v(0.12, 0.3, 0.12), col(WERK), Basis(), 0.2)
		achteck(v(s * 2.15, 0, -1.8), 0.34, 4.4); helm(v(s * 2.15, 4.4, -1.8), 0.36, 1.7, 0.04)
	rosette(v(0, 4.05, -1.72), 0.62, Basis(), MORGEN); fiale(v(0, 6.0, -1.8), 1.2)
	for z in [0.15, 1.45]:   # Gewölberippen
		for s in [-1, 1]:
			pfeiler(v(s * 2.2, 0, z), 2.1); var b := bogen(v(s * 2.2, 2.2, z), v(0, 4.45, z), v(s * 0.5, 0.05, 0), 9)
			for i in b.size() - 1: var e: Vector3 = b[i + 1] - b[i]; kiste((b[i] + b[i + 1]) * 0.5, v(e.length() * 1.04, 0.17, 0.2), col(WERK, 0.18), dreh(0, 0, atan2(e.y, e.x)))
		rund(v(0, 4.33, z), [Vector2(0, 0), Vector2(0.2, 0.08), Vector2(0.2, 0.2), Vector2(0, 0.3)], 8, WERK)
	kiste(v(0, 4.45, -0.15), v(0.15, 0.15, 3.3), col(WERK)); rohr([v(0, 4.4, 0.15), v(0, 3.75, 0.15)], 0.015, 0.015, EISEN, 4); laterne(v(0, 3.8, 0.15), 1.1, 3.4)
	zeichen("glut", v(0, 3.6, -1.2), 2.0); for s in [-1, 1]: licht(s * 1.25, -0.6, 2.4)

## Black Chapel: eine Krone aus schwarzen Dornen bricht hinter dem Altar aus dem Boden, im Spalt glüht der Wahnsinn.
func altar_4b() -> void:
	altar(3, WAHN)
	var schwarz := QUADER * 0.5; var alt := at
	for q in [[-2.9, -0.9, 3.8, 0.3], [-2.2, -1.6, 5.4, 0.42], [-1.15, -2.0, 7.0, 0.5], [1.15, -2.0, 7.3, 0.5], [2.2, -1.6, 5.7, 0.42], [2.9, -0.9, 4.1, 0.3]]:
		var b := bogen(v(q[0], -0.1, q[1]), v(q[0] * 0.55, q[2], q[1] + 0.7), v(q[0] * 0.26, 0, -0.1), 9); rohr(b, q[3], 0.02, schwarz, 6, 0.3, 0.12)
		for i in 7:   # Ader voll Wahnsinn auf der Vorderseite
			var ra: float = q[3] * (1.0 - (i + 0.5) / 9.0); var e: Vector3 = b[i + 1] - b[i]
			kiste((b[i] + b[i + 1]) * 0.5 + v(0.6, 0, 0.75).normalized() * ra * 1.02, v(ra * 0.34 + 0.03, e.length() * rnd(0.75, 1.0), ra * 0.4), WAHN, Basis(UP, 0.7) * dreh(0, 0, atan2(-e.x, e.y) + rnd(-0.12, 0.12)), 0.5)
		for i in range(2, 8):   # Nebendornen
			var d := v(signf(q[0]) * rnd(0.3, 0.6), rnd(0.3, 0.6), rnd(-0.1, 0.4)); rohr([b[i], b[i] + d * 0.6, b[i] + d * 0.8 + UP * 0.35], q[3] * (0.45 - i * 0.04), 0.008, schwarz, 5)
		for i in 7: var w := rnd(0, TAU); hexp(v(q[0], -0.1, q[1]) + v(cos(w), 0, sin(w)) * rnd(0.3, 0.6), rnd(0.12, 0.24), rnd(0.25, 0.9), col(schwarz * 1.5))
	rohr([v(0, 0, -1.9), v(-0.08, 3.0, -1.85), v(0.06, 5.6, -1.75), v(0, 8.2, -1.4)], 0.8, 0.03, schwarz, 7, 0.2, 0.08)
	at = Transform3D(Basis(UP, 0.5), v(0.14, 5.45, -1.25))   # Spalt wie ein Auge, über dem Bogen
	for t in [0.0, PI]: kiste(dreh(0, 0, t) * v(0, 0.6, 0), v(0.34, 1.2, 0.06), WAHN, dreh(0, 0, t), 0.04); kiste(dreh(0, 0, t) * v(0, 0.42, 0.03), v(0.1, 0.84, 0.05), schwarz * 0.3, dreh(0, 0, t), 0.05)
	at = alt; zeichen("wahn", v(0.2, 5.45, -1.0), 2.2); zeichen("wahn", v(0, 1.9, -0.5), 1.6)
	for s in [-1, 1]:   # Ketten vom Dorn zu den Trauernden
		rohr(bogen(v(s * 1.2, 3.6, -1.6), v(s * 2.6, 1.75, -0.45), v(0, -0.55, 0.1), 12), 0.028, 0.028, EISEN * 0.8, 4)
	for i in 26:   # Gebein am Fuß
		var w := rnd(0.15, PI - 0.15); var q := rnd(1.55, 2.0); var o := v(cos(w) * q, 0.07, sin(w) * q * 0.85)
		if i % 3 == 0:
			rund(o, [Vector2(0, -0.08), Vector2(0.095, 0), Vector2(0.1, 0.08), Vector2(0, 0.16)], 8, BEIN * 0.6)
			for t in [-1, 1]: kiste(o + v(t * 0.035, 0.03, 0.09), v(0.035, 0.04, 0.02), HOLZ * 0.2)
		else: rohr([o, o + v(rnd(-0.3, 0.3), rnd(0, 0.08), rnd(-0.3, 0.3))], 0.028, 0.022, BEIN * 0.55, 5)
	licht(0, 1.4, 3.0)

## Iron Guard: Wehrturm mit Zinnen und Wachfeuer, Fallgitter, zwei schwere Rüstungen warten auf ihre Träger.
func werkstatt_4a() -> void:
	werkstatt(3)
	var o := v(-1.55, 0, -1.1); achteck(o, 1.0, 5.4)
	for i in 3: var b := Basis(UP, i * PI / 4); for y in [2.9, 4.1]: bogenfenster(o + b.z * 1.0 + UP * y, 0.2, 0.8, b)
	rund(o + UP * 5.2, [Vector2(1.08, 0), Vector2(1.42, 0.4), Vector2(1.42, 0.62), Vector2(0.9, 0.62)], 8, WERK, 0.12, Basis(UP, PI / 8)); scheibe(o + UP * 5.83, 1.35, 8, QUADER * 0.5)
	for i in 8:
		var b := Basis(UP, i * PI / 4); kiste(o + UP * 5.95 + b.z * 1.24, v(1.0, 0.28, 0.2), col(WERK * 0.8, 0.15), b)
		for s in [-1, 1]: kiste(o + UP * 6.25 + b * v(s * 0.33, 0, 1.24), v(0.3, 0.5, 0.22), col(WERK * 0.9, 0.15), b); kiste(o + UP * 6.53 + b * v(s * 0.33, 0, 1.24), v(0.36, 0.09, 0.3), col(WERK), b)
	at = Transform3D(Basis(), o + UP * 5.85); feuerschale(Vector3.ZERO); at = Transform3D(); zeichen("glut", o + UP * 6.9, 1.4)
	banner(o + v(0, 4.95, 1.18), 0.6, 1.9)
	for i in 5: kiste(v(-0.1 + (i - 2) * 0.27, 1.85, 1.2), v(0.055, 0.8, 0.055), EISEN * 1.3); kiste(v(-0.1 + (i - 2) * 0.27, 1.38, 1.2), v(0.07, 0.2, 0.07), EISEN * 1.5, dreh(PI, 0, 0), 0.05)   # Fallgitter, hochgezogen
	for y in [1.62, 1.95]: kiste(v(-0.1, y, 1.2), v(1.25, 0.05, 0.05), EISEN * 1.3)
	schildwappen(v(-0.1, 3.05, 1.62), 0.95)
	
	for x in [0.2, -1.75]:
		ruestung(v(x, 0, 3.4), 0.4); zeichen("glut", v(x, 0.5, 4.1), 0.9)
		for i in 7: kerze(v(x + rnd(-0.5, 0.5), 0, 4.0 + rnd(-0.06, 0.2)), rnd(0.1, 0.3))
	laterne(v(-1.25, 1.75, 1.35), 0.8, 2.0)

func schildwappen(p: Vector3, k: float) -> void:   # großer Eisenschild an der Wand, zwei Klingen gekreuzt
	for s in [-1, 1]: kiste(p + v(0, 0, 0.02), v(0.1, 1.9, 0.03) * k, KLINGE, dreh(0, 0, s * 0.8), 0.6); kiste(p + v(s * 0.56, -0.54, 0.03) * k, v(0.34, 0.07, 0.07) * k, EISEN * 1.4, dreh(0, 0, s * 0.8))
	for q in [[0.0, 1.0, EISEN * 1.5], [0.04, 0.82, EISEN * 0.7]]:
		var u := umriss(0.72 * q[1] * k, 1.0 * q[1] * k); var b := dreh(0, 0, PI); var m := p + v(0, 0.46 * q[1] * k, 0.08 + q[0])
		for i in 7: flaeche(m + b * v(u[i].x, u[i].y, 0), m + b * v(-u[i].x, u[i].y, 0), m + b * v(-u[i + 1].x, u[i + 1].y, 0), m + b * v(u[i + 1].x, u[i + 1].y, 0), q[2], Vector3.BACK)
	kiste(p + v(0, 0.05 * k, 0.14), v(0.07, 0.78, 0.04) * k, KLINGE); kiste(p + v(0, 0.17 * k, 0.14), v(0.42, 0.07, 0.04) * k, KLINGE)

func ruestung(o: Vector3, w: float) -> void:   # schwere Rüstung auf dem Ständer, Hände auf dem Zweihänder
	var alt := at; at = at * Transform3D(Basis(UP, w).scaled(Vector3.ONE * 1.25), o + UP * 0.4); var e := EISEN * 1.45; var d := EISEN * 0.8
	kiste(UP * -0.12, v(0.85, 0.42, 0.85), col(WERK * 0.8), Basis(), 0.9)
	for s in [-1, 1]:
		rund(v(s * 0.13, 0.1, 0), [Vector2(0.1, 0), Vector2(0.075, 0.1), Vector2(0.095, 0.38), Vector2(0.07, 0.45), Vector2(0.115, 0.52), Vector2(0.12, 0.82)], 8, e, 0.15); kiste(v(s * 0.13, 0.14, 0.09), v(0.13, 0.09, 0.24), d)
		for k in 3: rund(v(s * (0.31 + k * 0.03), 1.42 - k * 0.075, 0), [Vector2(0.17 - k * 0.015, -0.05), Vector2(0.15 - k * 0.015, 0.04), Vector2(0.05, 0.1)], 9, e * (1.1 - k * 0.12), 0.1, dreh(0, 0, s * -0.35))
		kiste(v(s * 0.36, 1.56, 0), v(0.05, 0.24, 0.05), e, dreh(0, 0, s * -0.4), 0.05)
		rohr([v(s * 0.36, 1.3, 0.02), v(s * 0.38, 1.05, 0.12), v(s * 0.05, 1.0, 0.34)], 0.075, 0.06, e, 7)
	var f := at; at = at * Transform3D(Basis().scaled(v(1, 1, 0.72)), Vector3.ZERO)
	rund(UP * 0.72, [Vector2(0.31, -0.12), Vector2(0.24, 0.1), Vector2(0.2, 0.24), Vector2(0.27, 0.5), Vector2(0.27, 0.68), Vector2(0.12, 0.8), Vector2(0, 0.8)], 10, e, 0.12); rund(UP * 0.94, [Vector2(0.23, -0.03), Vector2(0.235, 0.03)], 10, LEDER); at = f
	rund(UP * 1.5, [Vector2(0.12, 0), Vector2(0.135, 0.12), Vector2(0.125, 0.24), Vector2(0.06, 0.34), Vector2(0, 0.36)], 8, e * 1.1, 0.1); kiste(v(0, 1.66, 0.125), v(0.2, 0.028, 0.03), HOLZ * 0.1); kiste(v(0, 1.62, 0.135), v(0.025, 0.24, 0.02), KLINGE * 0.8)
	for i in 5: kiste(v((i - 2) * 0.09, 0.62, 0.17), v(0.088, rnd(0.45, 0.6), 0.02), col(ROT * 0.4, 0.2), dreh(0.05, 0, rnd(-0.04, 0.04)))   # Waffenrock
	kiste(v(0, 0.52, 0.37), v(0.1, 0.86, 0.03), KLINGE * 1.2, dreh(PI, 0, 0), 0.5); kiste(v(0, 0.96, 0.37), v(0.4, 0.05, 0.06), e); kiste(v(0, 1.08, 0.37), v(0.04, 0.24, 0.04), LEDER); rund(v(0, 1.2, 0.37), [Vector2(0, 0), Vector2(0.05, 0.04), Vector2(0, 0.09)], 6, e)
	at = alt

## Ember Arsenal: Hochofen mit glühenden Rissen, flüssige Glut läuft durch Rinnen in Klingenformen.
func werkstatt_4b() -> void:
	werkstatt(3)
	var o := v(-1.35, 0, -1.0); var pr := [Vector2(1.25, 0), Vector2(1.2, 1.4), Vector2(0.95, 3.0), Vector2(0.72, 4.4), Vector2(0.78, 5.2), Vector2(0.92, 5.6)]
	rund(o, pr + [Vector2(0.7, 5.6), Vector2(0.62, 5.3)], 12, QUADER * 0.8, 0.45); scheibe(o + UP * 5.35, 0.66, 12, Color(1.0, 0.3, 0.05, 0.8))
	var breit := func(y: float) -> float:
		for i in pr.size() - 1: if y <= pr[i + 1].y: return remap(y, pr[i].y, pr[i + 1].y, pr[i].x, pr[i + 1].x)
		return 0.9
	for y in [2.35, 3.1, 3.85, 4.6]: rund(o + UP * y, [Vector2(breit.call(y) + 0.06, -0.08), Vector2(breit.call(y + 0.1) + 0.07, 0.08)], 12, EISEN, 0.15); for i in 12: var a := (i + 0.5) * TAU / 12; kiste(o + v(cos(a) * (breit.call(y) + 0.07), y, sin(a) * (breit.call(y) + 0.07)), Vector3.ONE * 0.07, EISEN * 1.4, Basis(UP, -a))
	for a in [0.12, 0.75, 1.35]:   # Risse, in denen es glüht
		var y := rnd(2.5, 2.9); var w: float = a
		for k in 9: var h := rnd(0.2, 0.34); var q: float = breit.call(y + h * 0.5) + 0.0; kiste(o + v(cos(w) * q, y + h * 0.5, sin(w) * q), v(0.1, h * 1.15, 0.055 - k * 0.004), Color(1.0, 0.24, 0.03, 0.9 - k * 0.05), Basis(UP, -w) * dreh(rnd(-0.5, 0.5), 0, 0.12)); y += h * 0.92; w += rnd(-0.07, 0.07)
	for i in 6: var a := i * TAU / 6 + 0.26; rohr([o + v(cos(a) * 0.95, 5.5, sin(a) * 0.95), o + v(cos(a) * 1.15, 5.95, sin(a) * 1.15), o + v(cos(a) * 0.92, 6.5, sin(a) * 0.92)], 0.075, 0.012, EISEN, 5)
	zeichen("rauch", o + UP * 5.9, 1.2); zeichen("flamme", o + v(0.1, 5.35, 0.1), 0.8); zeichen("glut", o + UP * 5.9, 2.0); zeichen("funken", o + UP * 5.9, 0.7)
	rinne([v(-0.75, 0, 1.25), v(-0.75, 0, 2.95), v(-3.1, 0, 2.95)])
	for x in [-1.2, -1.8, -2.4, -3.0]: form(v(x, 0, 3.5))
	for i in 9: kiste(v(-0.1, 4.45 + 0.05 * (i % 2), -1.5 + i * 0.29), v(0.03, rnd(0.5, 0.75), 0.09), KLINGE * 0.8, dreh(rnd(-0.25, 0.25), 0, rnd(-0.2, 0.2)), 0.05)   # Klingen auf dem First
	licht(-0.2, 2.6, 3.0); zeichen("glut", v(-1.8, 0.3, 3.2), 1.3)

func rinne(p: Array) -> void:   # steinerne Rinne mit flüssiger Glut
	for i in p.size() - 1:
		var l: float = p[i].distance_to(p[i + 1]); var b := Basis(UP, atan2(-(p[i + 1] - p[i]).z, (p[i + 1] - p[i]).x)); var m: Vector3 = (p[i] + p[i + 1]) * 0.5
		kiste(m + UP * 0.07, v(l + 0.12, 0.08, 0.17), Color(1.0, 0.30, 0.04, 0.9), b)
		for s in [-1, 1]: for k in int(l / 0.3): kiste(m + b * v((k + 0.5) * 0.3 - l * 0.5, 0.09, s * 0.15), v(0.28, rnd(0.16, 0.22), 0.13), col(QUADER * 0.8, 0.3), b)

func form(o: Vector3) -> void:   # Gussform mit glühender Klinge
	kiste(o + UP * 0.08, v(0.42, 0.16, 0.95), col(QUADER * 0.7, 0.2)); kiste(o + v(0, 0.165, -0.08), v(0.085, 0.02, 0.6), Color(1.0, 0.36, 0.06, 0.85)); kiste(o + v(0, 0.165, 0.24), v(0.25, 0.02, 0.05), Color(1.0, 0.36, 0.06, 0.7)); kiste(o + v(0, 0.165, 0.34), v(0.04, 0.02, 0.2), Color(1.0, 0.3, 0.05, 0.5))

const ARTEN := {"tor": 5, "tor_offen": 5, "feuerstelle": 1, "aschefaenger": 3, "friedhof": 3, "grabstein": 4,
		"kochstelle": 3, "holzfaeller": 3, "sammler": 3, "vorratslager": 3, "baeckerei": 3, "fluegel": 1, "heilerstube": 3,
		"kraeutergarten": 3, "werkstatt": 3, "zimmerei": 3, "eisenmine": 3, "koehlerei": 3, "festplatz": 3, "altar": 3, "stall": 1,
		"rinderstall": 3, "schafstall": 3, "schweinestall": 3, "huehnerstall": 3, "hof": 3, "steinbruch": 3, "brunnen": 1, "fischerhuette": 1}

func _initialize() -> void:
	var nur := OS.get_cmdline_user_args()
	for art in ARTEN:
		if not nur.is_empty() and not art in nur: continue
		var stufen := range(1, ARTEN[art] + 1).map(func(l): return ["_%d" % l if l > 1 else "", ("hofgebaeude" if art == "hof" else art), [l]])
		for w in ["_4a", "_4b"]: if has_method(art + w): stufen.append([w, art + w, []])
		for q in stufen:
			r.seed = hash(art); at = Transform3D(); meta = {}; st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
			callv(q[1], q[2]); st.index(); sichern(st.commit(null, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES), art + q[0])
	quit()
