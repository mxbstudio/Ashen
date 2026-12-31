## Bild einer Ahnenmaske (20.12., Max: „jede Maske soll anders sein“): gemalte Grundmaske je Herkunft (Max' Midjourney-
## Raster, ausgeschnitten nach assets/ui/masken/) und darüber die Spuren des Laufs, mit festem Zufall je Maske:
## Sieg = Goldrisse, Niederlage = dunkle Risse + ausgebrochenes Stück · Kerben = Nächte · Zeichen des Segens ·
## Wunde der Last (Old Wound je Gegnerart) · Glutadern = Glut-Grad · Flüche · Lage. Einmal gemalt, dann gemerkt.
class_name MaskArt
extends RefCounted

const BASES := ["bauern", "koehler", "fluechtlinge", "bergleute", "moenche", "soeldner"]
## Augen (Mitte, Anteil an Breite/Höhe der Grundmaske) und wo die Kerben sitzen
const EYES := {"bauern": [Vector2(0.33, 0.43), Vector2(0.68, 0.43)], "koehler": [Vector2(0.33, 0.45), Vector2(0.75, 0.45)],
	"fluechtlinge": [Vector2(0.37, 0.45), Vector2(0.68, 0.45)], "bergleute": [Vector2(0.3, 0.48), Vector2(0.72, 0.48)],
	"moenche": [Vector2(0.35, 0.52), Vector2(0.65, 0.52)], "soeldner": [Vector2(0.3, 0.42), Vector2(0.65, 0.42)]}
const TALLY := {"bauern": Vector2(0.5, 0.1), "koehler": Vector2(0.45, 0.24), "fluechtlinge": Vector2(0.5, 0.25),
	"bergleute": Vector2(0.5, 0.22), "moenche": Vector2(0.5, 0.14), "soeldner": Vector2(0.5, 0.64)}
const PAD := 28
const DARK := Color(0.03, 0.02, 0.02, 0.9)
const EMBER := Color(1.0, 0.38, 0.08, 0.55)
const GOLD := Color(0.72, 0.52, 0.24, 0.85)
const VIOLET := Color(0.5, 0.25, 0.75, 0.4)

static var _cache := {}

var img: Image
var rng := RandomNumberGenerator.new()
var bw := 0.0
var bh := 0.0
var eyes: Array


static func texture(m: Dictionary) -> Texture2D:
	var key := "%s%s" % [m.get("id", 0), m.get("held", false)]
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(MaskArt.new()._paint(m))
	return _cache[key]


func _paint(m: Dictionary) -> Image:
	rng.seed = int(m.get("id", 0))
	var base: String = m.get("origin", "")
	if not base in BASES:   # alte Masken ohne Herkunft: fest gewählt nach id
		base = BASES[rng.randi() % BASES.size()]
	var src: Image = load("res://assets/ui/masken/%s.png" % base).get_image()
	src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	bw = src.get_width()
	bh = src.get_height()
	img = Image.create(int(bw) + PAD * 2, int(bh) + PAD * 2, false, Image.FORMAT_RGBA8)
	img.blit_rect(src, Rect2i(0, 0, int(bw), int(bh)), Vector2i(PAD, PAD))
	eyes = [_p(EYES[base][0]), _p(EYES[base][1])]
	var p: float = clampf(m.get("p", 1.0), 0.5, 1.6)
	var won: bool = m.get("won", false)
	# Risse: Sieg golden gefüllt, Niederlage dunkel und ein Stück bricht heraus
	for i in 2 + rng.randi() % 2:
		var path := _walk(_edge(rng.randf() * TAU), 0.35 * bh)
		if won:
			_poly(path, 2.2, Color(1.0, 0.6, 0.2, 0.08), "glow")
		_poly(path, 0.8 if won else 0.9, GOLD if won else DARK)
	if not won:
		_break_off()
	_tally(int(m.get("night", 0)), _p(TALLY[base]))
	_boon(m.get("boon", ""), p)
	_burden(m.get("burden", ""), m.get("foe", ""), clampf(m.get("bp", 1.0), 0.5, 1.5))
	for i in int(m.get("glut", 0)):   # Glutadern
		var path := _walk(_edge(rng.randf() * TAU), 0.3 * bh)
		_poly(path, 1.0, DARK)
		_poly(path, 2.4, Color(1.0, 0.3, 0.05, 0.1), "glow")
		_poly(path, 0.45, EMBER, "glow")
	for c in m.get("curses", []):
		_curse(c)
	_lage(m.get("lage", ""))
	if m.get("held", false):   # ein Erzfeind trägt sie: nur ein dunkler Schemen
		img.adjust_bcs(0.35, 0.3, 1.0)
	return img


