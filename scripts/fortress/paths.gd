## Wege (17. Chat, Wunsch Max) – zwei Raster aus 2 × 2-m-Feldern, eins im Dorf, eins vor der Mauer (23. Chat).
## - 34. Chat (Max: „sollen sich langsam entwickeln, wenn sie genutzt werden“): wo Bewohner oft laufen, nutzt
##   sich der Boden ab – erst ein Trampelpfad (bis +5 %), bei viel Betrieb Kies (+10 %). Ungenutzt verblasst beides
##   wieder. 39. Chat (Max): auch vor der Mauer, Wege malen im Baumenü ist gestrichen.
## - Dorf: Über Waben mit Gebäude kostet die Wegsuche mehr (Config.hex_cross_cost) – so laufen die Bewohner
##   lieber über freie Waben, und dort entstehen die Wege.
## - Wegsuche: Bewohner suchen sich beim Losgehen einen Weg über das Raster (A*): Wege nehmen sie, wenn es sich
##   lohnt, um Häuser gehen sie herum. Ergebnisse werden gemerkt (gleiche Gänge kosten nichts mehr) und je Bild
##   höchstens Config.path_budget Suchen – fürs Handy.
extends Node3D

const SHADER := preload("res://shaders/paths.gdshader")
const REFRESH := 2.0               # s – Abnutzung, Sperrflächen und Bild so oft nachziehen
const CACHE_MAX := 700
const DX := [1, -1, 0, 0, 1, 1, -1, -1]
const DZ := [0, 0, 1, -1, 1, -1, 1, -1]

var fort: Node3D
var origin := Vector2.ZERO         # Ecke des Rasters (x, z) im Lager
var cell := 2.0
var w := 0
var h := 0
var road := PackedByteArray()      # 1 = Kies (ergibt sich aus der Abnutzung)
var wear := PackedFloat32Array()   # Abnutzung 0 … Config.trample_max (Trampelpfad, ab Config.gravel_wear Kies)
var cost := PackedFloat32Array()   # Kosten je Meter für die Wegsuche (= slow × pen)
var pen := PackedFloat32Array()    # Dorf: Aufschlag im Inneren von Waben mit Gebäude (Wege auf den Kanten)
var hex_dirty := true              # Dorf: belegte Waben haben sich geändert (pen neu)
var covered := PackedByteArray()   # 1 = Gebäude/Feld – hier entsteht kein Weg
var solid := PackedByteArray()     # 1 = festes Haus – die Wegsuche geht außen herum
var slow := PackedFloat32Array()   # 1 / Tempo-Faktor (Wege)
var street := PackedByteArray()    # 60. Chat: 1 = feste Dorfstraße (Construction.STREETS) – immer Kies, solange nichts darauf steht
var road_count := 0
var outside := false               # 23. Chat: zweites Raster vor der Mauer – Wegsuche nur um Türme (30. Chat)

var _img: Image
var _tex: ImageTexture
var _mat: ShaderMaterial
static var _shine: Shader          # beim Setzen: durchsichtig über der Dunkelheit
var _dirty := true
var _refresh_t := 0.0
var _cache := {}
var _budget_frame := -1
var _budget_used := 0
# Wegsuche: wiederverwendete Felder (kein Neuanlegen je Suche)
var _g := PackedFloat32Array()
var _parent := PackedInt32Array()
var _stamp := PackedInt32Array()
var _closed := PackedInt32Array()
var _run := 0
var _heap_f := PackedFloat32Array()
var _heap_i := PackedInt32Array()
var busy := false                  # letzte Anfrage abgewiesen (Budget dieses Bilds verbraucht)
var searches := 0                  # Zähler für Tests
var search_usec := 0


