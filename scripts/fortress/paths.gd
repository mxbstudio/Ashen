## Wege (17. Chat, Wunsch Max) – zwei Raster aus 2 × 2-m-Feldern, eins im Dorf, eins vor der Mauer (23. Chat).
## - 34. Chat (Max: „sollen sich langsam entwickeln, wenn sie genutzt werden“): wo Bewohner oft laufen, nutzt
##   sich der Boden ab – erst ein Trampelpfad (bis +5 %), bei viel Betrieb Kies (+10 %). Ungenutzt verblasst beides
##   wieder. 39. Chat (Max): auch vor der Mauer, Wege malen im Baumenü ist gestrichen.
## - 27.12.: die festen Dorfwege (Lanes.STREETS) und Gassen von 1,6 m – deshalb sucht die Wegsuche auf 1-m-Feldern.
## - Wegsuche: Bewohner suchen sich beim Losgehen einen Weg über das Raster (A*): Wege nehmen sie, wenn es sich
##   lohnt, um Häuser gehen sie herum. Ergebnisse werden gemerkt (gleiche Gänge kosten nichts mehr) und je Bild
##   höchstens Config.path_budget Suchen – fürs Handy.
extends Node3D

const SHADER := preload("res://shaders/paths.gdshader")
const REFRESH := 2.0               # s – Abnutzung, Sperrflächen und Bild so oft nachziehen
const CACHE_MAX := 700

var fort: Node3D
var origin := Vector2.ZERO         # Ecke des Rasters (x, z) im Lager
var cell := 2.0
var w := 0
var h := 0
var road := PackedByteArray()      # 1 = Kies (ergibt sich aus der Abnutzung)
var wear := PackedFloat32Array()   # Abnutzung 0 … Config.trample_max (Trampelpfad, ab Config.gravel_wear Kies)
var pen := PackedFloat32Array()    # Dorf: Aufschlag im Inneren von Waben mit Gebäude (Wege auf den Kanten)
var hex_dirty := true              # Dorf: belegte Waben haben sich geändert (pen neu)
var covered := PackedByteArray()   # 1 = Gebäude/Feld – hier entsteht kein Weg
var slow := PackedFloat32Array()   # 1 / Tempo-Faktor (Wege)
var street := PackedByteArray()    # 1 = Dorfweg (Lanes.STREETS) – immer so schnell wie Kies, gemalt in ash_map.gd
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
var _nav := AStarGrid2D.new()      # Wegsuche: 1-m-Felder, damit sie durch die Gassen passt (27.12.)
var _solid := []                   # die festen Häuser, die darin gesperrt sind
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
	pen.resize(n)
	pen.fill(1.0)
	wear.resize(n)
	wear.fill(0.0)
	covered.resize(n)
	covered.fill(0)
	slow.resize(n)
	slow.fill(1.0)
	_nav.region = Rect2i(0, 0, int(w * cell), int(h * cell))
	_nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_nav.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_nav.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_nav.update()
	_nav.fill_weight_scale_region(_nav.region, 1.0 + Config.road_speed_gravel)
	street.resize(n)
	street.fill(0)
	if not out:
		for i in n:
			var c := center_of(i)
			if Lanes.dist(c.x, c.z) < 1.2:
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
		_shine.code = "#define HIGHLIGHT\n" + SHADER.code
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
	if outside:
		# 23. Chat: draußen – nur die Gebäude vor der Mauer sperren
		for b in fort.buildings:
			if BuildingData.is_outwork(b.kind):
				_mark(cov, b.rect())
	else:
		for a in fort.construction.blocked_areas():
			_mark(cov, a)
		if hex_dirty:
			_hex_pen()
	if fort.construction._solid != _solid:   # die Wegsuche geht außen herum (30. Chat: draußen um die Türme)
		_solid = fort.construction._solid.duplicate()
		_nav.fill_solid_region(_nav.region, false)
		for a in _solid:
			var lo := Vector2i(ceili(a[0] - origin.x - 0.5), ceili(a[1] - origin.y - 0.5))
			var hi := Vector2i(floori(a[2] - origin.x - 0.5), floori(a[3] - origin.y - 0.5))
			_nav.fill_solid_region(Rect2i(lo, hi - lo + Vector2i.ONE).intersection(_nav.region))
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
		var s := _slow_of(i)
		if absf(s - slow[i]) > 0.002:
			slow[i] = s
			_weigh(i)
	road_count = road.count(1)
	if flip:
		_cache.clear()           # Kies kam dazu oder verschwand: Wege neu suchen
	_dirty = true


## Dorf (55. Chat): über den Hof von Farm, Stall und Wohnhäusern wird die Wegsuche teurer – so laufen die Bewohner außen herum.
## Zwischen den schmalen Häusern führen die Gassen durch.
func _hex_pen() -> void:
	hex_dirty = false
	for i in w * h:
		var o: Node3D = fort.construction.hex_owner(Hex.center(center_of(i)))
		pen[i] = Config.hex_cross_cost if o != null and (o.kind == "house" or not BuildingData.is_slim(o.kind)) else 1.0
		_weigh(i)
	_cache.clear()


## Kosten je Meter der Wegsuche auf diesem Feld (nie unter 1, sonst schätzt sie zu hoch).
func _weigh(i: int) -> void:
	var n := int(cell)
	_nav.fill_weight_scale_region(Rect2i(i % w * n, i / w * n, n, n), slow[i] * pen[i] * (1.0 + Config.road_speed_gravel))


