## Licht-Verwaltung (Autoload "Lights").
## Jede Lichtquelle (Laterne, Feuer, später Leuchtfeuer) meldet sich hier an.
## Andere Teile des Spiels fragen hier: "Ist diese Stelle hell?" (z. B. Gegner).
extends Node

var _sources: Array[Node3D] = []
var night := 0.0   # Nacht-Anteil 0 (Tag) … 1 (Nacht), gesetzt von scripts/day_night.gd
var below := false   # der Held ist in der Gruft (zones/gruft.gd): dort ist immer Nacht
var air := [Color(0.011, 0.013, 0.014), Color(0.078, 0.088, 0.086)]   # Finsternis und Dunst dort unten (Dungeons)
var mist := false    # … und dort hinter einem Portal, in der Monsterwelt: kalter Dunst statt Finsternis
var _rim: ShaderMaterial


## 39. Chat: Randlicht für Figuren (shaders/rim.gdshader) – ein Material für alle, day_night.gd stellt die Stärke.
func rim_material() -> ShaderMaterial:
	if _rim == null:
		_rim = ShaderMaterial.new()
		_rim.shader = preload("res://shaders/rim.gdshader")
		rims.append(_rim)
	return _rim


## Alle Materialien mit Randlicht (rim.gdshader, Held: waechter.gdshader)
var rims: Array[ShaderMaterial] = []
func set_rim(strength: float) -> void:
	for m in rims:
		m.set_shader_parameter("strength", strength)

## Materialien, die ihr Licht selbst aus der Lichtkarte holen (Horde: schwarm.gdshader); darkness.gd füttert sie.
var mapped: Array[ShaderMaterial] = []

# Schatten „Weg 2“ (16. Chat): Schattenwerfer als Kreise am Boden (x, z, Halbmesser).
# Felsen und Gebäude melden sich an (Raster, stehen still, Methode shadow_radius()), die Bäume fragt der Wald selbst ab
# (forest.gd: shadow_circles). Je Lichtquelle wird die Liste der Schattenwerfer einmal pro Bild gebaut und von der
# Logik (light_level, hero_can_see …) und vom Bild (darkness.gd -> Shader) gemeinsam benutzt – beide sehen dieselben Schatten.
const OCC_CELL := 4.0
var _occ_grid := {}          # Vector2i -> Array[Node3D]
var _occ_frame := -1
var _occ_cache := {}         # Lichtquelle -> Array[Vector3] (x, z, Halbmesser), nächste zum Licht zuerst
var _forest: Node = null


## Wert zwischen Tag (day) und Nacht (night) – je nach Tageszeit.
func by_time(day: float, at_night: float) -> float:
	return lerpf(day, at_night, night)


# Kaltes Licht (20. Chat, nur Bild): kurze bläuliche Lichtflecken beim Wirken von Segen. [Stelle, Radius, Farbe, Ende, Dauer]
var cold_flashes: Array = []
# 45. Chat: leuchtende Fenster, Laternen und Feuer der Gebäude (LookProp.set_lit) – nur Bild, kein Licht für Gegner und Sicht
var glows: Array[Node3D] = []


## Kurzer kalter Lichtfleck an `pos` (nur Bild, ändert keine Sicht-Regeln) – z. B. Segen.
func cold_flash(pos: Vector3, radius: float, col := Color(0.55, 0.75, 1.0), dur := 1.6) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	cold_flashes.append([pos, radius, col, now + dur, dur])
	if cold_flashes.size() > 12:
		cold_flashes.pop_front()


func register(source: Node3D) -> void:
	if not _sources.has(source):
		_sources.append(source)


func unregister(source: Node3D) -> void:
	_sources.erase(source)


## Schattenwerfer (Felsen, Gebäude) anmelden – Lage wird beim Anmelden gemerkt, sie bewegen sich nicht.
## Der Knoten braucht shadow_radius() -> float (0 = wirft gerade keinen Schatten, z. B. abgebauter Fels).
func register_occluder(node: Node3D) -> void:
	var c := _occ_key(node.global_position)
	if not _occ_grid.has(c):
		_occ_grid[c] = []
	if not _occ_grid[c].has(node):
		_occ_grid[c].append(node)
	node.set_meta("occ_cell", c)


func unregister_occluder(node: Node3D) -> void:
	var c: Variant = node.get_meta("occ_cell") if node.has_meta("occ_cell") else null
	if c != null and _occ_grid.has(c):
		_occ_grid[c].erase(node)


## Felsen und Gebäude im Umkreis r um p (für die Aschekarte, ash_map.gd).
func occluders_around(p: Vector2, r: float) -> Array:
	var out := []
	var a := _occ_key(Vector3(p.x - r, 0, p.y - r))
	var b := _occ_key(Vector3(p.x + r, 0, p.y + r))
	for x in range(a.x, b.x + 1):
		for z in range(a.y, b.y + 1):
			out.append_array(_occ_grid.get(Vector2i(x, z), []).filter(is_instance_valid))
	return out


func _occ_key(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / OCC_CELL), floori(p.z / OCC_CELL))


