## Wege (17. Chat, Wunsch Max) – zwei Raster aus 2 × 2-m-Feldern, eins im Dorf, eins vor der Mauer (23. Chat).
## - Im Dorf (34. Chat, Max): die Wabenkanten sind die Wege. An jeder Wabe mit Gebäude (und um den Kern) liegt von
##   selbst Kies auf den Kanten (+Tempo). Quer durch fremde Waben kostet die Wegsuche mehr (Config.hex_cross_cost) –
##   so laufen die Bewohner auf den Kanten und biegen erst zu ihrem Ziel in die Wabe ab. Gezeichnet werden die Wege
##   im Shader (genaue Kanten), welche Waben belegt sind, steht in einer winzigen Textur (1 Pixel = 1 Wabe).
## - Vor der Mauer: Feld für Feld im Baumenü malen, Kies oder Pflaster (Stein, sofort), darauf wird nicht gebaut.
## - Wegsuche: Bewohner suchen sich beim Losgehen einen Weg über das Raster (A*): Wege nehmen sie, wenn es sich
##   lohnt, um Häuser gehen sie herum. Ergebnisse werden gemerkt (gleiche Gänge kosten nichts mehr) und je Bild
##   höchstens Config.path_budget Suchen – fürs Handy.
extends Node3D

const REFRESH := 2.0               # s – Sperrflächen und Bild so oft nachziehen
const CACHE_MAX := 700
const DX := [1, -1, 0, 0, 1, 1, -1, -1]
const DZ := [0, 0, 1, -1, 1, -1, 1, -1]

var fort: Node3D
var origin := Vector2.ZERO         # Ecke des Rasters (x, z) im Lager
var cell := 2.0
var w := 0
var h := 0
var road := PackedByteArray()      # 1 = Kies, 2 = Pflaster (23. Chat; vorher nur 1 = Weg)
var cost := PackedFloat32Array()   # Kosten je Meter für die Wegsuche (= slow, im Dorf quer durch Waben teurer)
var hex_dirty := true              # Dorf: belegte Waben haben sich geändert (Kanten-Wege neu)
var _hexmap: ImageTexture          # Dorf: 1 Pixel je Wabe (belegt = weiß)
var covered := PackedByteArray()   # 1 = Gebäude/Feld – kein gemalter Weg
var solid := PackedByteArray()     # 1 = festes Haus – die Wegsuche geht außen herum
var slow := PackedFloat32Array()   # 1 / Tempo-Faktor (Wege)
var road_count := 0
var outside := false               # 23. Chat: zweites Raster vor der Mauer – Wegsuche nur um Palisaden/Türme (30. Chat)

var _img: Image
var _tex: ImageTexture
var _mesh: MeshInstance3D
var _mat: ShaderMaterial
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
	cell = f.GRID
	outside = out
	var mn: Vector2 = f.OUTPOST_MIN if out else f.BUILD_MIN
	var mx: Vector2 = f.OUTPOST_MAX if out else f.BUILD_MAX
	origin = mn
	w = int(roundf((mx.x - mn.x) / cell))
	h = int(roundf((mx.y - mn.y) / cell))
	var n := w * h
	road.resize(n)
	road.fill(0)
	cost.resize(n)
	cost.fill(1.0)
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
	_img = Image.create(w, h, false, Image.FORMAT_RGBA8)
	_img.fill(Color(0, 0, 0, 0))
	_tex = ImageTexture.create_from_image(_img)
	_make_mesh()


func _make_mesh() -> void:
	_mesh = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, h) * cell
	_mesh.mesh = pm
	_mesh.position = Vector3(origin.x + w * cell / 2.0, 0.018, origin.y + h * cell / 2.0)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	_mat = mat
	mat.shader = preload("res://shaders/paths.gdshader")
	mat.render_priority = Material.RENDER_PRIORITY_MIN   # vor der Dunkelheits-Maske zeichnen (die liegt bei MIN + 1)
	mat.set_shader_parameter("map", _tex)
	mat.set_shader_parameter("origin", origin)
	mat.set_shader_parameter("extent", Vector2(w, h) * cell)
	if not outside:
		mat.set_shader_parameter("hex_r", Config.hex_radius)
		mat.set_shader_parameter("road_w", Config.hex_road_width)
		mat.set_shader_parameter("hex_z0", Hex.WALL_IN)
	_mesh.material_override = mat
	add_child(_mesh)