func setup(f: Node3D, out := false) -> void:
	fort = f
	cell = Construction.GRID
	outside = out
	var mn: Vector2 = Construction.OUTPOST_MIN if out else Construction.BUILD_MIN
	var mx: Vector2 = Construction.OUTPOST_MAX if out else Construction.BUILD_MAX
	origin = mn
	w = int(roundf((mx.x - mn.x) / cell))
	h = int(roundf((mx.y - mn.y) / cell))
	var n := w * h
	road.resize(n)
	road.fill(0)
	cost.resize(n)
	cost.fill(1.0)
	pen.resize(n)
	pen.fill(1.0)
	wear.resize(n)
	wear.fill(0.0)
	covered.resize(n)
	covered.fill(0)
	solid.resize(n)
	solid.fill(0)
	slow.resize(n)
	slow.fill(1.0)
	_g.resize(n)
	_parent.resize(n)
	_stamp.resize(n)
	_stamp.fill(0)
	_closed.resize(n)
	_closed.fill(0)
	street.resize(n)
	street.fill(0)
	if not out:
		for i in n:
			var c := center_of(i)
			if Construction.street_dist(c.x, c.z) < 1.5:
				street[i] = 1
	_img = Image.create(w, h, false, Image.FORMAT_RGBA8)
	_img.fill(Color(0, 0, 0, 0))
	_tex = ImageTexture.create_from_image(_img)
	_make_mesh()


func _make_mesh() -> void:
	var mat := ShaderMaterial.new()
	_mat = mat
	mat.shader = SHADER
	add_to_group("ways")   # ash_map.gd: auf Wegen liegt keine Asche
	mat.set_shader_parameter("map", _tex)
	mat.set_shader_parameter("dirt_tex", preload("res://assets/look/pfad.png"))       # 39. Chat: Max' Bilder
	mat.set_shader_parameter("stone_tex", preload("res://assets/look/steinweg.png"))
	mat.set_shader_parameter("noise_tex", preload("res://shaders/smoke_noise.png"))
	mat.set_shader_parameter("origin", origin)
	mat.set_shader_parameter("extent", Vector2(w, h) * cell)
	MeshMerge.tiled_plane(self, Vector2(w, h) * cell, Vector3(origin.x + w * cell / 2.0, 0.018, origin.y + h * cell / 2.0), mat)


## Beim Bauen (Baumenü: Setzen) Wege hervorheben – über der Dunkelheit, damit man sie sieht. 60. Chat: dazu das
## Viertel der Gebäudeart hell markieren (Construction.DISTRICTS, [] = keins).
func set_highlight(on: bool, district := []) -> void:
	if on and _shine == null:
		_shine = Shader.new()
		_shine.code = "#define HIGHLIGHT\n" + _mat.shader.code   # nicht SHADER.code: das friert Godot beim Übersetzen ein, V2 fehlt dann
	_mat.shader = _shine if on else SHADER
	_mat.render_priority = 1 if on else 0
	_mat.set_shader_parameter("highlight", 1.0 if on else 0.0)
	var r: Array = district[1] if on and not district.is_empty() else [0, 0, 0, 0]
	_mat.set_shader_parameter("zone", Vector4(r[0], r[1], r[2], r[3]))


# --- Raster ------------------------------------------------------------------------

## Rasterfeld unter einer Stelle (Lager-Koordinaten), -1 = außerhalb.
func idx_at(p: Vector3) -> int:
	var x := int(floorf((p.x - origin.x) / cell))
	var z := int(floorf((p.z - origin.y) / cell))
	if x < 0 or z < 0 or x >= w or z >= h:
		return -1
	return z * w + x


func center_of(i: int) -> Vector3:
	return Vector3(origin.x + (i % w + 0.5) * cell, 0, origin.y + (i / w + 0.5) * cell)


## Tempo-Faktor an dieser Stelle (für jeden Schritt eines Bewohners – billig).
func speed_at(p: Vector3) -> float:
	var i := idx_at(p - global_position)
	if i < 0:
		return 1.0
	return 1.0 / slow[i]


func _slow_of(i: int) -> float:
	if road[i] > 0:
		return 1.0 / (1.0 + Config.road_speed_gravel)
	return 1.0 / (1.0 + Config.trample_speed * trample_level(wear[i]))


## Ein Bewohner ist dist Meter gelaufen: das Feld nutzt sich ab.
func walked(p: Vector3, dist: float) -> void:
	var i := idx_at(p - global_position)
	if i < 0 or covered[i] == 1:
		return
	wear[i] = minf(Config.trample_max, wear[i] + dist * Config.trample_gain)


## Wie deutlich der Trampelpfad ist (0 … 1).
static func trample_level(v: float) -> float:
	return clampf((v - 0.2) / 0.6, 0.0, 1.0)


# --- Nachziehen ------------------------------------------------------------------------

