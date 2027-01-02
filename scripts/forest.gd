## Der Wald: alle Bäume draußen sind fällbar.
## Für gute Leistung im Browser gibt es KEIN eigenes Objekt pro Baum: alle Stämme werden in einem Rutsch
## gezeichnet (MultiMesh), und hier stehen nur Listen (Ort, Holz, Nachwachs-Zeit).
## Die Försterei pflanzt nach; dazu wachsen Bäume von selbst langsam
## wieder (Wunsch Max, 4.12.): jeder gefällte Baum treibt im Schnitt nach Config.tree_wild_seed s neu aus.
## Wie viel Holz ein Baum noch hat, steht nur über Bäumen, an denen gerade gehackt wird.
extends Node3D

const CELL := 4.0                  # Rastergröße für die schnelle "nächster Baum"-Suche
const LABEL_TIME := 3.0
const STUMP_WOOD := 2              # ein Stumpf gibt beim Ausrupfen so viel Holz            # s, so lange bleibt die Holz-Anzeige nach dem letzten Hieb

var _pos := PackedVector3Array()
var _height := PackedFloat32Array()
var _yaw := PackedFloat32Array()
var _wood := PackedInt32Array()
var _grow := {}                    # Försterei: Setzling -> Sekunden, bis er wieder ein Baum ist
var _grow_vis := 0.0
var _wild_t := 0.0                 # Takt für das Nachwachsen von selbst
var _grid := {}                    # Vector2i -> Array[int]
var _moved := false                # Spielstand von vor einer Änderung der Karte (andere Zahl an Bäumen)
var _now := PackedInt32Array()     # Nummer vor dem Auslichten (1.1.2027) -> heutige Nummer, −1 = dort steht keiner mehr
var _base := 0                     # so viele Bäume kommen aus der Karte; dahinter die Plätze der Förstereien
var _labels := {}                  # Baum -> [Label3D, Restzeit]
## 22.12. (große Karte, ~11 000 Bäume): gezeichnet und mit Kollision versehen werden nur die Bäume rund um den Helden.
var _slot := {}                    # Baum -> Platz im MultiMesh seiner Art (Baum und Stumpf), Platz des Nadelteppichs
var _shapes := {}                  # Baum -> CollisionShape3D; nur stehende Bäume halten auf
var _pool: Array[CollisionShape3D] = []
var _focus := Vector3.INF
var _r := 0.0
var _player: Node3D
var _open_at := Vector3.INF         # Bauplatz, der gerade gesetzt wird: rundum kahl statt um den Helden (INF = keiner)
const Outline := preload("res://scripts/look/baum_umriss.gd")   # Umriss, Zellen und Schnittstellen aus dem Bäcker
const KINDS := 6                   # Baum i hat die Art i % KINDS: Urfichte, Lanzentanne, Wettertanne, Witwenfichte, Krummkiefer, Jungfichte
const WOOD := [1.5, 1.0, 1.5, 1.0, 0.6, 0.4]   # Holz je Art, mal Config.tree_wood (im Schnitt 1)
static var TEX := range(KINDS).map(func(v: int) -> Array: return ["farbe", "normale", "tiefe"].map(func(t: String) -> Texture2D:
	return load("res://assets/look/wald/baum%d_%s.webp" % [v, t])))
const SIZE := 1.0 / 3.75           # Höhe aus der Karte (2,5–4,5) -> Maßstab: die großen Arten 9 bis 17 m, die kleinen 3 bis 6 m
var _trees: Array[MultiMesh] = []  # je Art
var _stumps: Array[MultiMesh] = []
var _mats: Array[ShaderMaterial] = []
var _litter: MultiMesh             # Nadelteppich und Kronenschatten am Boden
## 23.12. (Max: „der gesamte Ablauf, wie er in echt wäre“): Fallkerb auf der Seite, zu der er fallen soll, Fällschnitt von
## der anderen, er kippt, wird vom Fuß zur Spitze entastet und von der Spitze her in Stücke gehackt; übrig bleibt der Stumpf.
## Wie weit ein Baum ist, sagen allein _wood und _part (step) – wer weitermacht, setzt genau dort an (work_at, hit).
const NOTCH := 0.62                # Anteil von Config.tree_fell für den Fallkerb, der Rest ist der Fällschnitt
const CROWN := 0.12                # Anteil der Stammhöhe, ab dem Äste sitzen
const PIECES := 7                  # in so viele Stücke wird der Stamm gehackt
const FALL_END := 1.5              # rad – der Stumpf und die Äste halten den Stamm knapp über dem Boden
const RIGHT := Vector3(0.7071, 0, -0.7071)   # im Bild nach rechts bzw. zur Kamera hin (sie dreht sich nie)
const FRONT := Vector3(0.7071, 0, 0.7071)
var _part := {}                    # angefangenes Holz (0…1)
var _dir := {}                     # angehackter Baum -> Fallrichtung
var _fall := {}                    # kippender Baum -> Sturz


## Ein Baum, der gerade umfällt (31.12., Max: „sehr statisch“).
class Sturz:
	var angle := 0.045
	var speed := 0.0
	var bend := 0.0                # Krone gegen den Stamm versetzt, Anteil der Höhe (+ = in Fallrichtung)
	var whip := 0.0                # Tempo davon
	var hop := 0.0                 # m – der Fuß springt beim Aufprall vom Stumpf
	var hop_v := 0.0
	var creak := 1.0               # s – so lange hält ihn der letzte Rest Holz
	var snap := 0.0                # s bis zur nächsten reißenden Faser
	var full := 0.0                # 0…1 – die um den Helden kahle Krone (CLEAR) ist wieder dicht
	var drift := 0.0               # s bis zum nächsten Schwall Nadeln
	var landed := false