## Beim Bauen (Baumenü: Setzen/Wege malen) Wege hervorheben – über der Dunkelheit, damit man sie sieht.
func set_highlight(on: bool) -> void:
	_mat.render_priority = 1 if on else Material.RENDER_PRIORITY_MIN
	_mat.set_shader_parameter("highlight", 1.0 if on else 0.0)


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
	return 1.0 / (1.0 + road_bonus(road[i])) if road[i] > 0 else 1.0


# --- Gebaute Wege ----------------------------------------------------------------------

## 23. Chat: Beläge – 1 = Kies (billig), 2 = Pflaster (teurer, schneller).
static func road_bonus(t: int) -> float:
	return Config.road_speed if t >= 2 else Config.road_speed_gravel


static func road_price(t: int) -> int:
	return Config.road_cost_paved if t >= 2 else Config.road_cost


static func road_name(t: int) -> String:
	return "Pflaster" if t >= 2 else "Kies"


## "" = hier darf ein Weg (Belag t) hin, sonst der Grund. Kies lässt sich zu Pflaster ausbauen.
func road_blocker(i: int, t := 1) -> String:
	if i < 0:
		return "außerhalb des Lagers"
	if not outside:
		return "im Dorf sind die Wabenkanten die Wege"
	if road[i] >= t:
		return "hier liegt schon ein Weg"
	if covered[i] == 1:
		return "hier steht etwas"
	return ""


func road_type(i: int) -> int:
	return road[i] if i >= 0 else 0


## Belag setzen: t = 0 entfernt, 1 = Kies, 2 = Pflaster.
func set_road(i: int, t) -> void:
	if typeof(t) == TYPE_BOOL:
		t = 1 if t else 0
	if i < 0 or road[i] == t:
		return
	if road[i] == 0:
		road_count += 1
	elif t == 0:
		road_count -= 1
	road[i] = t
	slow[i] = _slow_of(i)
	cost[i] = slow[i]
	_cache.clear()
	_dirty = true


func has_road(i: int) -> bool:
	return i >= 0 and road[i] > 0


## Liegt in diesem Rechteck (x0, z0, x1, z1) ein Weg? Dann darf dort nichts gebaut werden.
func road_in_rect(r: Array) -> bool:
	if road_count == 0:
		return false
	var x0 := maxi(0, int(floorf((r[0] - origin.x) / cell + 0.01)))
	var x1 := mini(w - 1, int(ceilf((r[2] - origin.x) / cell - 0.01)) - 1)
	var z0 := maxi(0, int(floorf((r[1] - origin.y) / cell + 0.01)))
	var z1 := mini(h - 1, int(ceilf((r[3] - origin.y) / cell - 0.01)) - 1)
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			if road[z * w + x] > 0:
				return true
	return false


# --- Nachziehen ------------------------------------------------------------------------

func _process(delta: float) -> void:
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = REFRESH
		refresh(REFRESH)
	if _dirty:
		_dirty = false
		_paint()


## Sperrflächen und feste Häuser neu, im Dorf die Kanten-Wege.
func refresh(_dt: float) -> void:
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
			if fort.BuildingScript.is_outside_kind(b.kind) or b.kind == "palisade":
				_mark(cov, b.rect(), 0.3)
		for a in fort._solid:
			_mark_centers(sol, a)   # 30. Chat: Palisaden und Türme – die Wegsuche geht außen herum
	else:
		for a in fort.blocked_areas():
			_mark(cov, a, 0.3)
		for a in fort._solid:
			_mark_centers(sol, a)
		if hex_dirty:
			_hex_roads()
	if sol != solid:
		solid = sol
		_cache.clear()
	covered = cov