# --- Zeichen ----------------------------------------------------------------------------------------------------

func _boon(id: String, p: float) -> void:
	match id:
		"kills":   # Fury: Augen glühen rot, drei Brandschnitte
			_eye_glow(eyes[0], Color(1.0, 0.18, 0.05), p)
			_eye_glow(eyes[1], Color(1.0, 0.18, 0.05), p)
			_slashes(eyes[rng.randi() % 2] + Vector2(0, 0.18 * bh), 3, Color(0.08, 0.03, 0.02, 0.85), true)
		"mad_heal":   # Serenity: Wachs läuft von der Stirn
			for i in 3 + int(p * 2):
				var x := PAD + bw * rng.randf_range(0.2, 0.8)
				var top := _top_at(x)
				var len := bh * rng.randf_range(0.06, 0.2) * p
				_line(Vector2(x, top), Vector2(x + rng.randf_range(-2, 2), top + len), 2.4, Color(0.93, 0.9, 0.8, 0.95))
				_dab(Vector2(x, top + len), 3.2, Color(0.93, 0.9, 0.8, 0.95))
		"healed":   # Mercy: Silberspur einer Träne
			var e: Vector2 = eyes[1] + Vector2(0, 0.05 * bh)
			var pts := [e]
			for i in 8:
				pts.append(pts[-1] + Vector2(rng.randf_range(-2.5, 2.5), 0.035 * bh * p))
			_poly(pts, 2.5, Color(0.6, 0.7, 0.9, 0.08), "glow")
			_poly(pts, 1.0, Color(0.72, 0.76, 0.82, 0.7))
		"saved":   # The Saved Follow: Aschehände
			for i in clampi(roundi(1.0 + 2.0 * p), 1, 5):
				_hand(_inside(), 0.06 * bw)
		"gathered":   # Laden Hands: Seil quer
			var y := PAD + bh * rng.randf_range(0.62, 0.72)
			var x := PAD
			while x < PAD + bw:
				_line(Vector2(x, y + 3), Vector2(x + 5, y - 3), 1.8, Color(0.5, 0.38, 0.22, 0.95), "in")
				x += 3.5
		"built":   # Builder's Hands: Nägel und eine Klammer
			for i in 3 + int(p * 2):
				var c := _inside()
				_dab(c, 3.0, Color(0.1, 0.09, 0.08, 1.0))
				_dab(c + Vector2(-0.8, -0.8), 1.0, Color(0.7, 0.68, 0.62, 0.9))
			var c := _inside()
			_line(c - Vector2(9, 3), c + Vector2(9, 3), 2.5, Color(0.16, 0.15, 0.14, 1.0))


func _burden(id: String, foe: String, bp: float) -> void:
	match id:
		"mad_gain":   # Haunted: violettes Glimmen, Gekritzel
			_eye_glow(eyes[1], Color(0.6, 0.25, 1.0), bp)
			_scribble(eyes[1], 0.12 * bw, 2 + int(bp * 2))
		"dead":   # Mourning: schwarze Aschetränen
			for e in eyes:
				var pts := [e + Vector2(0, 0.04 * bh)]
				for i in 7:
					pts.append(pts[-1] + Vector2(rng.randf_range(-1.5, 1.5), 0.03 * bh * bp))
				_poly(pts, 1.6, Color(0.02, 0.02, 0.02, 0.92))
				_dab(pts[-1], 2.6, Color(0.02, 0.02, 0.02, 0.92))
		"gate":   # The Gate Remembers: Eisenband quer
			var a := Vector2(PAD - 4, PAD + bh * rng.randf_range(0.25, 0.4))
			var b := Vector2(PAD + bw + 4, PAD + bh * rng.randf_range(0.55, 0.7))
			_line(a, b, 4.0 + 2.0 * bp, Color(0.15, 0.14, 0.13, 1.0), "in")
			_line(a - Vector2(0, 3), b - Vector2(0, 3), 0.9, Color(0.5, 0.47, 0.42, 0.6), "in")
			for k in 5:
				_dab(a.lerp(b, 0.1 + k * 0.2), 2.0, Color(0.45, 0.42, 0.38, 1.0), "in")
		"hurt":   # Old Wound: die Wunde der Gegnerart
			_wound(foe, bp)
		"deaths":   # Frail Flesh: bröckelt an den Rändern
			for i in int(30 * bp):
				_dab(_edge(rng.randf() * TAU, 3.0), rng.randf_range(2.0, 6.0), Color(0, 0, 0, 1), "erase")


