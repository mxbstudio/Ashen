## Licht-Verwaltung (Autoload "Lights").
## Jede Lichtquelle (Laterne, Feuer, später Leuchtfeuer) meldet sich hier an.
## Andere Teile des Spiels fragen hier: "Ist diese Stelle hell?" (z. B. Gegner).
extends Node

var _sources: Array[Node3D] = []
var night := 0.0   # Nacht-Anteil 0 (Tag) … 1 (Nacht), gesetzt von scripts/day_night.gd


## Wert zwischen Tag (day) und Nacht (night) – je nach Tageszeit.
func by_time(day: float, at_night: float) -> float:
	return lerpf(day, at_night, night)


func register(source: Node3D) -> void:
	if not _sources.has(source):
		_sources.append(source)


func unregister(source: Node3D) -> void:
	_sources.erase(source)


## Wie hell ist es hier? 0 = völlig dunkel, 1 = mitten im Licht.
func light_level(pos: Vector3) -> float:
	var best := 0.0
	for s in _sources:
		var r: float = s.get_light_radius()
		if r <= 0.0:
			continue
		var d := Vector2(pos.x - s.global_position.x, pos.z - s.global_position.z).length()
		best = maxf(best, clampf(1.0 - d / r, 0.0, 1.0))
	return best


## Sieht man von `viewer` aus, was an `pos` steht? (Dunkelheit, dreizehnter Chat)
## Im Licht (Laterne, Fackel, Feuer …) immer; ganz nah auch im Dunkeln; am Tag bis zur Sichtweite (nachts gar nicht).
func can_see(pos: Vector3, viewer: Vector3) -> bool:
	if not Config.sight_enabled or is_lit(pos) or pos.z > -12.0:
		return true   # im Licht – oder im Dorf hinter der Mauer, dort bleibt es dämmrig statt schwarz
	var d := Vector2(pos.x - viewer.x, pos.z - viewer.z).length()
	return d <= Config.sight_near or d <= Config.day_sight * (1.0 - night)


## Sieht der Held, was an `pos` steht? (vierzehnter Chat, Wunsch Max: Sichtfeld nur nach vorn, Config.hero_view_angle)
## Im Licht fremder Lichtquellen (Feuer, Fackeln …) und im Dorf immer; ganz nah (hero_view_back) auch hinter ihm;
## sonst nur in Blickrichtung: dort im Schein der eigenen Laterne oder am Tag (das Sichtfeld macht kein Licht).
func hero_can_see(pos: Vector3, hero: Node3D) -> bool:
	if not Config.sight_enabled or pos.z > -12.0:
		return true
	var to := Vector2(pos.x - hero.global_position.x, pos.z - hero.global_position.z)
	var d := to.length()
	if d <= Config.hero_view_back:
		return true
	if not in_hero_view(to / maxf(d, 0.001), hero):
		return false   # außerhalb des Blickfelds: auch im Licht von Feuern/Fackeln nicht
	for s in _sources:
		if s.is_in_group("hero_lantern"):
			continue
		var r: float = s.get_light_radius()
		if r > 0.0 and Vector2(pos.x - s.global_position.x, pos.z - s.global_position.z).length() < r:
			return true
	var lamp := get_tree().get_first_node_in_group("hero_lantern")
	if lamp and d < lamp.get_light_radius():
		return true
	# fünfzehnter Chat: sonst nur, was im Licht steht – am Tag reicht das gedämpfte Tageslicht, wenn es hell genug ist (wie im Bild)
	return (1.0 - night) * (1.0 - Config.darkness_day) >= 0.25


## Liegt die Richtung `dir` (auf dem Boden, Länge 1) im Blickfeld des Helden?
func in_hero_view(dir: Vector2, hero: Node3D) -> bool:
	if Config.hero_view_angle >= 359.0:
		return true
	var f = hero.get("view_dir")
	if not (f is Vector3):
		return true
	var fv := Vector2(f.x, f.z).normalized()
	var c := cos(deg_to_rad(Config.hero_view_angle * 0.5))
	return smoothstep(c, 1.0, fv.dot(dir)) >= Config.hero_view_min_fade   # wie im Bild: zur Seite hin immer dunkler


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