## Schattenwerfer im Licht dieser Quelle (x, z, Halbmesser), die nächsten zum Licht zuerst, höchstens shadow_per_light.
## Ausgenommen sind Werfer, in denen das Licht selbst steckt (Fackel am Gebäude, Turm-Fackel).
func occluders_for(s: Node3D) -> Array:
	if not Config.shadows:
		return []
	var f := Engine.get_process_frames()
	if f != _occ_frame:
		_occ_frame = f
		_occ_cache.clear()
	if _occ_cache.has(s):
		return _occ_cache[s]
	var out := []
	var r: float = s.get_light_radius()
	if r > 0.0:
		var lp := Vector2(s.global_position.x, s.global_position.z)
		var found := []
		var reach := r * 1.06
		if _forest == null or not is_instance_valid(_forest):
			_forest = get_tree().get_first_node_in_group("forest")
		if _forest:
			_forest.shadow_circles(lp, reach, found)
		var c0 := _occ_key(Vector3(lp.x - reach, 0, lp.y - reach))
		var c1 := _occ_key(Vector3(lp.x + reach, 0, lp.y + reach))
		for cx in range(c0.x, c1.x + 1):
			for cz in range(c0.y, c1.y + 1):
				var cell = _occ_grid.get(Vector2i(cx, cz))
				if cell == null:
					continue
				for o in cell:
					if not is_instance_valid(o):
						continue
					var orad: float = o.shadow_radius()
					if orad <= 0.0:
						continue
					var op: Vector3 = o.global_position
					found.append(Vector3(op.x, op.z, orad))
		var keyed := []
		for c in found:
			var d := Vector2(c.x - lp.x, c.y - lp.y).length()
			if d < c.z + 0.25 or d > reach + c.z:
				continue   # Licht steckt im Werfer – oder er liegt außerhalb des Lichts
			keyed.append([d - c.z, c])
		keyed.sort_custom(func(a, b): return a[0] < b[0])
		for i in mini(keyed.size(), Config.shadow_per_light):
			out.append(keyed[i][1])
	_occ_cache[s] = out
	return out


## Liegt `pos` im Schatten eines Werfers, gesehen von der Lichtquelle `s`? (gleiche Rechnung wie im Shader, Mitte des
## weichen Rands = Halbmesser). Stellen im Werfer selbst (Baumstamm, Dach) liegen nicht im eigenen Schatten.
func in_shadow(pos: Vector3, s: Node3D) -> bool:
	var occ := occluders_for(s)
	if occ.is_empty():
		return false
	var l := Vector2(s.global_position.x, s.global_position.z)
	var p := Vector2(pos.x, pos.z)
	var dv := p - l
	var dd := maxf(dv.dot(dv), 0.0001)
	for c in occ:
		var cc := Vector2(c.x, c.y)
		if p.distance_to(cc) < c.z:
			continue
		var t := clampf((cc - l).dot(dv) / dd, 0.0, 1.0)
		if (l + dv * t).distance_to(cc) < c.z:
			return true
	return false


## Leuchtet die Quelle `s` die Stelle `pos` an (im Kreis und nicht im Schatten)? margin vergrößert den Kreis.
func lights_up(s: Node3D, pos: Vector3, margin := 0.0) -> bool:
	var r: float = s.get_light_radius()
	if r <= 0.0:
		return false
	var d := Vector2(pos.x - s.global_position.x, pos.z - s.global_position.z).length()
	return d < r + margin and not in_shadow(pos, s)


## Wie hell ist es hier? 0 = völlig dunkel, 1 = mitten im Licht. Schatten (16. Chat) zählen: dahinter 0.
func light_level(pos: Vector3) -> float:
	var best := 0.0
	for s in _sources:
		var r: float = s.get_light_radius()
		if r <= 0.0:
			continue
		var d := Vector2(pos.x - s.global_position.x, pos.z - s.global_position.z).length()
		var v := clampf(1.0 - d / r, 0.0, 1.0)
		if v > best and not in_shadow(pos, s):
			best = v
	return best


## Sieht man von `viewer` aus, was an `pos` steht? (Dunkelheit, dreizehnter Chat)
## Im Licht (Laterne, Fackel, Feuer …) immer; ganz nah auch im Dunkeln; am Tag bis zur Sichtweite (nachts gar nicht).
func can_see(pos: Vector3, viewer: Vector3) -> bool:
	if not Config.sight_enabled or is_lit(pos) or (not Config.village_sight and pos.z > -12.0):
		return true   # im Licht – oder im Dorf hinter der Mauer, dort bleibt es dämmrig statt schwarz
	var d := Vector2(pos.x - viewer.x, pos.z - viewer.z).length()
	return d <= Config.sight_near or d <= Config.day_sight * (1.0 - night)