func _wound(foe: String, bp: float) -> void:
	var e: Vector2 = eyes[rng.randi() % 2]
	match foe:
		"slinger":   # eingedrückte Steinkerbe
			var c := e + Vector2(0, -0.15 * bh)
			_dab(c, 7.0 * bp, Color(0, 0, 0, 0.55))
			for i in 6:
				_poly(_walk(c, 0.12 * bh * bp, rng.randf() * TAU), 0.9, DARK)
		"breaker":   # zerschmetterte Seite
			var c := Vector2(PAD + bw * (0.15 if rng.randf() < 0.5 else 0.85), PAD + bh * 0.55)
			for i in 7:
				_poly(_walk(c, 0.25 * bh * bp, rng.randf() * TAU), 1.2, DARK)
			_dab(c, 10.0 * bp, Color(0, 0, 0, 1), "erase")
		"shieldbearer":   # ein langer, gerader Schnitt
			var a := _edge(PI * 1.2)
			_line(a, a.lerp(_edge(PI * 0.15), 0.8), 1.8, DARK)
		"lighteater":   # ausgebranntes Auge
			_dab(e, 0.1 * bw * bp, Color(0.05, 0.02, 0.01, 0.6))
			_dab(e, 0.06 * bw, Color(0, 0, 0, 1))
			_eye_glow(e, Color(1.0, 0.35, 0.05), 0.5)
		"lost":   # Bissspuren im Bogen
			var c := Vector2(PAD + bw * 0.5, PAD + bh * 0.85)
			for i in 9:
				var a := PI + i * PI / 8.0
				_dab(c + Vector2(cos(a), sin(a) * 0.6) * 0.18 * bw, 2.2, DARK)
		_:   # Krallenspuren (Kriecher und andere)
			_slashes(e + Vector2(0, 0.12 * bh), 3, DARK, false)


func _curse(id: String) -> void:
	match id:
		"winter":   # Raureif an den Rändern
			for i in 160:
				_dab(_edge(rng.randf() * TAU, rng.randf_range(1.0, 9.0)), rng.randf_range(0.6, 1.8), Color(0.85, 0.92, 1.0, 0.55), "in")
		"blutmond":   # roter Fleck
			var c := _inside()
			for i in 6:
				_dab(c + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6)), rng.randf_range(6, 13),
						Color(0.45, 0.03, 0.02, 0.22), "in")
			_line(c, c + Vector2(1, 0.15 * bh), 1.6, Color(0.4, 0.02, 0.02, 0.8), "in")
		"kraehen":   # zwei Krähenfedern hängen an der Seite
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			for k in 2:
				var a := Vector2(PAD + bw * (0.5 + 0.47 * side), PAD + bh * (0.45 + 0.08 * k))
				_feather(a, a + Vector2(side * (10 + 8 * k), 0.32 * bh))
		"mager":   # vertrocknete Ähre
			var a := Vector2(PAD + bw * 0.08, PAD + bh * 0.3)
			var b := a + Vector2(-14, 0.4 * bh)
			_line(a, b, 1.0, Color(0.6, 0.48, 0.26, 1.0), "out")
			for i in 7:
				var q := a.lerp(b, 0.05 + i * 0.07)
				_dab(q + Vector2(2.5 * (1 if i % 2 else -1), 0), 2.2, Color(0.66, 0.53, 0.3, 1.0), "out")
		"hunger":   # eingefallene Wangen
			for e in eyes:
				_dab(e + Vector2(0, 0.17 * bh), 0.09 * bw, Color(0, 0, 0, 0.2), "in")
		"wahn":   # violettes Gekritzel
			_scribble(eyes[0], 0.16 * bw, 3)