func _process(delta: float) -> void:
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = REFRESH
		refresh(REFRESH)
	if _dirty:
		_dirty = false
		_paint()


## Sperrflächen und feste Häuser neu; Wege verblassen, ausgetretene werden zu Kies (und zurück).
func refresh(dt: float) -> void:
	if fort == null:
		return
	var n := w * h
	var cov := PackedByteArray()
	cov.resize(n)
	cov.fill(0)
	var sol := PackedByteArray()
	sol.resize(n)
	sol.fill(0)
	if outside:
		# 23. Chat: draußen – nur die Gebäude vor der Mauer sperren
		for b in fort.buildings:
			if BuildingData.is_outwork(b.kind):
				_mark(cov, b.rect(), 0.3)
		for a in fort.construction._solid:
			_mark_centers(sol, a)   # 30. Chat: Türme – die Wegsuche geht außen herum
	else:
		for a in fort.construction.blocked_areas():
			_mark(cov, a, 0.3)
		for a in fort.construction._solid:
			_mark_centers(sol, a)
		if hex_dirty:
			_hex_pen()
	if sol != solid:
		solid = sol
		_cache.clear()
	covered = cov
	var fade := Config.trample_fade * dt
	var flip := false
	for i in n:
		var v := wear[i]
		if v <= 0.0 and road[i] == 0 and street[i] == 0:
			continue
		v = 0.0 if covered[i] == 1 else Config.trample_max if street[i] == 1 else maxf(0.0, v - fade)
		wear[i] = v
		var g := 1 if v >= Config.gravel_wear or (road[i] > 0 and v >= Config.gravel_wear * 0.7) else 0
		if g != road[i]:
			road[i] = g
			flip = true
		slow[i] = _slow_of(i)
		cost[i] = slow[i] * pen[i]
	road_count = road.count(1)
	if flip:
		_cache.clear()           # Kies kam dazu oder verschwand: Wege neu suchen
	_dirty = true


## Dorf (55. Chat): über Waben, die ein Gebäude belegt, wird die Wegsuche teurer – so nehmen die Bewohner die
## freien Waben, und dort entstehen die Wege.
func _hex_pen() -> void:
	hex_dirty = false
	for i in w * h:
		pen[i] = Config.hex_cross_cost if fort.construction.hex_owner(Hex.center(center_of(i))) != null else 1.0
		cost[i] = slow[i] * pen[i]
	_cache.clear()


func _mark(arr: PackedByteArray, r: Array, m: float) -> void:
	var x0 := maxi(0, int(floorf((r[0] - origin.x + m) / cell)))
	var x1 := mini(w - 1, int(floorf((r[2] - origin.x - m) / cell)))
	var z0 := maxi(0, int(floorf((r[1] - origin.y + m) / cell)))
	var z1 := mini(h - 1, int(floorf((r[3] - origin.y - m) / cell)))
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			arr[z * w + x] = 1


## Felder, deren Mitte im Rechteck liegt.
func _mark_centers(arr: PackedByteArray, r: Array) -> void:
	var x0 := maxi(0, int(ceilf((r[0] - origin.x) / cell - 0.5)))
	var x1 := mini(w - 1, int(floorf((r[2] - origin.x) / cell - 0.5)))
	var z0 := maxi(0, int(ceilf((r[1] - origin.y) / cell - 0.5)))
	var z1 := mini(h - 1, int(floorf((r[3] - origin.y) / cell - 0.5)))
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			arr[z * w + x] = 1


func _paint() -> void:
	var data := PackedByteArray()
	data.resize(w * h * 4)
	for i in w * h:
		var o := i * 4
		data[o] = 255 if road[i] > 0 else 0
		data[o + 1] = 0 if road[i] > 0 else int(trample_level(wear[i]) * 255.0)
		data[o + 2] = 0
		data[o + 3] = 255
	_img.set_data(w, h, false, Image.FORMAT_RGBA8, data)
	_tex.update(_img)


# --- Wegsuche ----------------------------------------------------------------------------