var _tilt := {}                    # liegender Stamm, der sich gerade setzt -> Winkel
const CLEAR := Vector2(5.5, 8.5)   # m um den Helden im Bild: innen kahl, außen volle Kronen
const SHAKE := 0.5                 # s
const VIEW := Basis(Vector3(0.70711, 0, -0.70711), Vector3(-0.40825, 0.8165, -0.40825), Vector3(0.57735, 0.57735, 0.57735))   # Spielkamera
var _shake := {}                   # getroffener Baum -> Restzeit des Zitterns
var _hands := {}                   # Baum -> [wer daran arbeitet, wann zuletzt (ms)]


func _ready() -> void:
	add_to_group("forest")


## Bäume anlegen (von world.gd aufgerufen). trees: [Position, Höhe, Drehung]
func setup(trees: Array) -> void:
	for t in trees:
		var i := _pos.size()
		if t.size() > 3:               # Auslichten (1.1., Max: lichterer Wald)
			_now.append(-1)
			continue
		_now.append(i)
		_pos.append(t[0])
		_height.append(t[1])
		_yaw.append(t[2])
		_wood.append(_share(i, Config.tree_wood))
		var c := _cell(t[0])
		if not _grid.has(c):
			_grid[c] = []
		_grid[c].append(i)
	_base = _pos.size()
	_build_multimesh()


func count() -> int:
	return _pos.size()


func tree_pos(i: int) -> Vector3:
	return _pos[i]


## Holz: voller Baum (_wood > 0) – oder ein Stumpf zum Ausrupfen (Wunsch Max, elfter Chat: zählt als 2 Holz).
## _wood: > 0 Baum, 0 Stumpf, −1 halb ausgerupft, ≤ −2 weg (die Försterei kann dort neu pflanzen).
func has_wood(i: int) -> bool:
	return i >= 0 and i < _wood.size() and (_wood[i] > 0 or is_stump(i))


func standing(i: int) -> bool:
	return _wood[i] > _share(i, Config.tree_wood) - _share(i, Config.tree_fell)


## Holzmenge aus Config, umgerechnet auf die Art des Baums.
func _share(i: int, amount: int) -> int:
	return roundi(amount * WOOD[i % KINDS])


## Mitte und Halbmesser des Stamms am Schnitt (m).
func _cut(i: int) -> Vector2:
	return _spine(i, Outline.CUT) * _height[i] * SIZE


## Welche der gebackenen Drehungen man sieht (rechnet wie shaders/impostor.gdshader).
func _view(i: int) -> int:
	return posmod(roundi(_yaw[i] / TAU * Outline.VIEWS), Outline.VIEWS)


func is_stump(i: int) -> bool:
	return i >= 0 and i < _wood.size() and _wood[i] <= 0 and _wood[i] > -STUMP_WOOD and not _grow.has(i)


## Nächster Baum oder Stumpf mit Holz im Umkreis (oder -1). Ein liegender Stamm zählt auf ganzer Länge.
## Mit who (Bewohner) gehen angefangene Bäume vor, Stümpfe kommen zuletzt, und jeder sucht sich möglichst seinen eigenen Baum.
func nearest(at: Vector3, radius: float, min_z := -INF, who: Node3D = null) -> int:
	var best := -1
	var best_d := INF
	var c := _cell(at)
	var r := int(ceil(radius / CELL))
	var found := _dir.keys()   # der Fuß eines liegenden Stamms kann weiter weg sein
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			found.append_array(_grid.get(Vector2i(c.x + dx, c.y + dz), []))
	for i in found:
		if not has_wood(i) or _pos[i].z < min_z:
			continue
		var stump := is_stump(i)
		var p := _pos[i]
		if who == null and not stump and not standing(i):
			p = Geometry3D.get_closest_point_to_segment(at, p, _on_log(i, _height_of(i, ceili(step(i).w))))
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if d >= radius:
			continue
		if who:
			d += (1000.0 if _taken(i, who) else 0.0) + (5000.0 if stump else 0.0)
			if d < 1000.0 and (_wood[i] < _share(i, Config.tree_wood) or _part.has(i)):
				d -= 500.0
		if d < best_d:
			best_d = d
			best = i
	return best


## Auf dem Platz eines Gebäudes und im Bild davor wächst nichts nach.
func _blocked(i: int) -> bool:
	var f := get_tree().get_first_node_in_group("fortress")
	return f != null and (f.construction.on_building(_pos[i]) or (i < _base and _before_house(f, _pos[i])))


## Welche Bäume stehen oder liegen auf diesen Waben? (30.12., Max: erst fällen, dann bauen; Stümpfe räumt der Bau weg)
func trees_on(plot: Array) -> Array:
	var out := {}
	for c in plot:
		for dx in [-1, 1]:
			for dz in [-1, 1]:
				for i in _grid.get(_cell(c + Vector3(dx, 0, dz) * Hex.radius()), []):
					if _wood[i] > 0 and _pos[i].distance_to(c) < Hex.radius() and Hex.key(Hex.center(_pos[i])) == Hex.key(c):
						out[i] = true
	return out.keys()


var marked := []                   # Bäume auf einem Bauplatz des Dorfrats: Bewohner, die Holz machen, fällen sie zuerst


## Der nächste freie Baum davon (-1 = keiner).
func nearest_marked(who: Node3D) -> int:
	var best := -1
	for i in marked:
		if _wood[i] > 0 and not _taken(i, who) and (best < 0
				or who.global_position.distance_to(_pos[i]) < who.global_position.distance_to(_pos[best])):
			best = i
	return best