## Felder, deren Mitte im Rechteck liegt.
func _mark(arr: PackedByteArray, r: Array) -> void:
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
		data[o + 3] = 255
		if street[i] == 1:
			continue                     # die Dorfwege malt ash_map.gd
		data[o] = 255 if road[i] > 0 else 0
		data[o + 1] = 0 if road[i] > 0 else int(trample_level(wear[i]) * 255.0)
	_img.set_data(w, h, false, Image.FORMAT_RGBA8, data)
	_tex.update(_img)


# --- Wegsuche ----------------------------------------------------------------------------

## Zwischenpunkte für einen Gang von a nach b (ohne b selbst). Leer = geradeaus gehen.
func route(a: Vector3, b: Vector3) -> PackedVector3Array:
	var none := PackedVector3Array()
	busy = false
	if not Config.path_search or fort == null or (outside and _solid.is_empty()):
		return none                  # draußen nur, wenn dort etwas im Weg steht (Türme)
	var o := global_position
	var la := a - o
	var lb := b - o
	if Vector2(la.x - lb.x, la.z - lb.z).length() < Config.path_min_dist:
		return none
	la = _clamp_in(la)
	lb = _clamp_in(lb)
	if idx_at(la) < 0 or idx_at(lb) < 0:
		return none
	var s := _free_cell(la)
	var t := _free_cell(lb)
	if road_count == 0 and _line_cost(_spot(s), _spot(t)) >= 0.0:
		return none                  # keine Wege und frei: geradeaus (häufigster Fall, kostet fast nichts)
	var key := [s, t]
	if not _cache.has(key):
		var f := Engine.get_process_frames()
		if f != _budget_frame:
			_budget_frame = f
			_budget_used = 0
		if _budget_used >= Config.path_budget:
			busy = true
			return none              # im nächsten Bild noch einmal
		_budget_used += 1
		var t0 := Time.get_ticks_usec()
		var cells := _nav.get_id_path(s, t)
		if _cache.size() >= CACHE_MAX:
			_cache.clear()
		_cache[key] = _smooth(cells) if cells.size() > 2 else none
		search_usec += Time.get_ticks_usec() - t0
		searches += 1
	var out: PackedVector3Array = _cache[key].duplicate()
	for i in out.size():
		out[i] += o
	return out


## Punkte knapp außerhalb (Tor-Vorplatz, z = -10,5) zählen zum Rand des Rasters.
func _clamp_in(p: Vector3) -> Vector3:
	var mx := origin + Vector2(w, h) * cell
	if p.x < origin.x - 3.0 or p.x > mx.x + 3.0 or p.z < origin.y - 3.0 or p.z > mx.y + 3.0:
		return Vector3(-99999, 0, -99999)
	return Vector3(clampf(p.x, origin.x + 0.1, mx.x - 0.1), 0, clampf(p.z, origin.y + 0.1, mx.y - 0.1))


## Nächstes freies Feld der Wegsuche zu dieser Stelle (Start oder Ziel in einem Haus: davor).
func _free_cell(p: Vector3) -> Vector2i:
	var c := Vector2i(floori(p.x - origin.x), floori(p.z - origin.y))
	var best := c
	var best_d := INF
	for x in range(-3, 4):
		for z in range(-3, 4):
			var q := c + Vector2i(x, z)
			var d := _spot(q).distance_squared_to(p)
			if d < best_d and _nav.is_in_boundsv(q) and not _nav.is_point_solid(q):
				best_d = d
				best = q
	return best


func _spot(c: Vector2i) -> Vector3:
	return Vector3(origin.x + c.x + 0.5, 0, origin.y + c.y + 0.5)


## Geraden ziehen, wo es nichts kostet: von einem Knick so weit wie möglich geradeaus, solange die Gerade frei ist
## und nicht teurer als der gefundene Weg (sonst würde er den Weg wieder verlassen). Ohne Start und Ziel.
func _smooth(path: Array[Vector2i]) -> PackedVector3Array:
	var out := PackedVector3Array()
	var pts := [path[0]]
	for k in range(1, path.size()):
		if k == path.size() - 1 or path[k + 1] - path[k] != path[k] - path[k - 1]:
			pts.append(path[k])
	var acc := [0.0]
	for k in range(1, pts.size()):
		acc.append(acc[k - 1] + _line_cost(_spot(pts[k - 1]), _spot(pts[k])))
	var a := 0
	while a < pts.size() - 1:
		var best := a + 1
		for k in range(a + 2, pts.size()):
			var lc := _line_cost(_spot(pts[a]), _spot(pts[k]))
			if lc >= 0.0 and lc <= acc[k] - acc[a] + 0.05:
				best = k
			elif k - best > 3:
				break                    # weit genug gesucht
		a = best
		if a < pts.size() - 1:
			out.append(_spot(pts[a]))
	return out


## Kosten einer Geraden (Schritte von ½ m), -1 = geht durch ein Haus.
func _line_cost(p: Vector3, q: Vector3) -> float:
	var len := Vector2(q.x - p.x, q.z - p.z).length()
	var n := maxi(1, ceili(len * 2.0))
	var sum := 0.0
	for k in n:
		var m := p.lerp(q, (k + 0.5) / n)
		var c := Vector2i(floori(m.x - origin.x), floori(m.z - origin.y))
		if not _nav.is_in_boundsv(c) or _nav.is_point_solid(c):
			return -1.0
		sum += _nav.get_point_weight_scale(c) * len / n
	return sum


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
