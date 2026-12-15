## 15.12. (Schritt 3, Platzhalter ersetzen): knorrige tote Bäume statt Spieße. Ein Baum = ein Mesh (Stamm mit
## Wurzelanlauf, gebogene Äste in zwei Stufen), Farbe über Eckpunkte: unten verkohlt-dunkel, oben aschgrau.
## Wenige Varianten, alle Bäume einer Variante in einem MultiMesh (forest.gd). Höhe 4 m, Fuß im Ursprung.
class_name TreeMesh

const HEIGHT := 4.0
const BARK_LOW := Color(0.1, 0.09, 0.08)
const BARK_HIGH := Color(0.4, 0.37, 0.34)


static func build(seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lean := Vector3(rng.randf_range(-0.12, 0.12), 1.0, rng.randf_range(-0.12, 0.12)).normalized()
	_limb(st, rng, Vector3(0, -0.1, 0), lean, HEIGHT * rng.randf_range(0.8, 0.95), 0.28, 0.04, 6, 6, 0)
	for k in 4:   # Wurzelanlauf: läuft flach in den Boden
		var a := TAU * (k + rng.randf_range(0.0, 0.6)) / 4.0
		var o := Vector3(cos(a), 0, sin(a))
		_tube(st, [Vector3(0, 0.5, 0) + o * 0.1, Vector3(0, 0.12, 0) + o * 0.4, Vector3(0, -0.05, 0) + o * 0.75],
				[0.13, 0.08, 0.03], 4, rng, 0.0)
	st.generate_normals()
	return st.commit()


## Stumpf: kurzer Stamm mit gezackter Bruchkante (1 m hoch → im Spiel gestaucht).
static func stump() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube(st, [Vector3.ZERO, Vector3(0, 0.5, 0), Vector3(0.03, 0.75, 0)], [0.34, 0.3, 0.27], 7, rng, 0.35)
	for k in 3:
		var a := TAU * (k + rng.randf()) / 3.0
		_tube(st, [Vector3(0, 0.25, 0), Vector3(cos(a) * 0.45, -0.05, sin(a) * 0.45)], [0.15, 0.05], 4, rng, 0.0)
	st.generate_normals()
	return st.commit()


## Ast von p in Richtung d: gebogene Röhre, verzweigt sich (depth). Gibt die Spitze zurück.
static func _limb(st: SurfaceTool, rng: RandomNumberGenerator, p: Vector3, d: Vector3, length: float, r0: float, r1: float,
		sides: int, segs: int, depth: int) -> Vector3:
	var pts := [p]
	var rads := [r0]
	var dir := d
	var wob := 0.12 if depth == 0 else 0.35
	for s in segs:
		dir = (dir + Vector3(rng.randf_range(-wob, wob), rng.randf_range(-0.05, 0.1), rng.randf_range(-wob, wob))).normalized()
		pts.append(pts[-1] + dir * length / segs)
		rads.append(lerpf(r0, r1, float(s + 1) / segs))
	_tube(st, pts, rads, sides, rng, 0.0)
	if depth >= 2:
		return pts[-1]
	# Äste aus dem oberen Teil
	var n := 5 if depth == 0 else 3
	for b in n:
		var t := rng.randf_range(0.35 if depth == 0 else 0.3, 0.95)
		var idx := clampi(int(t * segs), 1, segs - 1)
		var base: Vector3 = pts[idx]
		var a := TAU * (float(b) / n) + rng.randf_range(-0.5, 0.5)
		var out := Vector3(cos(a), 0.0, sin(a))
		var bd := (dir * rng.randf_range(0.6, 1.2) + out).normalized()
		var bl := length * (0.45 if depth == 0 else 0.45) * rng.randf_range(0.7, 1.1) * (1.15 - t * 0.4)
		_limb(st, rng, base, bd, bl, rads[idx] * 0.55, 0.012, 4, 3 if depth == 0 else 2, depth + 1)
	return pts[-1]


## Röhre durch pts mit Halbmessern rads; Farbe nach Höhe (unten dunkel). rough: Rinde unregelmäßig.
static func _tube(st: SurfaceTool, pts: Array, rads: Array, sides: int, rng: RandomNumberGenerator, rough: float) -> void:
	var rings := []
	for i in pts.size():
		var fwd: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := fwd.cross(Vector3(0.3, 0.1, 1.0).normalized()).normalized()
		var up := side.cross(fwd)
		var ring := []
		for s in sides:
			var a := TAU * s / sides
			var rr: float = rads[i] * (1.0 + rng.randf_range(-rough, rough) * (1.0 if i == pts.size() - 1 else 0.3))
			ring.append(pts[i] + (side * cos(a) + up * sin(a)) * rr)
		rings.append(ring)
	for i in pts.size() - 1:
		for s in sides:
			var a: Vector3 = rings[i][s]
			var b: Vector3 = rings[i][(s + 1) % sides]
			var c: Vector3 = rings[i + 1][s]
			var e: Vector3 = rings[i + 1][(s + 1) % sides]
			for v in [a, c, b, b, c, e]:
				st.set_color(BARK_LOW.lerp(BARK_HIGH, clampf(v.y / HEIGHT, 0.0, 1.0)))
				st.add_vertex(v)
	# Deckel oben (Bruchkante)
	var last: Array = rings[-1]
	for s in sides:
		st.set_color(BARK_HIGH)
		for v in [pts[-1], last[(s + 1) % sides], last[s]]:
			st.add_vertex(v)