## Auf dem Platz eines Gebäudes bleibt kein Baum und kein Stumpf (neuer Bau, Spielstand). loaded: Stände, deren Bäume im
## Dorf noch anders standen, bekommen auch vor den Häusern keine neuen.
func clear_buildings(loaded := false) -> void:
	var f := get_tree().get_first_node_in_group("fortress")
	for i in _pos.size():
		if _pos[i].z > Zones.CAMP_MIN_Z and _wood[i] > -STUMP_WOOD and (f.construction.on_building(_pos[i])
				or (loaded and _moved and i < _base and _before_house(f, _pos[i]))):
			_remove(i)


## Wo test zutrifft, steht kein Baum mehr (Ruine, zones/ruin.gd).
func clear(test: Callable) -> void:
	for i in _pos.size():
		if _wood[i] > -STUMP_WOOD and test.call(_pos[i]):
			_remove(i)


func _remove(i: int) -> void:
	_wood[i] = -STUMP_WOOD
	_grow.erase(i)
	_set_visual(i)


func _before_house(f: Fortress, p: Vector3) -> bool:
	return p.z < ZoneDefs.GROVE_MIN_Z and f.buildings.any(func(b):
		var d: Vector3 = p - b.position
		return d.dot(FRONT) > 0.0 and d.dot(FRONT) < 9.0 and absf(d.dot(RIGHT)) < 2.6)


## Arbeitet dort gerade jemand anderes?
func _taken(i: int, who: Node3D) -> bool:
	return _hands.has(i) and _hands[i][0] != who.get_instance_id() and Time.get_ticks_msec() - _hands[i][1] < 3000


## Fortschritt: x = Fallkerb, y = Fällschnitt, z = entastet (je 0…1), w = so viele Stücke Stamm liegen noch (0…PIECES).
func step(i: int) -> Vector4:
	var full := _share(i, Config.tree_wood)
	var fell := _share(i, Config.tree_fell)
	var limb := float(_share(i, Config.tree_limb))
	var done := full - _wood[i] + float(_part.get(i, 0.0))
	var notch := fell * NOTCH
	var limbed := done - fell
	var trunk := full - fell - limb
	return Vector4(clampf(done / notch, 0.0, 1.0), clampf((done - notch) / (fell - notch), 0.0, 1.0),
			clampf(limbed / limb, 0.0, 1.0), clampf((trunk - limbed + limb) / trunk, 0.0, 1.0) * PIECES)


## Wo jetzt gearbeitet wird: [Standplatz, Stelle für die Axt, Axthieb ("" = der Baum fällt gerade, warten)].
func work_at(i: int, who: Node3D) -> Array:
	var s := _height[i] * SIZE
	var p := _pos[i]
	var from := who.global_position
	if _fall.has(i):
		return [from, p, ""]
	var other := _taken(i, who)
	if not _hands.has(i) or Time.get_ticks_msec() - _hands[i][1] > 1000:   # hier fängt gerade jemand (wieder) an
		if step(i).x == 0.0 and _wood[i] > 0:
			_dir.erase(i)   # noch heil: er fällt zu der Seite, von der man kommt
			_fall_dir(i, from)
		elif not standing(i) and _wood[i] > 0 and not _clear(i, _fall_dir(i), 1.0):
			_dir.erase(i)   # liegt in einem Gebäude (ältere Stände, später gebaut)
			_fall_dir(i)
			_set_visual(i)
	if not other:
		_hands[i] = [who.get_instance_id(), Time.get_ticks_msec()]
	var st := step(i)
	if standing(i) or _wood[i] <= 0:
		var thick := _cut(i).y * 0.8
		var side := RIGHT * signf(Vector3(sin(_fall_dir(i, from)), 0, cos(_fall_dir(i, from))).dot(RIGHT))
		if not standing(i):
			side = (from - p).slide(Vector3.UP).normalized()   # Stumpf: von da, wo er steht
		elif st.x >= 1.0:
			side = -side
		if other:
			side = side.rotated(Vector3.UP, 1.0)
		var stand := p + side * (thick + Axthieb.REACH - 0.1)
		if standing(i) and Geometry3D.get_closest_point_to_segment(p, from, stand).distance_to(p) < thick + 0.5:
			return [p + FRONT * (thick + 1.3), p, ""]                    # erst vorn um den Stamm herum
		return [stand, p + side * thick + Vector3(0, Outline.CUT * s, 0), "Hieb_Seite" if standing(i) else "Hieb_Boden"]
	var top := _height_of(i, PIECES)
	var at := _on_log(i, lerpf(top * CROWN, top, st.z) if st.z < 1.0 else _height_of(i, ceili(st.w) - 1))
	var out := Vector3(cos(_fall_dir(i)), 0, -sin(_dir[i]))
	out *= signf(out.dot(FRONT)) * (-1.0 if other else 1.0)    # Entasten: vor der Krone, sonst verdeckt sie ihn
	if st.z >= 1.0:
		out = -out                                            # Zerteilen: hinter dem Stamm, da sieht man die Axt einschlagen
	return [Vector3(at.x, 0, at.z) + out * (Axthieb.REACH - 0.05), at, "Hieb_Boden"]