## Zwischenpunkte für einen Gang von a nach b (ohne b selbst). Leer = geradeaus gehen.
func route(a: Vector3, b: Vector3) -> PackedVector3Array:
	var none := PackedVector3Array()
	busy = false
	if not Config.path_search or fort == null or (outside and solid.find(1) < 0):
		return none                  # draußen nur, wenn dort etwas im Weg steht (Türme)
	var o := global_position
	var la := a - o
	var lb := b - o
	if Vector2(la.x - lb.x, la.z - lb.z).length() < Config.path_min_dist:
		return none
	var s := idx_at(_clamp_in(la))
	var t := idx_at(_clamp_in(lb))
	if s < 0 or t < 0 or s == t:
		return none
	if road_count == 0 and _line_free(center_of(s), center_of(t), s, t):
		return none                  # keine Wege und frei: geradeaus (häufigster Fall, kostet fast nichts)
	var key := s * 65536 + t
	var cells: PackedInt32Array
	if _cache.has(key):
		cells = _cache[key]
	else:
		var f := Engine.get_process_frames()
		if f != _budget_frame:
			_budget_frame = f
			_budget_used = 0
		if _budget_used >= Config.path_budget:
			busy = true
			return none              # im nächsten Bild noch einmal
		_budget_used += 1
		var t0 := Time.get_ticks_usec()
		cells = _smooth(_astar(s, t), s, t)
		search_usec += Time.get_ticks_usec() - t0
		searches += 1
		if _cache.size() >= CACHE_MAX:
			_cache.clear()
		_cache[key] = cells
	var out := PackedVector3Array()
	for c in cells:
		out.append(center_of(c) + o)
	return out


## Punkte knapp außerhalb (Tor-Vorplatz, z = -10,5) zählen zum Rand des Rasters.
func _clamp_in(p: Vector3) -> Vector3:
	var mx := origin + Vector2(w, h) * cell
	if p.x < origin.x - 3.0 or p.x > mx.x + 3.0 or p.z < origin.y - 3.0 or p.z > mx.y + 3.0:
		return Vector3(-99999, 0, -99999)
	return Vector3(clampf(p.x, origin.x + 0.1, mx.x - 0.1), 0, clampf(p.z, origin.y + 0.1, mx.y - 0.1))


func _heap_push(f: float, i: int) -> void:
	_heap_f.append(f)
	_heap_i.append(i)
	var k := _heap_f.size() - 1
	while k > 0:
		var p := (k - 1) >> 1
		if _heap_f[p] <= f:
			break
		_heap_f[k] = _heap_f[p]
		_heap_i[k] = _heap_i[p]
		k = p
	_heap_f[k] = f
	_heap_i[k] = i


func _heap_pop() -> int:
	var top := _heap_i[0]
	var last := _heap_f.size() - 1
	var lf := _heap_f[last]
	var li := _heap_i[last]
	_heap_f.resize(last)
	_heap_i.resize(last)
	if last == 0:
		return top
	var k := 0
	while true:
		var c := k * 2 + 1
		if c >= last:
			break
		if c + 1 < last and _heap_f[c + 1] < _heap_f[c]:
			c += 1
		if _heap_f[c] >= lf:
			break
		_heap_f[k] = _heap_f[c]
		_heap_i[k] = _heap_i[c]
		k = c
	_heap_f[k] = lf
	_heap_i[k] = li
	return top


## A* über die Rasterfelder (8 Richtungen, keine Ecken an Häusern abschneiden). Ergebnis: Felder von s bis t.
func _astar(s: int, t: int) -> PackedInt32Array:
	_run += 1
	var run := _run
	_heap_f.resize(0)
	_heap_i.resize(0)
	var tx := t % w
	var tz := t / w
	var hk := 1.0 / (1.0 + Config.road_speed_gravel)   # günstigste Kosten je Meter (Schätzung bleibt zulässig)
	_stamp[s] = run
	_g[s] = 0.0
	_parent[s] = -1
	_heap_push(0.0, s)
	var found := false
	while not _heap_f.is_empty():
		var c := _heap_pop()
		if _closed[c] == run:
			continue
		_closed[c] = run
		if c == t:
			found = true
			break
		var cx := c % w
		var cz := c / w
		var gc := _g[c]
		for d in 8:
			var dx: int = DX[d]
			var dz: int = DZ[d]
			var nx := cx + dx
			var nz := cz + dz
			if nx < 0 or nz < 0 or nx >= w or nz >= h:
				continue
			var ni := nz * w + nx
			if _closed[ni] == run:
				continue
			if solid[ni] == 1 and ni != t:
				continue
			var step := 1.0
			if d >= 4:
				if solid[cz * w + nx] == 1 or solid[nz * w + cx] == 1:
					continue         # nicht um die Hausecke schneiden
				step = 1.41421
			var ng := gc + step * cell * (cost[c] + cost[ni]) * 0.5
			if _stamp[ni] != run or ng < _g[ni]:
				_stamp[ni] = run
				_g[ni] = ng
				_parent[ni] = c
				var ex := absi(nx - tx)
				var ez := absi(nz - tz)
				var hd := (maxi(ex, ez) + 0.41421 * mini(ex, ez)) * cell * hk
				_heap_push(ng + hd, ni)
	var out := PackedInt32Array()
	if not found:
		return out
	var c2 := t
	while c2 != -1:
		out.append(c2)
		c2 = _parent[c2]
	out.reverse()
	return out