## Steht der Held selbst im Licht? 0 … 1 (19. Chat, Max: „den schwarzen Schleier soll man nur sehen, wenn er im Dunkeln
## ist“). Licht fremder Quellen (Feuer, Fackeln, Laternen … – nicht die eigene Laterne) oder Tageslicht. Dann gilt das
## Blickfeld nicht: er sieht rundum, was hell ist (Bild und Logik gleich). Einmal pro Bild gerechnet.
# Bis zu diesem Nacht-Anteil sieht der Held rundum bei Tageslicht (früher aus der Tagesdunkelheit abgeleitet; 22.12. fest,
# damit der hellere Tag im Bild die Dämmerung im Spiel nicht verlängert)
const DAY_SIGHT_NIGHT := 0.625
var _hl_frame := -1
var _hl := 0.0
func hero_in_light(hero: Node3D) -> float:
	var f := Engine.get_process_frames()
	if f == _hl_frame:
		return _hl
	_hl_frame = f
	var best := clampf((1.0 - night) / DAY_SIGHT_NIGHT, 0.0, 1.0)
	if best < 1.0 and is_instance_valid(hero):
		var pos := hero.global_position
		for s in _sources:
			if s.is_in_group("hero_lantern"):
				continue
			var r: float = s.get_light_radius()
			if r <= 0.0:
				continue
			var d := Vector2(pos.x - s.global_position.x, pos.z - s.global_position.z).length()
			var v := clampf((1.0 - d / r) / 0.35, 0.0, 1.0)   # schon im äußeren Drittel des Lichtkreises ganz „im Licht“
			if v > best and not in_shadow(pos, s):
				best = v
	_hl = best
	return best


## Sieht der Held, was an `pos` steht? Im Licht fremder Lichtquellen (Feuer, Fackeln …), im Schein der eigenen Laterne
## oder am Tag – rundum (56. Chat, Max: „wie bei Diablo“, das Blickfeld nach vorn ist gestrichen).
## 19.12. (Max): im Kreis der eigenen Laterne sieht er alles – auch hinter Bäumen/Felsen (deren Schatten verdecken nichts mehr).
## 16.12. (Max): ab Config.madness_sight Wahnsinn sieht der Held alles (lila Umrisse) und kann es angreifen.
func hero_can_see(pos: Vector3, hero: Node3D) -> bool:
	if not Config.sight_enabled or (not Config.village_sight and pos.z > -12.0):
		return true
	if is_instance_valid(hero) and hero.get("madness") != null and hero.madness.value >= Config.madness_sight:
		return true
	for s in _sources:
		if s.is_in_group("hero_lantern"):
			continue
		if lights_up(s, pos):   # im Licht und nicht im Schatten eines Baums/Felsens/Gebäudes (16. Chat)
			return true
	if in_hero_lantern(pos):
		return true
	# fünfzehnter Chat: sonst nur, was im Licht steht – am Tag reicht das gedämpfte Tageslicht, wenn es hell genug ist (wie im Bild)
	return night <= 1.0 - DAY_SIGHT_NIGHT


## Liegt die Stelle im Kreis der Heldenlaterne? Schatten zählen hier nicht (19.12., Max: wie bei Diablo).
## Auch bei leerer Laterne sieht der Held Gegner bis Config.sight_min_radius (19.12., Max: „nervt, wenn man sie nicht sieht“),
## außer in der Gruft: dort ist die Laterne die Grenze.
func in_hero_lantern(pos: Vector3) -> bool:
	var lamp := get_tree().get_first_node_in_group("hero_lantern")
	return lamp != null and Vector2(pos.x - lamp.global_position.x, pos.z - lamp.global_position.z).length() \
		< maxf(lamp.get_light_radius(), 0.0 if below else Config.sight_min_radius)


## Liegt die Stelle innerhalb irgendeines Lichtkreises?
func is_lit(pos: Vector3) -> bool:
	return light_level(pos) > 0.0


## Gibt die Lichtquelle zurück, an der man die Laterne auffüllen kann (oder null).
func refill_source_at(pos: Vector3) -> Node3D:
	for s in _sources:
		if s.has_method("can_refill_at") and s.can_refill_at(pos):
			return s
	return null


## Lichtquelle, an der sich die Laterne auffüllt: Feuer, Leuchtfeuer und Feuerstellen.
func lantern_refill_at(pos: Vector3) -> Node3D:
	var src := refill_source_at(pos)
	if src:
		return src
	for s in _sources:
		if s.has_method("refills_lantern_at") and s.refills_lantern_at(pos):
			return s
	return null


## Feste Lichtquelle, die die Stelle wirklich anleuchtet (im Kreis und nicht im Schatten, 16. Chat) – sonst null.
func fixed_light_at(pos: Vector3) -> Node3D:
	for s in _sources:
		if s.has_method("can_refill_at") and lights_up(s, pos):
			return s
	return null


## Feste Lichtquelle (Feuer, Leuchtfeuer), in deren Kreis die Stelle liegt – sonst null.
## margin vergrößert den Kreis (z. B. damit Kriecher Abstand halten).
func fixed_source_at(pos: Vector3, margin := 0.0) -> Node3D:
	for s in _sources:
		if not s.has_method("can_refill_at"):
			continue   # die Laterne zählt nicht als feste Lichtquelle
		var d := Vector2(pos.x - s.global_position.x, pos.z - s.global_position.z).length()
		if d < s.get_light_radius() + margin:
			return s
	return null