## Ein Axthieb trifft (im Bild, in dem die Schneide einschlägt): Zittern, Späne, Klang. effort = Arbeit seit dem letzten
## Hieb in Holz, most = so viel kann er noch tragen. Gibt zurück, wie viel Holz dabei abfällt.
func hit(i: int, who: Node3D, effort: float, most: int) -> int:
	if not has_wood(i) or _fall.has(i):
		return 0
	var at: Vector3 = work_at(i, who)[1]
	var lying := _wood[i] > 0 and not standing(i)
	var st := step(i)
	if lying:
		_tilt[i] = _angle(i)   # nach dem Hieb setzt er sich neu
	var before := ceili(st.w)
	var ends := range(before + 1).map(func(k: int) -> Vector3: return _on_log(i, _height_of(i, k)))
	_part[i] = _part.get(i, 0.0) + effort
	var got := 0
	while _part[i] >= 1.0 and got < most and has_wood(i) and not _fall.has(i):
		_part[i] -= 1.0
		_wood[i] -= 1
		got += 1
		if _wood[i] == _share(i, Config.tree_wood) - _share(i, Config.tree_fell):
			_fell(i)
	_part[i] = minf(_part[i], 0.99)
	if _fall.has(i) or (got > 0 and _wood[i] == 0) or not has_wood(i):
		_part.erase(i)
	_shake[i] = SHAKE
	_show_label(i, who)
	Sfx.play_at("chop", at, 0.0, 0.12)
	if _slot.has(i):
		ImpactFx.chips(get_parent(), at)
		if lying and st.z < 1.0:
			ImpactFx.twigs(get_parent(), at)
		for k in range(before, ceili(step(i).w), -1) if lying else []:   # ein Stück Stamm ist durch
			ImpactFx.log_piece(get_parent(), ends[k - 1], ends[k], _spine(i, _height_of(i, k - 0.5)).y * _height[i] * SIZE, FRONT, TEX[i % KINDS][0], _bark(i, k))
		_set_visual(i)
	if _wood[i] <= 0:
		_dir.erase(i)
		_tilt.erase(i)
	return got


## Höhe am Stamm (m im Bild-Maßstab) nach k der PIECES Stücke.
func _height_of(i: int, k: float) -> float:
	return lerpf(Outline.CUT, Outline.TOPS[i % KINDS], k / PIECES)


## Stammlinie: Mitte (seitlich im Bild) und Halbmesser auf Höhe h, wie im Atlas.
func _spine(i: int, h: float) -> Vector2:
	var t := inverse_lerp(Outline.CUT, Outline.TOPS[i % KINDS], h) * (Outline.SPINE_N - 1)
	var k := clampi(int(t), 0, Outline.SPINE_N - 2)
	var line: Array = Outline.SPINE[i % KINDS]
	var from := _view(i) * Outline.SPINE_N + k
	return line[from].lerp(line[from + 1], clampf(t - k, 0.0, 1.0))


## Wo im Atlas die Rinde des k-ten Stücks liegt (shaders/rundholz.gdshader: strip).
func _bark(i: int, k: int) -> Vector4:
	return Outline.bark(i % KINDS, _view(i), _spine(i, _height_of(i, k - 0.5)), _height_of(i, k - 1), _height_of(i, k))


## Punkt am liegenden Stamm auf Höhe h (rechnet wie shaders/impostor.gdshader).
func _on_log(i: int, h: float) -> Vector3:
	var a := _angle(i)
	var d := _fall_dir(i)
	var axis := Vector3(sin(d) * sin(a), cos(a), cos(d) * sin(a))
	var flat := axis * VIEW
	var side := VIEW * Vector3(flat.y, -flat.x, 0).normalized()
	return _pos[i] + (Vector3.UP * Outline.CUT + axis * (h - Outline.CUT) + side * _spine(i, h).x) * _height[i] * SIZE


func _angle(i: int) -> float:
	return _fall[i].angle if _fall.has(i) else _tilt.get(i, _rest(i))


## So liegt der Stamm: erst halten ihn die Äste oben, entastet sinkt die Spitze auf den Boden.
func _rest(i: int) -> float:
	var st := step(i)
	var long := maxf(_height_of(i, ceili(st.w)) - Outline.CUT, 0.8)
	return lerpf(FALL_END, PI / 2.0 + asin(minf((Outline.CUT - 0.15) / long, 0.6)), smoothstep(0.6, 1.0, st.z))


## Försterei: den nächsten Baumstumpf (ohne Setzling) im Umkreis bepflanzen. false = keiner da.
func plant_near(at: Vector3, radius: float, speed := 1.0) -> bool:
	var best := -1
	var best_d := radius
	var c := _cell(at)
	var r := int(ceil(radius / CELL))
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var key := Vector2i(c.x + dx, c.y + dz)
			if not _grid.has(key):
				continue
			for i in _grid[key]:
				if _wood[i] > 0 or _grow.has(i) or _blocked(i):
					continue
				var d := Vector2(_pos[i].x - at.x, _pos[i].z - at.z).length()
				if d < best_d:
					best_d = d
					best = i
	if best < 0:
		return false
	_grow[best] = Config.tree_regrow / speed   # 56. Chat: mit Pflanzer schneller
	_set_visual(best)
	return true


## Försterei (Wunsch Max, 13.12.): eigene Baumplätze rund ums Gebäude. Neue Plätze bekommen gleich einen Setzling;
## Plätze, die es schon gibt (Spielstand), bleiben, wie sie sind.
func add_spots(points: Array) -> void:
	var added := []
	var f := get_tree().get_first_node_in_group("fortress")
	for p in points:
		if _spot_at(p) >= 0 or Lanes.in_view(p) or _before_house(f, p):
			continue
		added.append(_add_tree(p, randf_range(3.0, 4.5), randf() * TAU))
	if added.is_empty():
		return
	for i in added:
		_grow[i] = Config.tree_regrow
	_refresh_view()


func _spot_at(p: Vector3) -> int:
	for i in range(_base, _pos.size()):
		if Vector2(_pos[i].x - p.x, _pos[i].z - p.z).length() < 0.5:
			return i
	return -1


## Leerer Platz (nichts zu sehen), bis die Försterei pflanzt.
func _add_tree(p: Vector3, h: float, yaw: float) -> int:
	var i := _pos.size()
	_pos.append(p)
	_height.append(h)
	_yaw.append(yaw)
	_wood.append(-STUMP_WOOD)
	var c := _cell(p)
	if not _grid.has(c):
		_grid[c] = []
	_grid[c].append(i)
	return i