## Geraden ziehen, wo es nichts kostet: von einem Punkt so weit wie möglich geradeaus, solange die Gerade frei ist
## und nicht teurer als der gefundene Weg (sonst würde er den Weg wieder verlassen). Ohne Start und Ziel.
func _smooth(path: PackedInt32Array, s: int, t: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if path.size() < 3:
		return out
	var acc := PackedFloat32Array()
	acc.resize(path.size())
	acc[0] = 0.0
	for k in range(1, path.size()):
		acc[k] = acc[k - 1] + _seg_cost(path[k - 1], path[k])
	var a := 0
	while a < path.size() - 1:
		var best := a + 1
		for k in range(a + 2, path.size()):
			var lc := _line_cost(center_of(path[a]), center_of(path[k]), s, t)
			if lc < 0.0 or lc > acc[k] - acc[a] + 0.05:
				if k - best > 3:
					break            # weit genug gesucht
				continue
			best = k
		a = best
		if a < path.size() - 1:
			out.append(path[a])
	return out


func _seg_cost(i: int, j: int) -> float:
	return center_of(i).distance_to(center_of(j)) * (cost[i] + cost[j]) * 0.5


## Kosten einer Geraden (Schritte von ¼ Feld), -1 = geht durch ein Haus.
func _line_cost(p: Vector3, q: Vector3, s: int, t: int) -> float:
	var len := Vector2(q.x - p.x, q.z - p.z).length()
	var n := maxi(1, int(ceilf(len / (cell * 0.25))))
	var stp := len / n
	var sum := 0.0
	for k in n:
		var m := p.lerp(q, (k + 0.5) / n)
		var i := idx_at(m)
		if i < 0:
			return -1.0
		if solid[i] == 1 and i != s and i != t:
			return -1.0
		sum += cost[i] * stp
	return sum


func _line_free(p: Vector3, q: Vector3, s: int, t: int) -> bool:
	return _line_cost(p, q, s, t) >= 0.0


# --- Speichern ----------------------------------------------------------------------------

func save_data() -> Dictionary:
	var tr := []                     # nur die Abnutzung (Kies ergibt sich daraus)
	for i in w * h:
		if wear[i] > 0.02:
			tr.append(i)
			tr.append(int(wear[i] * 100.0))
	return {"w": w, "x0": origin.x, "z0": origin.y, "wear": tr}


## 49. Chat: das Raster kann größer geworden sein (Dorf vergrößert) – Felder über ihre Lage umrechnen.
## Ältere Stände ohne x0/z0 hatten die Ecke (-46, -10) bzw. draußen die heutige.
func load_data(d: Dictionary) -> void:
	var ow := int(d.get("w", 0))
	if ow <= 0:
		return
	var dx := int(roundf((float(d.get("x0", -46.0 if not outside else origin.x)) - origin.x) / cell))
	var dz := int(roundf((float(d.get("z0", origin.y)) - origin.y) / cell))
	var tr: Array = d.get("wear", [])
	for k in range(0, tr.size() - 1, 2):
		var x := int(tr[k]) % ow + dx
		var z := int(tr[k]) / ow + dz
		if x >= 0 and x < w and z >= 0 and z < h:
			wear[z * w + x] = clampf(float(tr[k + 1]) / 100.0, 0.0, Config.trample_max)
	refresh(0.0)
	_dirty = true