func _lage(id: String) -> void:
	match id:
		"wald":   # Zweig im Riemen
			var a := Vector2(PAD + bw * rng.randf_range(0.3, 0.7), _top_at(PAD + bw * 0.5) + 6)
			var tip := a + Vector2(rng.randf_range(-14, 14), -PAD + 2)
			_line(a, tip, 1.4, Color(0.22, 0.16, 0.1, 1.0), "out")
			_line(a.lerp(tip, 0.5), a.lerp(tip, 0.5) + Vector2(8, -6), 1.0, Color(0.22, 0.16, 0.1, 1.0), "out")
		"bonereach":   # Knochensplitter im Rand
			for i in 7:
				var e := _edge(rng.randf() * TAU, 2.0)
				_line(e, e + Vector2(rng.randf_range(-7, 7), rng.randf_range(-9, 3)), rng.randf_range(1.6, 3.0), Color(0.78, 0.74, 0.64, 1.0))
		"steinhang":   # Steinstaub
			for i in 60:
				_dab(_inside(), rng.randf_range(0.5, 1.4), Color(0.7, 0.68, 0.64, 0.35), "in")
		"bach":   # Moos am unteren Rand
			for i in 50:
				_dab(_edge(rng.randf_range(0.2, 0.8) * PI, rng.randf_range(1.0, 6.0)), rng.randf_range(0.8, 2.2),
						Color(0.16, 0.22, 0.1, 0.6), "in")


## Niederlage: ein Stück bricht mit zackiger Kante heraus
func _break_off() -> void:
	var a: float = [0.75 * PI, 0.25 * PI, -0.25 * PI, -0.75 * PI][rng.randi() % 4]
	var p1 := _edge(a - 0.4)
	var p2 := _edge(a + 0.4)
	var e := _edge(a)
	var n := (p2 - p1).orthogonal().normalized()
	if n.dot(e - p1) < 0.0:
		n = -n
	var edge := []
	for i in 13:
		edge.append(p1.lerp(p2, i / 12.0) + n * rng.randf_range(-4.0, 4.0))
	var box := Rect2(p1, Vector2.ZERO).expand(p2).expand(e).grow(4)
	for y in range(maxi(int(box.position.y), 0), mini(int(box.end.y), img.get_height())):
		for x in range(maxi(int(box.position.x), 0), mini(int(box.end.x), img.get_width())):
			var q := Vector2(x, y)
			var k := clampi(int(clampf((q - p1).dot(p2 - p1) / (p2 - p1).length_squared(), 0.0, 1.0) * 12.0), 0, 12)
			if n.dot(q - edge[k]) > 0.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	_poly(edge, 1.2, DARK)


## Eine Kerbe je Nacht, in Fünfergruppen (vier Striche, einer quer), bis zu zwei Gruppen je Reihe
func _tally(n: int, at: Vector2) -> void:
	var hgt := 0.06 * bh
	var sx := maxf(0.022 * bw, 3.5)
	for g in ceili(mini(n, 20) / 5.0):
		var cnt := mini(n - g * 5, 5)
		var row := g / 2
		var groups := mini(ceili(mini(n, 20) / 5.0) - row * 2, 2)
		var x0 := at.x - (groups * 6.0 * sx) * 0.5 + (g % 2) * 6.0 * sx
		var y0 := at.y + row * hgt * 1.4
		for i in mini(cnt, 4):
			var a := Vector2(x0 + i * sx, y0)
			_line(a + Vector2(1, 1), a + Vector2(0.6 * sx * 0.3 + 1, hgt + 1), 1.0, Color(0, 0, 0, 0.6))
			_line(a, a + Vector2(0.6 * sx * 0.3, hgt), 0.8, Color(0.9, 0.85, 0.75, 0.85))
		if cnt == 5:
			_line(Vector2(x0 - sx * 0.5, y0 + hgt * 0.75), Vector2(x0 + 3.5 * sx, y0 + hgt * 0.2), 0.8,
					Color(0.9, 0.85, 0.75, 0.85))


# --- Pinsel -----------------------------------------------------------------------------------------------------

func _p(v: Vector2) -> Vector2:
	return Vector2(PAD + v.x * bw, PAD + v.y * bh)


func _alpha(q: Vector2) -> float:
	var x := int(q.x)
	var y := int(q.y)
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return 0.0
	return img.get_pixel(x, y).a


## Randpunkt der Maske in Richtung a (von der Mitte aus), depth Pixel nach innen
func _edge(a: float, depth := 0.0) -> Vector2:
	var c := Vector2(PAD + bw * 0.5, PAD + bh * 0.5)
	var d := Vector2(cos(a) * bw, sin(a) * bh).normalized()
	var q := c
	while _alpha(q + d) > 0.5:
		q += d
	return q - d * depth


func _inside() -> Vector2:
	for i in 30:
		var q := Vector2(PAD + bw * rng.randf_range(0.15, 0.85), PAD + bh * rng.randf_range(0.15, 0.85))
		if _alpha(q) > 0.9:
			return q
	return Vector2(PAD + bw * 0.5, PAD + bh * 0.5)