## Schatten „Weg 2“ (16. Chat): stehende Bäume im Umkreis als Kreise (x, z, Halbmesser) an `out` anhängen.
## Stümpfe und Setzlinge werfen keinen Schatten. Abgefragt von Lights.occluders_for().
func shadow_circles(at: Vector2, radius: float, out: Array) -> void:
	var c := Vector2i(floori(at.x / CELL), floori(at.y / CELL))
	var r := int(ceil(radius / CELL))
	var rad := Config.shadow_tree_r
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var key := Vector2i(c.x + dx, c.y + dz)
			if not _grid.has(key):
				continue
			for i in _grid[key]:
				if not standing(i):
					continue
				out.append(Vector3(_pos[i].x, _pos[i].z, rad))


## Steht im Bild ein Baum vor dieser Stelle? (scripts/look/umriss.gd) Die Kamera schaut entlang -FRONT schräg nach unten:
## ein Baum verdeckt, was hinter ihm unter seinem Bild liegt.
func hides(p: Vector3) -> bool:
	var c := {}
	for k in 6:
		var m := _cell(p + FRONT * k * CELL)
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				c[m + Vector2i(dx, dz)] = true
	for key in c:
		for i in _grid.get(key, []):
			var d := _pos[i] - p
			var size: Vector4 = Outline.RECTS[i % KINDS] * _height[i] * SIZE
			var away := d.dot(FRONT)
			if standing(i) and away > 0.2 and away < 1.73 * (size.y + size.w * 0.5) and absf(d.dot(RIGHT)) < size.z * 0.5:
				return true
	return false


## Beim Setzen eines Gebäudes (Baumenü) den Blick auf den Bauplatz freigeben.
func open_view(p: Vector3) -> void:
	_open_at = p
	for mm in _mats:
		mm.set_shader_parameter("hero", p)   # im Baumenü steht das Spiel still
		mm.set_shader_parameter("clear_r", CLEAR if p == Vector3.INF else Vector2(9.0, 12.0))


func growing() -> int:
	return _grow.size()


func _process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	var at := _player.global_position if _player else Vector3.ZERO
	for mm in _mats:
		mm.set_shader_parameter("hero", at if _open_at == Vector3.INF else _open_at)
	var r := Outland.view_radius(self)
	if Lights.below:
		return
	if at.distance_to(_focus) > Outland.STEP or absf(r - _r) > 1.0:
		_focus = at
		_r = r
		_refresh_view()
	_fall_step(delta)
	# Von selbst (Wunsch Max, 4.12.): gefällte Bäume treiben langsam wieder aus
	_wild_t -= delta
	if _wild_t <= 0.0:
		_wild_t = 10.0
		var p := 10.0 / maxf(Config.tree_wild_seed, 10.0)
		for i in _wood.size():
			if _wood[i] <= 0 and not _grow.has(i) and randf() < p and not _blocked(i):
				_grow[i] = Config.tree_regrow * Config.tree_wild_slow
				_set_visual(i)
	# Setzlinge wachsen (alle paar Sekunden neu zeichnen)
	if not _grow.is_empty():
		_grow_vis -= delta
		var redraw := _grow_vis <= 0.0
		if redraw:
			_grow_vis = 3.0
		for i in _grow.keys():
			_grow[i] -= delta
			if _grow[i] <= 0.0:
				_grow.erase(i)
				_wood[i] = _share(i, Config.tree_wood)
				_part.erase(i)
				_set_visual(i)
			elif redraw:
				_set_visual(i)
	# Holz-Anzeigen ausblenden, wenn eine Weile nicht mehr gehackt wurde
	for i in _labels.keys():
		_labels[i][1] -= delta
		if _labels[i][1] <= 0.0:
			_labels[i][0].queue_free()
			_labels.erase(i)


## Hackt der Held, steht die Schrift über ihm: am Baum läge sie oft unter seinem Lebensbogen.
func _show_label(i: int, who: Node3D) -> void:
	var l: Label3D
	if _labels.has(i):
		l = _labels[i][0]
	else:
		l = Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.fixed_size = true
		l.pixel_size = 0.0008
		l.font_size = 30
		l.outline_size = 8
		l.modulate = Color(1, 0.85, 0.6, 0.9)
		add_child(l)
	if _wood[i] > 0:
		l.text = "%s: %d wood" % ["Felling" if standing(i) else ("Limbing" if step(i).z < 1.0 else "Cutting up"), _wood[i]]
	else:
		l.text = "Stump: %d wood" % (_wood[i] + STUMP_WOOD) if _wood[i] > -STUMP_WOOD else "pulled up"
	l.global_position = who.global_position + Vector3(0, 2.8, 0) if who == _player else _pos[i] + Vector3(0, 2.6, 0)
	_labels[i] = [l, LABEL_TIME]


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


const HIDDEN := Transform3D(Vector3(0.001, 0, 0), Vector3(0, 0.001, 0), Vector3(0, 0, 0.001), Vector3.ZERO)


## Baum (Fuß im Ursprung): voll, als Setzling wachsend – oder weg, wenn nur der Stumpf steht.
func _tree_transform(i: int) -> Transform3D:
	var s := _height[i] * SIZE
	if _wood[i] <= 0 and _grow.has(i):
		var k := clampf(1.0 - _grow[i] / maxf(Config.tree_regrow, 1.0), 0.0, 1.0)
		s *= lerpf(0.15, 0.9, k)
	elif _wood[i] <= 0:
		return HIDDEN
	return Transform3D(Basis(Vector3.UP, _yaw[i]).scaled(Vector3.ONE * s), _pos[i] + Vector3.UP * (_fall[i].hop if _fall.has(i) else 0.0))