## Dorf (34. Chat): Welche Waben sind belegt (Gebäude, Baustelle, Kern)? Kies auf allen Kanten dieser Waben, quer durch
## belegte Waben wird die Wegsuche teurer. Dazu die kleine Textur für den Shader.
func _hex_roads() -> void:
	hex_dirty = false
	var R := Config.hex_radius
	var H := R * sqrt(3.0)
	var q0 := ceili(origin.x / (1.5 * R))
	var q1 := floori((origin.x + w * cell) / (1.5 * R))
	var rows := ceili((origin.y + h * cell - Hex.WALL_IN) / H) + 1
	var img := Image.create(q1 - q0 + 1, rows, false, Image.FORMAT_L8)
	var occ := {}
	for c in Hex.centers_in(origin.x, Hex.WALL_IN, origin.x + w * cell, origin.y + h * cell):
		if fort.is_core_hex(c) or fort.building_in_hex(c) != null or fort.ruin_hex(c):
			occ[Hex.key(c)] = true
			var q := roundi(c.x / (1.5 * R))
			var k := roundi((c.z - Hex.WALL_IN - (H / 2.0 if q % 2 != 0 else 0.0)) / H)
			if k >= 0 and k < rows:
				img.set_pixel(q - q0, k, Color.WHITE)
	if _hexmap == null:
		_hexmap = ImageTexture.create_from_image(img)
		_mat.set_shader_parameter("hexmap", _hexmap)
		_mat.set_shader_parameter("hex_q0", float(q0))
		_mat.set_shader_parameter("hex_grid", Vector2(img.get_width(), img.get_height()))
	else:
		_hexmap.update(img)
	var half := Config.hex_road_width / 2.0 + 0.5    # Feldmitte so nah an der Kante: Weg
	for i in w * h:
		var p := center_of(i)
		var c := Hex.center(p)
		var d := Vector2(p.x - c.x, p.z - c.z)
		var m := 0.0
		var nb := Vector2.ZERO
		for a in [30.0, 90.0, 150.0]:
			var nn := Vector2(cos(deg_to_rad(a)), sin(deg_to_rad(a)))
			var pr := d.dot(nn)
			if absf(pr) > m:
				m = absf(pr)
				nb = nn * signf(pr)
		var edge := H / 2.0 - m
		var own: bool = occ.has(Hex.key(c))
		var other: bool = occ.has(Hex.key(c + Vector3(nb.x, 0, nb.y) * H))
		road[i] = 1 if edge < half and (own or other) and p.z > Hex.WALL_IN else 0
		slow[i] = _slow_of(i)
		cost[i] = slow[i] * (Config.hex_cross_cost if own and edge >= half + 0.5 else 1.0)
	road_count = road.count(1)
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


## Sofort neu zeichnen (beim Wege-Malen ist das Spiel pausiert, _process läuft dann nicht).
func repaint() -> void:
	_dirty = false
	_paint()


func _paint() -> void:
	if not outside:
		return                         # Dorf: der Shader zeichnet die Kanten selbst
	var data := PackedByteArray()
	data.resize(w * h * 4)
	for i in w * h:
		var o := i * 4
		data[o] = 255 if road[i] > 0 else 0
		data[o + 1] = 0
		data[o + 2] = 255 if road[i] >= 2 else 0   # 23. Chat: blau = Pflaster (sonst Kies)
		data[o + 3] = 255
	_img.set_data(w, h, false, Image.FORMAT_RGBA8, data)
	_tex.update(_img)


# --- Wegsuche ----------------------------------------------------------------------------

## Zwischenpunkte für einen Gang von a nach b (ohne b selbst). Leer = geradeaus gehen.
func route(a: Vector3, b: Vector3) -> PackedVector3Array:
	var none := PackedVector3Array()
	busy = false
	if not Config.path_search or fort == null or (outside and solid.find(1) < 0):
		return none                  # draußen nur, wenn dort etwas im Weg steht (30. Chat: Palisaden)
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
	var hk := 1.0 / (1.0 + Config.road_speed)   # günstigste Kosten je Meter (Schätzung bleibt zulässig)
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


# --- Speichern (nur vor der Mauer; im Dorf ergeben sich die Wege aus den Waben) --------------------------------------

func save_data() -> Dictionary:
	var r := []
	var pv := []
	for i in w * h:
		if road[i] == 1:
			r.append(i)
		elif road[i] >= 2:
			pv.append(i)
	return {"w": w, "road": r, "paved": pv}


func load_data(d: Dictionary) -> void:
	if int(d.get("w", 0)) != w:
		return                       # anderes Raster (älterer Stand): Wege verfallen
	road.fill(0)
	road_count = 0
	for i in d.get("road", []):
		set_road(int(i), 1)
	for i in d.get("paved", []):
		set_road(int(i), 2)
	refresh(0.0)
	_dirty = true