func _top_at(x: float) -> float:
	var y := 0.0
	while y < img.get_height() - 1 and _alpha(Vector2(x, y)) < 0.5:
		y += 1.0
	return y


## Zitternder Pfad (Riss, Ader) von a aus Richtung Mitte bzw. dir
func _walk(a: Vector2, length: float, dir := INF) -> Array:
	var d := (Vector2(PAD + bw * 0.5, PAD + bh * 0.5) - a).angle() if dir == INF else dir
	var pts := [a]
	var n := int(length / 5.0)
	for i in n:
		d += rng.randf_range(-0.7, 0.7) if rng.randf() < 0.3 else rng.randf_range(-0.15, 0.15)
		pts.append(pts[-1] + Vector2(cos(d), sin(d)) * 5.0)
	return pts


## mode: "in" nur auf der Maske, "out" auch daneben, "glow" aufhellend, "erase" radiert aus
func _dab(c: Vector2, r: float, col: Color, mode := "in") -> void:
	for y in range(maxi(int(c.y - r - 1), 0), mini(int(c.y + r + 2), img.get_height())):
		for x in range(maxi(int(c.x - r - 1), 0), mini(int(c.x + r + 2), img.get_width())):
			var a := col.a * clampf(r + 0.5 - Vector2(x, y).distance_to(c), 0.0, 1.0)
			if a <= 0.0:
				continue
			var p := img.get_pixel(x, y)
			if mode == "erase":
				p.a *= 1.0 - a
			elif mode == "out":
				p = Color(p.lerp(col, a), maxf(p.a, a))
			else:
				a *= p.a
				if a <= 0.0:
					continue
				var rgb := Color(p.r + col.r * a, p.g + col.g * a, p.b + col.b * a) if mode == "glow" else p.lerp(col, a)
				p = Color(rgb, p.a)
			img.set_pixel(x, y, p)


func _line(a: Vector2, b: Vector2, r: float, col: Color, mode := "in") -> void:
	var n := maxi(int(a.distance_to(b) / maxf(r * 0.5, 0.6)), 1)
	for i in n + 1:
		_dab(a.lerp(b, float(i) / n), r, col, mode)


func _poly(pts: Array, r: float, col: Color, mode := "in") -> void:
	for i in pts.size() - 1:
		_line(pts[i], pts[i + 1], r, col, mode)


func _eye_glow(e: Vector2, col: Color, p: float) -> void:
	_dab(e, 0.07 * bw, Color(col, 0.1 * p), "glow")
	_dab(e, 0.03 * bw, Color(col, 0.3 * p), "glow")
	_dab(e, 0.01 * bw, Color(col.lightened(0.3), 0.5), "glow")


func _slashes(c: Vector2, n: int, col: Color, ember: bool) -> void:
	for i in n:
		var a := c + Vector2((i - 1) * 6.0, -0.08 * bh)
		var b := a + Vector2(-10.0, 0.16 * bh)
		_line(a, b, 2.0, col)
		if ember:
			_line(a, b, 0.7, Color(1.0, 0.3, 0.08, 0.7), "glow")


## eingeritzte Zeichen (Wahnsinn): kurze, gerade Kratzer um das Auge
func _scribble(c: Vector2, r: float, n: int) -> void:
	for k in n * 3:
		var a := c + Vector2(rng.randf_range(-r, r), rng.randf_range(-r, r) * 0.8)
		var d := rng.randf() * TAU
		_line(a, a + Vector2(cos(d), sin(d)) * rng.randf_range(3.0, 7.0), 0.6, VIOLET)


func _hand(c: Vector2, s: float) -> void:
	var col := Color(0.09, 0.08, 0.07, 0.55)
	_dab(c, s * 0.5, col)
	for i in 5:
		var a := -PI * 0.5 + (i - 2) * 0.38
		_line(c, c + Vector2(cos(a), sin(a)) * s * (0.8 if i in [0, 4] else 1.05), s * 0.14, col)


func _feather(a: Vector2, b: Vector2) -> void:
	var col := Color(0.04, 0.04, 0.05, 0.95)
	_line(a, b, 0.8, col, "out")
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	for i in 14:
		var q := a.lerp(b, 0.25 + i * 0.05)
		var w := 6.0 * sin(PI * (0.25 + i * 0.05))
		_line(q, q + n * w + d * 3.0, 0.7, col, "out")
		_line(q, q - n * w + d * 3.0, 0.7, col, "out")