## Stumpf (halb ausgerupft: kleiner); ausgerupft oder mit Setzling: weg.
func _stump_transform(i: int) -> Transform3D:
	if standing(i) or _grow.has(i) or _wood[i] <= -STUMP_WOOD:
		return HIDDEN
	var s := _height[i] * SIZE * (0.65 if _wood[i] < 0 else 1.0)
	return Transform3D(Basis(Vector3.UP, _yaw[i]).scaled(Vector3.ONE * s), _pos[i])


func _set_visual(i: int) -> void:
	if not _slot.has(i):
		return   # gerade nicht im Bild
	_shapes[i].set_deferred("disabled", not standing(i))   # Stamm, Stumpf, Setzling: man kommt durch (Max, 15.12.)
	var t := _tree_transform(i)
	_trees[i % KINDS].set_instance_transform(_slot[i].x, t)
	_trees[i % KINDS].set_instance_custom_data(_slot[i].x, _state(i))
	_stumps[i % KINDS].set_instance_transform(_slot[i].x, _stump_transform(i))
	_litter.set_instance_transform(_slot[i].y, t.translated_local(Vector3(0, 0.04, 0)).scaled_local(
			Vector3.ONE * Outline.RECTS[i % KINDS].z) if standing(i) else HIDDEN)
	_litter.set_instance_custom_data(_slot[i].y, Color(Outline.SPINE[i % KINDS][0].y * _height[i] * SIZE * 1.9 + 0.35, 0, 0))   # Ring um den Stamm


## Kippwinkel, Fallrichtung, dann stehend: Fallkerb, Fällschnitt – liegend: entastet, Stücke (shaders/impostor.gdshader).
func _state(i: int) -> Color:
	var st := step(i)
	var left: float = _shake.get(i, 0.0)
	var jolt := 0.016 * pow(left / SHAKE, 2.0) * sin((SHAKE - left) * 42.0)   # der Hieb fährt durch den Stamm
	if standing(i) or _wood[i] <= 0:
		return Color(jolt if standing(i) else 0.0, _dir.get(i, 0.0), st.x if standing(i) else 0.0, st.y if standing(i) else 0.0)
	if _fall.has(i):
		var f: Sturz = _fall[i]   # der Stamm ist noch ganz: z Biegung, w -1 … -9 Krone wieder dicht; er dreht sich vom Stumpf
		return Color(f.angle, _fall_dir(i) + (0.22 if i % 2 else -0.22) * (1.0 - smoothstep(0.1, 1.2, f.angle)), f.bend, -1.0 - 8.0 * f.full)
	return Color(_angle(i) + jolt * 0.5, _fall_dir(i), st.z, st.w)


## Er fällt schräg nach hinten links oder rechts (so bleibt er ganz im Bild): zu der Seite, von der man kommt. Liegt dort
## ein Gebäude, ein Fels oder die Mauer im Weg, dreht er sich zur nächsten freien Richtung (26.12., Max: man kam nicht
## mehr an den Stamm); ist nirgends Platz, dorthin, wo wenigstens der Anfang frei liegt.
func _fall_dir(i: int, from := Vector3.INF) -> float:
	if not _dir.has(i):
		var side := 1.0 if i % 2 == 0 else -1.0
		if from != Vector3.INF:
			side = 1.0 if (from - _pos[i]).dot(RIGHT) >= 0.0 else -1.0
		_dir[i] = _free_dir(i, side)
	return _dir[i]


func _free_dir(i: int, side: float) -> float:
	var jitter := (fmod(_yaw[i], 1.0) - 0.5) * 0.9
	var ways := [0.95 * PI + jitter, -0.45 * PI + jitter]
	if side < 0.0:
		ways.reverse()
	for part in [1.0, 0.6, 0.3]:
		for turn in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6]:
			for way in ways:
				if _clear(i, way + turn, part):
					return way + turn
	return ways[0]


## Ist der Boden frei, auf dem der Stamm (part = Anteil seiner Länge) liegen würde, samt Platz für den Holzfäller?
func _clear(i: int, dir: float, part: float) -> bool:
	var long: float = Outline.TOPS[i % KINDS] * _height[i] * SIZE * part
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 1.0, long)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	var turned := Basis(Vector3.UP, dir)
	q.transform = Transform3D(turned, _pos[i] + turned.z * (long / 2.0 + 0.5) + Vector3.UP)
	q.collision_mask = 1 | 16   # auch das Tor
	for hit in get_world_3d().direct_space_state.intersect_shape(q):
		if hit["collider"] is StaticBody3D and hit["collider"].get_parent() != self:   # Bäume stören nicht
			return false
	return true


func _fell(i: int) -> void:
	if _slot.has(i):
		var f := Sturz.new()
		f.creak = clampf(_long(i) * 0.08, 0.4, 1.0)
		_fall[i] = f
		var takes := f.creak + 3.15 / sqrt(_topple(i))   # s bis zum Aufschlag, so lange ächzt er (Aufnahme: 2,7 s)
		Sfx.play_at("creak", _pos[i], 0.0, 0.03, 2.7 / takes)


func _long(i: int) -> float:
	return Outline.TOPS[i % KINDS] * _height[i] * SIZE


## Wie schnell er kippt: große Bäume langsam, kleine schnell.
func _topple(i: int) -> float:
	return clampf(26.0 / _long(i), 1.8, 4.0)


## Zittern und Nachsacken der Bäume, dazu alle, die gerade fallen.
func _fall_step(delta: float) -> void:
	for i in _shake.keys():
		_shake[i] -= delta
		if _shake[i] <= 0.0:
			_shake.erase(i)
		_set_visual(i)
	for i in _tilt.keys():
		_tilt[i] = move_toward(_tilt[i], _rest(i), delta * 0.5)
		if _tilt[i] == _rest(i):
			_tilt.erase(i)
		_set_visual(i)
	for i in _fall.keys():
		for k in 2:   # halbe Schritte: die Biegung schwingt schnell
			_fall_one(i, _fall[i], delta * 0.5)
		var f: Sturz = _fall[i]
		if f.landed and absf(f.speed) + absf(f.whip) + f.hop < 0.02:
			_fall.erase(i)
		_set_visual(i)


## Erst reißen die letzten Fasern (ruckweises Neigen), dann kippt er wie ein Stab. Die Krone
## hängt im Fahrtwind zurück, peitscht beim Aufprall durch, der Fuß springt vom Stumpf, die Äste federn den Stamm ab.
func _fall_one(i: int, f: Sturz, delta: float) -> void:
	var pull := 0.0
	f.full = minf(f.full + delta / 0.4, 1.0)
	if f.creak > 0.0:
		f.creak -= delta
		f.snap -= delta
		if f.snap <= 0.0:
			f.snap = randf_range(0.2, 0.42)
			f.speed += randf_range(0.09, 0.15)
			f.whip -= 0.12
			_shed(i, f, 10)
			ImpactFx.chips(get_parent(), _pos[i] + Vector3.UP * Outline.CUT * _height[i] * SIZE)
			Sfx.play_at("chop", _pos[i], -7.0, 0.35)
		pull = -5.0 * f.speed
	elif not f.landed or f.angle < FALL_END:
		pull = _topple(i) * sin(f.angle)
		if not f.landed:
			f.drift -= delta
			if f.drift <= 0.0:
				f.drift = 0.12
				_shed(i, f, ceili(f.speed * 14.0))
	f.speed += pull * delta
	f.angle += f.speed * delta
	if f.angle >= FALL_END:
		f.angle = FALL_END
		if f.speed > 0.25:
			if not f.landed:
				_crash(i)
				f.landed = true
				f.hop_v = f.speed * 1.5
			f.whip += f.speed * 0.8
			f.speed *= -0.2
		else:
			f.speed = 0.0
	var lag := 0.0 if f.landed else 0.05 * pull + 0.07 * f.speed * f.speed
	f.whip += (-90.0 * (f.bend + lag) - 5.0 * f.whip) * delta
	f.bend = clampf(f.bend + f.whip * delta, -0.24, 0.1)
	if f.landed:
		f.hop_v -= 9.8 * delta
		f.hop += f.hop_v * delta
		if f.hop <= 0.0:
			f.hop = 0.0
			f.hop_v = -f.hop_v * 0.3 if f.hop_v < -0.8 else 0.0


## Nadeln rieseln aus der Krone, während er sich neigt.
func _shed(i: int, f: Sturz, n: int) -> void:
	var d := _fall_dir(i)
	var up := Vector3(sin(d) * sin(f.angle), cos(f.angle), cos(d) * sin(f.angle))
	ImpactFx.needles(get_parent(), _pos[i] + up * _long(i) * randf_range(0.45, 0.85), n)


func _crash(i: int) -> void:
	var a := _fall_dir(i)
	var dir := Vector3(sin(a), 0, cos(a))
	var long := _long(i)
	ImpactFx.timber(get_parent(), _pos[i], dir, long)
	Sfx.play_at("timber", _pos[i], 0.0, 0.1)
	for j in _slot:   # der Boden bebt: die Nachbarn zittern mit
		if standing(j) and _pos[j].distance_to(_pos[i] + dir * long * 0.5) < long * 0.6:
			_shake[j] = SHAKE
	if _player:
		var near := Geometry3D.get_closest_point_to_segment(_player.global_position, _pos[i], _pos[i] + dir * long)
		get_tree().call_group("camera", "impact", clampf(long / 14.0, 0.35, 0.9) * smoothstep(18.0, 3.0, near.distance_to(_player.global_position)))


## Beim nächsten Bild neu auswählen, welche Bäume zu sehen sind (Rand der Welt, unmaking.gd).
func refresh() -> void:
	_focus = Vector3.INF


## Die Bäume rund um _focus den Plätzen der MultiMeshes und den Kollisionsformen zuteilen.
func _refresh_view() -> void:
	var n := PackedInt32Array()
	n.resize(KINDS + 1)
	var old := _shapes
	_slot = {}
	_shapes = {}
	var mid := _focus + Vector3(7, 0, 7)   # zur Kamera hin weiter: hohe Kronen ragen von unten ins Bild
	var lo := _cell(mid - Vector3(_r + 5.0, 0, _r + 5.0))
	var hi := _cell(mid + Vector3(_r + 5.0, 0, _r + 5.0))
	for cx in range(lo.x, hi.x + 1):
		for cz in range(lo.y, hi.y + 1):
			for i in _grid.get(Vector2i(cx, cz), []):
				if Unmaking.lost_at(_pos[i]) > 6.0 or Dungeons.clearing(_pos[i]):
					continue
				_slot[i] = Vector2i(n[i % KINDS], n[KINDS])
				n[i % KINDS] += 1
				n[KINDS] += 1
				if old.has(i):
					_shapes[i] = old[i]
					old.erase(i)
	for i in old:
		old[i].set_deferred("disabled", true)
		_pool.append(old[i])
	for v in KINDS + 1:
		for mm: MultiMesh in [_trees[v], _stumps[v]] if v < KINDS else [_litter]:
			if mm.instance_count < n[v]:
				mm.instance_count = n[v] + 32
			mm.visible_instance_count = n[v]
	for i in _slot:
		if not _shapes.has(i):
			_shapes[i] = _shape_at(i)
		_set_visual(i)


## Alle Bäume einer Art und alle ihre Stümpfe je in einem Rutsch zeichnen (spart viel Leistung im Browser).
func _build_multimesh() -> void:
	for v in KINDS:
		for stump in [false, true]:
			var m := ShaderMaterial.new()
			m.shader = preload("res://shaders/impostor.gdshader")
			m.set_shader_parameter("col_tex", TEX[v][0])
			m.set_shader_parameter("nrm_tex", TEX[v][1])
			m.set_shader_parameter("dep_tex", TEX[v][2])
			m.set_shader_parameter("stump", stump)
			m.set_shader_parameter("rect", Outline.RECTS[v])
			m.set_shader_parameter("cut", Outline.CUT)
			m.set_shader_parameter("top", Outline.TOPS[v])
			m.set_shader_parameter("pieces", float(PIECES))
			m.set_shader_parameter("spine", PackedVector2Array(Outline.SPINE[v]))
			m.set_shader_parameter("strips", PackedFloat32Array(Outline.STRIPS[v]))
			m.set_shader_parameter("clear_r", CLEAR)
			_mats.append(m)
			(_stumps if stump else _trees).append(_multimesh(_outline_mesh(v, stump), m))
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE   # _set_visual: so breit wie die Krone
	var lm := ShaderMaterial.new()
	lm.shader = preload("res://shaders/nadelteppich.gdshader")
	lm.set_shader_parameter("noise_tex", preload("res://shaders/smoke_noise.png"))
	lm.render_priority = Material.RENDER_PRIORITY_MIN + 2   # auf die fertige Asche
	_litter = _multimesh(pm, lm)


## Flacher Umriss einer Art aus waagerechten Streifen (nur UV zählt, der Shader stellt ihn zur Kamera).
## Der Stumpf nimmt aus jeder Zelle nur das Stück bis zum Schnitt.
func _outline_mesh(v: int, stump: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rect: Vector4 = Outline.RECTS[v]
	var bands: Array = [Vector2(0, 1)] if stump else Outline.BANDS[v]
	for b in bands.size():
		if bands[b].x >= bands[b].y:
			continue
		var y0 := 0.5 + (rect.y - Outline.CUT * 0.8165 - 0.4) / rect.w if stump else float(b) / bands.size()
		var y1 := float(b + 1) / bands.size()
		for uv in [Vector2(bands[b].x, y0), Vector2(bands[b].y, y0), Vector2(bands[b].x, y1),
				Vector2(bands[b].x, y1), Vector2(bands[b].y, y0), Vector2(bands[b].y, y1)]:
			st.set_uv(uv)
			st.add_vertex(Vector3(uv.x, uv.y, 0))
	var m := st.commit()
	m.custom_aabb = AABB(Vector3(-16, -1, -16), Vector3(32, 18, 32))   # auch umgekippt
	return m


func _multimesh(mesh: Mesh, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mm


func _shape_at(i: int) -> CollisionShape3D:
	var p := _pos[i]
	var thick := clampf(_cut(i).y, 0.3, 0.9)
	if not _pool.is_empty():
		var old: CollisionShape3D = _pool.pop_back()
		old.get_parent().position = p
		old.shape.radius = thick
		return old
	var body := StaticBody3D.new()
	body.position = p
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = thick
	cs.height = 2.0
	shape.shape = cs
	shape.position.y = 1.0
	body.add_child(shape)
	add_child(body)
	return shape


# --- Speicherstand -----------------------------------------------------------------

## Nur gefällte oder angehackte Bäume; dazu die Baumplätze der Förstereien (alle).
func save_data() -> Dictionary:
	var cut := {}
	for i in _wood.size():
		if _wood[i] != _share(i, Config.tree_wood):
			cut[str(i)] = _wood[i]
	var g := {}
	for i in _grow:
		g[str(i)] = _grow[i]
	var extra := []
	for i in range(_base, _pos.size()):
		extra.append([_pos[i].x, _pos[i].z, _height[i], _yaw[i]])
	var dirs := {}
	for i in _dir:
		if _wood[i] < _share(i, Config.tree_wood) or _part.has(i):
			dirs[str(i)] = snappedf(_dir[i], 0.001)
	return {"cut": cut, "grow": g, "extra": extra, "base": _base, "dir": dirs, "part": _part}


## same = false: Stand von vor der großen Karte – nur die Baumplätze der Förstereien bleiben (voll gewachsen).
func load_data(d: Dictionary, same: bool) -> void:
	for e in d.get("extra", []):
		var i := _add_tree(Vector3(float(e[0]), 0, float(e[1])), float(e[2]), float(e[3]))
		_wood[i] = _share(i, Config.tree_wood)
	var old := int(d.get("base", 0))
	var thick := old == _now.size()   # Stand von vor dem Auslichten
	_moved = old != _base and not thick
	var at := func(k: String) -> int:
		if thick and int(k) < old:
			return _now[int(k)]
		return int(k) + (_base - old if int(k) >= old else 0)   # 27.12.: am Ende kamen die Bäume im Dorf dazu
	if same and old > 0:
		var cut: Dictionary = d.get("cut", {})
		for k in cut:
			if at.call(k) >= 0:
				_wood[at.call(k)] = mini(int(cut[k]), _share(at.call(k), Config.tree_wood))
		for part in [["dir", _dir], ["part", _part], ["grow", _grow]]:
			var from: Dictionary = d.get(part[0], {})
			for k in from:
				if at.call(k) >= 0:
					part[1][at.call(k)] = float(from[k])
		for i in _wood.size():
			if _wood[i] > 0 and not standing(i):
				_fall_dir(i)   # ältere Stände kennen die Richtung nicht
	_refresh_view()
