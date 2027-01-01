## Bauen im Dorf (aus fortress.gd ausgelagert, 20.12.): Ausbau-Kosten, Baugebiet, Straßen, Viertel, Waben-Belegung,
## feste Gebäude (Umgehen), Bauplatz prüfen, Baustellen und Bauleute, Umbau. fort = die Festung.
class_name Construction
extends RefCounted

var fort: Fortress   # die Festung
var lanes: Lanes     # Dorfweg, Laternen
var quarter: Quarter # zusammengewachsene Häuser, Torhäuser, Höfe


func _init(host: Fortress) -> void:
	fort = host
	lanes = Lanes.new(host)
	quarter = Quarter.new(host)


## Darf dieser Bewohner gerade bauen bzw. Baumaterial tragen? Nur Freie (nicht: Zonen-Arbeiter draußen).
func _site_hand(r: Node3D) -> bool:
	return r.haul.can_carry() and not r.is_child() and r.is_free() and not r.has_zone_job()


## Verbessern möglich? Die Reserve (5 Holz) bleibt immer fürs Feuer.
## (Neu gebaut wird über Baustellen, siehe add_site.)
func can_build(b: Node3D) -> bool:
	return b.built and b.can_improve() and improve_blocker(b) == ""


## 34. Chat: Was der nächste Ausbau kostet. Stufe 2 = Baukosten, Stufe 3 = 1,5 × Baukosten + Stein. Wohnhaus:
## Config.cost_house_up. Dazu (Stufe 2) Werkstatt → Schmiede und
## Bäckerei → Mühle: Stein + Bretter.
func improve_cost(b: Node3D) -> Dictionary:
	var d := {}
	var nl: int = b.level + 1
	if nl > Building.MAX_LEVEL and BuildingData.PATHS.has(b.kind):
		return Config.path_cost
	if b.kind == "house":
		return Config.cost_house_up[nl - 2]
	var base: Dictionary = BuildingData.kind_cost(b.kind)
	for g in base:
		d[g] = ceili(base[g] * (1.5 if nl >= 3 else 1.0))
	if nl >= 3:
		d["stein"] = d.get("stein", 0) + Config.upgrade3_stone
	if b.kind == "workshop" and nl == 2:
		d["stein"] = d.get("stein", 0) + Config.cost_smithy_stone
		d["bretter"] = d.get("bretter", 0) + Config.cost_smithy_boards
	if b.kind == "altar":
		d["bretter"] = d.get("bretter", 0) + Config.cost_altar_boards
	if b.kind == "bakery" and nl == 2:
		d["stein"] = d.get("stein", 0) + Config.mill_cost_stone
		d["bretter"] = d.get("bretter", 0) + Config.mill_cost_boards
	return d


func improve_wood(b: Node3D) -> int:
	return int(improve_cost(b).get("holz", 0))


## Was der nächste Ausbau außer Holz kostet.
func improve_extra(b: Node3D) -> Dictionary:
	var d := improve_cost(b)
	d.erase("holz")
	return d


## Alles, was der nächste Ausbau kostet (für den Knopf): „4 Holz, 4 Stein“.
func improve_cost_text(b: Node3D) -> String:
	var d := {}
	var w := improve_wood(b)
	if w > 0:
		d["holz"] = w
	d.merge(improve_extra(b))
	return BuildingData.cost_text(d) if not d.is_empty() else "free of charge"


## Warum kann dieses Gebäude (noch) nicht verbessert werden? "" = es geht.
## Kochstelle → Wirtshaus erst ab Ausbaustufe 2 (Wunsch Max).
func improve_blocker(b: Node3D) -> String:
	if b.level == Building.MAX_LEVEL and BuildingData.PATHS.has(b.kind):
		return "choose its path here"   # nur im Gebäude-Menü (ascend), nie nebenbei
	if b.kind == "kitchen" and b.level == 1 and not fort._has_built("farm"):
		return "Tavern needs: Farm"
	if b.kind == "bakery" and b.level == 1 and not fort._has_built("sawmill"):
		return "Mill needs: Carpentry"
	if b.kind == "house" and b.level == 2 and not fort._has_built("sawmill"):
		return "Timber framing needs: Carpentry (planks)"
	if b.kind == "woodcutter" and b.level == 2 and not fort._has_built("sawmill"):
		return "Forester's Lodge needs: Carpentry"
	return fort.missing_text(improve_cost(b))


# --- Große Betriebe (1.1.2027, Max: „jedes Gebäude nur ein Mal, dafür richtig weit ausbaubar“) --------------------------

var growing: Building              # für ihn wird gerade im Baumenü ein Flügel gesetzt


## Steht diese Art schon? Nur Wohnhäuser darf man mehrfach bauen; Ställe gibt es einen je Tierart.
func taken(kind: String) -> bool:
	if kind == "stall":
		return fort.buildings.any(func(b): return b.kind == "stall") \
				or BuildingData.STALLS.all(func(k): return taken(k))
	return kind != "house" and fort.buildings.any(func(b): return b.kind == kind)


## Alle Häuser, die Platz brauchen: Gebäude und ihre Flügel, ohne das, das gerade versetzt wird.
func parts() -> Array:
	var out := []
	for b in fort.buildings:
		if b != moving:
			out.append_array(b.parts())
	return out


## Was der nächste Flügel bzw. das nächste Geschoss (up) kostet.
func grow_cost(b: Building, up: bool) -> Dictionary:
	var n := b.grown()
	var k: float = (Config.grow_cost[0] + Config.grow_cost[1] * n) * (Config.floor_share if up else 1.0)
	var d := BuildingData.kind_cost(b.kind)
	for g in d:
		d[g] = ceili(d[g] * k)
	d["stein"] = d.get("stein", 0) + Config.grow_stone[0] + Config.grow_stone[1] * n
	if n >= 2:
		d["bretter"] = d.get("bretter", 0) + Config.grow_boards * (n - 1)
	return d


## Warum geht der nächste Flügel bzw. das nächste Geschoss (noch) nicht? "" = es geht.
func grow_blocker(b: Building, up: bool) -> String:
	if not b.can_grow():
		return "not now"
	if up and b.next_floor() == null:
		if b.wings.size() < Config.max_wings and b.parts().all(func(q): return q.floors >= Config.max_floors or q == b):
			return "Build a wing first, the floors go on top of it" if not b.kind in BuildingData.RAISES else "Full height. The next wing can rise again"
		return "Full height" if b.parts().all(func(q): return BuildingData.tall(q.position)) else "It must not hide the fire"
	if not up and b.wings.size() >= Config.max_wings:
		return "As wide as it gets"
	return fort.missing_text(grow_cost(b, up))


## Freier Platz für einen Flügel von b, so nah wie möglich: [Lage, Tür nach +x], [] = keiner.
func wing_spot(b: Building) -> Array:
	growing = b
	var out := []
	var spots := []
	for q in b.parts():
		var r := 10.0 if b.is_field() else 8.0
		spots.append_array(range(-20, 21).map(func(i): return q.position + Vector3(i * 0.5, 0, 0)) if BuildingData.AT_WALL.has(b.kind)
				else Hex.centers_in(q.position.x - r, q.position.z - r, q.position.x + r, q.position.z + r))
	spots.sort_custom(func(x, y): return x.distance_squared_to(b.position) < y.distance_squared_to(b.position))
	var seen := {}
	for c in spots:
		var at := place(b.kind, c)
		if seen.has(at):
			continue
		seen[at] = true
		if _ground_blocker(at[0], b.kind, at[1]) == "":
			out = at
			break
	growing = null
	return out


func add_wing(b: Building, pos: Vector3, fx: bool) -> void:
	_pay(grow_cost(b, false))
	b.add_wing(pos, fx)
	_grew(b, "a new wing")


func add_floor(b: Building) -> void:
	_pay(grow_cost(b, true))
	b.add_floor(b.next_floor())
	_grew(b, "another floor")


func _grew(b: Building, what: String) -> void:
	Run.count("built")
	fort.paths.hex_dirty = true
	_used_dirty = true
	fort.get_tree().call_group("forest", "clear_buildings")
	fort.hearth.fire("kette", b.work_spot())
	if b.kind == "cemetery":
		fort.life._update_graves()
	if b.is_stall():
		fort.livestock.house_animals()
	b.wanted = b.capacity()
	fort.labor._assign_jobs()
	fort.message.emit("%s grows: %s%s" % [b.display_name(), what, ", %d jobs now" % b.capacity() if b.capacity() > 0 else ""])


## Steht ein Flügel von growing bei p nah genug an seinem Betrieb? (Häuser Wand an Wand: quarter.gd)
func _near_works(kind: String, p: Vector3, fx: bool) -> bool:
	var size := func(a: Array) -> Rect2: return Rect2(a[0], a[1], a[2] - a[0], a[3] - a[1])
	var mine: Rect2 = size.call(BuildingData.plot_rect(kind, p, fx))
	return kind in BuildingData.JOINS or growing.parts().any(func(q):
		if growing.is_field() or BuildingData.is_outwork(kind):
			return q.position.distance_to(p) < 2.0 * Config.yard_reach + 2.5
		var g := Quarter.gap(mine, size.call(BuildingData.plot_rect(kind, q.position, q.faces)))
		return maxf(g.x, g.y) < 2.5)


## Vierte Stufe: einen der zwei Wege gehen (Gebäude-Menü).
func ascend(b: Node3D, way: String) -> void:
	for g in Config.path_cost:
		fort.add_good(g, -float(Config.path_cost[g]))
	Run.count("built")
	b.ascend(way)
	fort.hearth.fire("kette", b.work_spot())


## Eine Stufe verbessern (sofort, bezahlt mit Holz aus dem Lager).
func build(b: Node3D) -> void:
	if not can_build(b):
		return
	var c: int = improve_wood(b)
	fort.wood -= c
	var extra := improve_extra(b)
	for g in extra:
		fort.add_good(g, -float(extra[g]))
	Run.count("built")   # 19.12. Ahnengruft (Bauen und Ausbauen)
	b.improve()
	fort.hearth.fire("kette", b.work_spot())
	if b.kind == "cemetery":
		fort.life._update_graves()   # die Gräber ziehen auf den Friedhof
	b.wanted = b.capacity()   # neue Plätze: freie Bewohner rücken automatisch nach
	fort.labor._assign_jobs()
	if b.level == 1:
		fort.message.emit("%s built (−%d wood)" % [b.display_name(), c])
	elif b.kind == "kitchen" and b.level == 2:
		fort.message.emit("The Cookfire is now a Tavern – meals are eaten here (−%d wood)" % c)
	elif b.kind == "workshop" and b.level == 2:
		fort.message.emit("The Workshop is now a Smithy: tools, weapons and armor are made here (−%d wood, %s)" % [
				c, BuildingData.cost_text(extra)])
	elif b.kind == "house":
		fort.message.emit("The house %s (%s)" % ["has an upper floor: room for %d" % b.home.places() if b.level == 2 else "is timber-framed now",
				improve_cost_text_paid(c, extra)])
	elif b.kind == "bakery" and b.level == 2:
		fort.message.emit("The Bakery now has a mill: grain → flour → bread, faster and more (%s)" % improve_cost_text_paid(c, extra))
	else:
		fort.message.emit("%s at level %d (−%d wood)" % [b.display_name(), b.level, c])


## „−4 Holz, −4 Stein“
static func improve_cost_text_paid(w: int, extra: Dictionary) -> String:
	var parts := []
	if w > 0:
		parts.append("−%d wood" % w)
	for g in extra:
		parts.append("−%d %s" % [extra[g], Goods.name_of(g)])
	return ", ".join(parts)


# --- Bauen (Etappe 4 der Mauer): Raster, Baustellen ---------------------------

const GRID := 2.0                  # Rasterfeld 2 × 2 m
const BUILD_MIN := Vector2(-64, -10)   # Baugebiet hinter der Mauer (x, z; 49. Chat, Max: mehr Bauplätze, vorher ±46) …
const BUILD_MAX := Vector2(64, 74)     # … bis zum Südrand (49. Chat: 30 m tiefer, vorher z = 44)


const BROOK := [39.6, -10.5, 42.4, 77.0]   # der Bach an der Ostseite (Etappe 9, world.STREAM_X)
## Natur im Lager: hier wird nichts gebaut (x0, z0, x1, z1)
const NATURE_AREAS := [
	[-29.5, 31.0, 29.5, 42.0],     # der Hain im Lager (55. Chat: 35 m näher ans Feuer)
	BROOK,
	[-42.8, 2.2, -39.2, 5.8],      # die Solequelle an der Westseite (world.SOLE_POS)


]


## Kern des Dorfs – hier baut niemand (55. Chat, Max: Gebäude bis 2–3 m ans Feuer): rund ums Lagerfeuer
## (Config.fire_clear), die Lichtung vor dem Tor (Lanes.CLEARING), rechts neben dem Tor Lagerplatz und Torverstärkung, links der
## Übungsplatz. [Mitte, Halbmesser, Grund]
const CORE_AREAS := [[Fortress.STOCKPILE_POS, 3.5, "this is the stockpile"], [Defense.GATEWORK_POS, 2.8, "this is the gate square"],
		[Fortress.TRAINING_POS, 3.5, "this is the training ground"]]


## Viertel (60. Chat, nur als Anzeige beim Setzen): Name, Fläche [x0, z0, x1, z1], Lage in Worten, Gebäudearten.
const DISTRICTS := [
	["Housing", [-64, -10.5, 0, 26], "west of the gate path", ["house", "kitchen", "infirmary"]],
	["Crafts", [0, -10.5, 40, 26], "east of the gate path", ["woodcutter", "gatherer", "quarry", "mine", "workshop",
			"sawmill", "charcoal", "smithy"]],
	["Farmsteads", [-32, 26, 40, 74], "south of the fire", ["farm", "stall", "cattle", "pigsty", "henhouse", "sheepfold", "bakery",
			"herbgarden", "ashcatcher"]],
	["Monastery", [-64, 26, -32, 74], "in the southwest", ["altar", "cemetery"]],


]
var placing := ""                  # 60. Chat: Gebäudeart, die gerade im Baumenü gesetzt wird ("" = keine)


## Viertel einer Gebäudeart ([] = passt überall).
static func district_of(kind: String) -> Array:
	for d in DISTRICTS:
		if d[3].has(kind):
			return d
	return []


## Alle gesperrten Flächen: Natur, Gebäude und Baustellen (Haupthaus).
func blocked_areas() -> Array:
	var out: Array = NATURE_AREAS.duplicate()
	for b in parts():
		out.append(b.rect())
	return out


## 34. Chat: Ist der Boden hier frei für Ausstattung (im Lager, keine Natur, keine Torverstärkung)? m = Abstand.
func is_free_ground(p: Vector3, m := 0.0) -> bool:
	var lp := p - fort.global_position
	if lp.x < BUILD_MIN.x + m or lp.x > BUILD_MAX.x - m or lp.z > BUILD_MAX.y - m or lp.z < Hex.WALL_IN + m:
		return false
	var list: Array = NATURE_AREAS.duplicate()
	for b in fort.buildings:
		if b.kind == "gatework":
			list.append(b.rect())
	for a in list:
		if lp.x > a[0] - m and lp.x < a[2] + m and lp.z > a[1] - m and lp.z < a[3] + m:
			return false
	return true


## Warum die kleine Wabe c zum Kern gehört ("" = nicht).
static func core_reason(c: Vector3) -> String:
	if Vector2(c.x - Fortress.FIRE_POS.x, c.z - Fortress.FIRE_POS.z).length() < Config.fire_clear:
		return "too close to the campfire"
	if Lanes.dist(c.x, c.z) < Config.street_clear:
		return "a village path runs here"
	for a in CORE_AREAS:
		if Vector2(c.x - a[0].x, c.z - a[0].z).length() < a[1]:
			return a[2]
	if Vector2(c.x, c.z).distance_to(Lanes.CLEARING) < Lanes.CLEARING_R:
		return "the clearing at the gate stays open"
	return ""


## Würde ein Haus bei p im Bild den Weg vom Tor zum Feuer oder das Feuer selbst verdecken?
static func _hides_way(p: Vector3) -> bool:
	for i in 13:
		var d := p - Vector3(0, 0, -10.0).lerp(Fortress.FIRE_POS, i / 12.0)
		var front := (d.x + d.z) * 0.7071
		if front > 0.0 and front < 9.0 and absf(d.x - d.z) * 0.7071 < (3.8 if i == 12 else 2.6):
			return true
	return false


## Wächst dort, wo die Mauern hinkommen, ein Pilzbeet?
func _on_beds(p: Vector3, fx: bool) -> bool:
	var w := BuildingData.walls(p, fx).grow(0.6)
	return fort.buildings.any(func(b): return b != moving and b != growing and b.beds.any(func(q): return w.has_point(Vector2(q.position.x + b.position.x, q.position.z + b.position.z))))


## 55. Chat: welche kleine Wabe welches Gebäude (oder welche Baustelle) belegt – Schlüssel Hex.key.
var _used := {}
var _used_dirty := true


## Welches Gebäude belegt die Wabe mit der Mitte c? null = keins.
func hex_owner(c: Vector3) -> Node3D:
	if _used_dirty:
		_used_dirty = false
		_used.clear()
		for b in parts():
			if b.kind != "gatework" and Hex.is_inside(b.position):
				for h in BuildingData.plot_hexes(b.kind, b.position, b.faces):
					_used[Hex.key(h)] = b
	return _used.get(Hex.key(c))


## Steht p auf dem Platz eines Gebäudes im Dorf? Bei der Försterei nur im Haus – ihre Bäume stehen auf ihrem Platz.
func on_building(p: Vector3) -> bool:
	var o := hex_owner(Hex.center(p))
	if o == null or not Hex.is_inside(p):
		return false
	var a: Array = o.rect()
	return o.kind != "woodcutter" or (p.x > a[0] and p.x < a[2] and p.z > a[1] and p.z < a[3])


## Wo ein Gebäude bei p steht: mitten auf einer (kleinen) Wabe, drinnen wie draußen (55. Chat). Mine und Steinbruch
## gleiten an der Mauer entlang, in halben Metern: so passen sie Wand an Wand (30.12.).
func place_pos(kind: String, p: Vector3) -> Vector3:
	if BuildingData.AT_WALL.has(kind):
		return Vector3(snappedf(p.x, 0.5), 0, Hex.WALL_IN + Hex.height() * 1.5)
	return Hex.center(p)


## Platz und Blickrichtung eines neuen Gebäudes an der Stelle p als [Lage, Tür nach +x]. Häuser rasten Wand an Wand oder mit
## einem Durchgang an ihren Nachbarn ein (Quarter); turned: Tür lieber zur anderen Seite.
func place(kind: String, p: Vector3, turned := false) -> Array:
	var c := place_pos(kind, p)
	var fx := BuildingData.faces_x(kind, c) != (turned and BuildingData.is_slim(kind))
	if not kind in BuildingData.JOINS:
		return [c, moving.faces if moving and not moving.wings.is_empty() else fx]
	for f in [moving.faces] if moving and not moving.wings.is_empty() else [fx, not fx]:   # mit Flügeln bleibt er, wie er ist
		var h := BuildingData.walls(Vector3.ZERO, f).size / 2.0
		var spots := [[c.distance_to(p) + 0.6, c]]
		for o in quarter.plots():
			var r: Rect2 = o[0].grow_individual(h.x, h.y, h.x, h.y)   # Mitte auf dem Rand = Wand an Wand
			if not o[3] or growing and not o[2] in growing.parts() or not r.grow(Quarter.GATE + 2.0).has_point(Vector2(p.x, p.z)):
				continue
			for g in [0.0] if growing else [0.0, Quarter.GATE]:
				for k in 2:
					var at := [o[0].position[1 - k] + h[1 - k], o[0].end[1 - k] - h[1 - k]]     # vorn oder hinten bündig
					if g == 0.0:
						at.append_array([r.position[1 - k] + Quarter.CORNER, r.end[1 - k] - Quarter.CORNER])   # nur über Eck
					for e in [r.position[k] - g, r.end[k] + g]:
						for q in at:
							var v := Vector2()
							v[k] = e
							v[1 - k] = q
							spots.append([v.distance_to(Vector2(p.x, p.z)), Vector3(v.x, 0, v.y)])
		spots = spots.filter(func(x): return x[0] < 2.6)
		spots.sort_custom(func(a, b): return a[0] < b[0])
		for x in spots:
			if _ground_blocker(x[1], kind, f) == "":
				return [x[1], f]
	return [c, moving.faces if moving and not moving.wings.is_empty() else fx]


## Darf an diesem Haus ein Garten angelegt werden? (gebaut, noch keiner, und die Fläche daneben ist frei)
func garden_allowed(h: Node3D) -> bool:
	return h != null and not h.garden and h.get_parent().tower == Vector2.INF   # neben der Tür


# --- Feste Gebäude (Wunsch Max): Bewohner laufen nicht mehr hindurch ----------------------
var _solid: Array = []             # [x0, z0, x1, z1] der festen Häuser (Felder, Wiesen, Gärten, Grube nicht)


func _update_solid() -> void:
	_solid.clear()
	var m := 0.3                     # so viel Abstand halten sie zur Wand
	for b in parts():
		if not b.built or b.kind == "festground":
			continue   # darüber kann man laufen
		var fp: Vector2 = b.footprint() / 2.0
		var p: Vector3 = b.position
		_solid.append([p.x - fp.x - m, p.z - fp.y - m, p.x + fp.x + m, p.z + fp.y + m])
	for w in quarter.walls:
		_solid.append([w[0] - m, w[1] - m, w[2] + m, w[3] + m])
	quarter.refresh()


static func _inside(p: Vector3, r: Array) -> bool:
	return p.x > r[0] and p.x < r[2] and p.z > r[1] and p.z < r[3]


## Schritt eines Bewohners anpassen: Läuft er in ein Haus, geht er an der Wand entlang außen herum
## (zur Ecke, die näher am Ziel liegt). Liegt das Ziel im Haus (Schlafplatz, Unterstand) oder steht er
## schon darin, darf er durch.
func avoid(from: Vector3, target: Vector3, step: Vector3) -> Vector3:
	if _solid.is_empty():
		return step
	var o := fort.global_position
	var pos := from - o
	var tgt := target - o
	var np := pos + step
	var len := step.length()
	for r in _solid:
		if not _inside(np, r) or _inside(tgt, r) or _inside(pos, r):
			continue
		if pos.x <= r[0] or pos.x >= r[2]:
			# kommt von links/rechts: an der Wand entlang in z
			var dz := signf(step.z) if absf(step.z) > len * 0.15 else (1.0 if tgt.z > (r[1] + r[3]) / 2.0 else -1.0)
			step = Vector3(0, 0, dz * len)
		else:
			var dx := signf(step.x) if absf(step.x) > len * 0.15 else (1.0 if tgt.x > (r[0] + r[2]) / 2.0 else -1.0)
			step = Vector3(dx * len, 0, 0)
		np = pos + step
	return step


## Baugebiet draußen vor der Mauer (nur Fischerhütte), alles andere steht im Lager.
const OUTPOST_MIN := Vector2(-45, -110)   # 21. Chat: größere Karte (vorher (-28, -70) … (28, -17))
const OUTPOST_MAX := Vector2(45, -17)


## Fischerhütte: direkt am Bach, am Westufer – im Lager (30.12., Max) oder draußen vor der Mauer.
func _brook_blocker(p: Vector3) -> String:
	var bank := ZoneDefs.stream_nearest(p)
	var d := bank.distance_to(p)
	if d > 3.6 or p.x > bank.x:
		return "must be right by the brook (east edge, near bank)"
	if d < 2.0:
		return "too close to the water"
	for b in parts():
		if BuildingData.is_outwork(b.kind) and b.position.distance_to(p) < (3.6 if growing and b in growing.parts() else Config.outwork_gap):
			return "too close to %s" % b.display_name()
	return ""


## Draußen vor der Mauer: im Gebiet, und nichts steht im Weg.
func _outside_blocker(p: Vector3) -> String:
	if p.x < OUTPOST_MIN.x or p.x > OUTPOST_MAX.x or p.z < OUTPOST_MIN.y or p.z > OUTPOST_MAX.y:
		return "too close to the wall or too far away"
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.6, 2.0, 2.4)
	q.shape = box
	q.transform = Transform3D(Basis(), p + Vector3(0, 1.0, 0))
	q.collision_mask = 1
	if not fort.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return "a tree or rock is here"
	return ""


## Darf hier ein neues Gebäude stehen (fx = Tür nach +x)? "" = ja, sonst der Grund.
const FELL_FIRST := "fell the trees on this spot first"


func place_blocker(p: Vector3, kind: String, fx: bool) -> String:
	if moving:                     # steht schon, kostet nichts; seine Flügel kommen mit
		for q in moving.parts():
			var why := _ground_blocker(p + q.position - moving.position, kind, fx if q == moving else q.faces)
			if why != "":
				return why + (" (one of its wings)" if q != moving else "")
		return ""
	if growing:
		var no := grow_blocker(growing, false)
		return no if no != "" else _ground_blocker(p, kind, fx)
	if taken(kind):
		return "it already stands, let it grow instead"
	if not fort.growth.kind_unlocked(kind):
		return fort.growth.kind_needs_text(kind)
	var miss := fort.missing_text(BuildingData.kind_cost(kind), true)
	return miss if miss != "" else _ground_blocker(p, kind, fx)


func _ground_blocker(p: Vector3, kind: String, fx: bool) -> String:
	if growing and not _near_works(kind, p, fx):
		return "a wing must stand right beside its works"
	var by_brook := BuildingData.is_outwork(kind)
	if by_brook:
		var wet := _brook_blocker(p)
		if wet != "" or not Hex.is_inside(p):
			return wet if wet != "" else _outside_blocker(p)
	if not Hex.is_inside(p) or p.z < Hex.WALL_IN:
		return "only in the village behind the wall"
	# 55. Chat: das Gebäude belegt mehrere kleine Waben (Plätze dürfen aneinanderstoßen, fest sind nur die Mauern)
	var plot := BuildingData.plot_hexes(kind, p, fx)
	for c in plot:
		var why := core_reason(c)
		if why != "":
			return why
		if c.z < Hex.WALL_IN + 0.5 or not is_free_ground(c, 0.0) and not (by_brook and c.x > BROOK[0]):
			return "no room here (wall, camp edge, grove or brook)"
		var o := hex_owner(c)
		if o != null and not (BuildingData.is_slim(kind) and BuildingData.is_slim(o.kind)):   # schmale Häuser: quarter.gd
			return "already here: %s" % o.display_name()
	if BuildingData.AT_WALL.has(kind) and BuildingData.plot_rect(kind, p, fx)[1] > Hex.WALL_IN + 1.0:
		return "%s must be right at the wall (in the rock below)" % ("the mine" if kind == "mine" else "the quarry")
	if BuildingData.is_slim(kind) and _hides_way(p):
		return "this would hide the way from the gate to the fire"
	if _on_beds(p, fx):
		return "mushroom beds grow here"
	var lane := quarter.blocker(kind, p, fx)
	if lane == "" and not fort.get_tree().get_first_node_in_group("forest").trees_on(plot).is_empty():
		return FELL_FIRST
	return lane


## Baustelle anlegen (Material bringen die Träger). faces: Tür nach +x, ohne Angabe wie BuildingData.faces_x.
func add_site(kind: String, pos: Vector3, faces: Variant = null) -> Node3D:
	var b := Node3D.new()
	b.set_script(Building)
	b.kind = kind
	b.name = "%s_%d" % [kind, Time.get_ticks_usec() % 1000000]
	b.position = pos
	b.faces = BuildingData.faces_x(kind, pos) if faces == null else faces
	fort.add_child(b)
	fort.buildings.append(b)
	if fort.paths:
		fort.paths.hex_dirty = true       # 34. Chat: Waben belegt – Wegsuche nimmt die Wege dazwischen
	_used_dirty = true
	quarter.refresh()
	fort.get_tree().call_group("forest", "clear_buildings")   # Stümpfe und Setzlinge auf dem Platz sind weg
	return b


## Verlassenes Gebäude zum Start eines Laufs (Run.LAGEN "ruins"), so nah an p wie möglich: fertig oder halb gebaut, das Material
## liegt schon da.
func add_ruin(kind: String, p: Vector3, done: bool) -> void:
	if taken(kind):
		return
	var spots := Hex.centers_in(p.x - 16, p.z - 16, p.x + 16, p.z + 16)
	spots.sort_custom(func(a, b): return a.distance_squared_to(p) < b.distance_squared_to(p))
	for c in spots:
		var at := place(kind, c)
		if _ground_blocker(at[0], kind, at[1]) != "":
			continue
		var b := add_site(kind, at[0], at[1])
		if done:
			b.improve()
			b.wanted = b.capacity()
		else:
			for g in b.build_cost():
				b.input[g] = float(b.build_cost()[g])
			b.add_work(b.site_seconds() * 0.5)
		return


# --- Versetzen (30.12., Max: „Ich kenne mich irgendwann gar nicht mehr aus“) ----------------------------------------
var moving: Building               # wird gerade im Baumenü versetzt: Sein alter Platz zählt als frei


func set_moving(b: Building) -> void:
	moving = b
	_used_dirty = true


func can_move(b: Building) -> bool:
	return b.built and b._rise == null and not b.kind in ["gatework", "festground"]


## Fertiges Gebäude abbauen; am neuen Platz bauen es freie Bewohner in kurzer Zeit wieder auf (Building.settle).
func move(b: Building, pos: Vector3, faces: bool) -> void:
	set_moving(null)
	for r in fort.residents:
		if r._carry.get("from") == b or r._carry.get("to") == b:
			r.haul.drop_carry()        # was er trägt, kommt ins Lager
			r.haul._after_carry()
		if r.routine._seat_b == b:
			r._stand_up()
	for w in b.wings:
		w.position += pos - b.position
	b.position = pos
	b.faces = faces
	_used_dirty = true
	b.take_down()
	fort.paths.hex_dirty = true
	fort.get_tree().call_group("forest", "clear_buildings")
	fort.labor._assign_jobs()
	fort.message.emit("%s is being moved – level and stock stay" % b.display_name())


## Baustelle aufgeben: das schon gebrachte Material kommt zurück ins Lager.
func cancel_site(b: Node3D) -> void:
	if b.built or b.level > 0 or not fort.buildings.has(b):
		return
	for g in b.input:
		fort.add_good(g, b.input[g])
	_drop_building(b)
	fort.message.emit("Site %s abandoned – the materials are back in storage." % b.display_name())


## Gebäude bzw. Baustelle ganz entfernen.
func _drop_building(b: Node3D) -> void:
	fort.buildings.erase(b)
	fort.ways.erase(b.kind + "_" + b.path)
	for r in fort.residents:
		r.haul.leave_site(b)
	if fort.paths:
		fort.paths.hex_dirty = true
	_used_dirty = true
	b.queue_free()


func sites() -> Array:
	return fort.buildings.filter(func(b): return not b.built)


## Wie viele Hände brauchen die Baustellen gerade im Lager? (Bauleute + Träger, wenn Material fehlt)
func site_hands_needed() -> int:
	var n := 0
	var carry := false
	for b in fort.buildings:
		if b.built:
			continue
		if b.has_site_work():
			n += maxi(Config.builders_per_site - b.builders.size(), 0)
		if not b.materials_complete() and _site_can_get(b):
			carry = true
	n += Config.site_carriers if carry else 0
	if fort.labor.rush != "":
		return mini(n, 1)               # Eile: sammeln geht vor, einer bleibt für die Baustellen
	return n


## Liegt im Lager etwas, das die Baustelle noch braucht?
func _site_can_get(b: Node3D) -> bool:
	for g in b.build_cost():
		if b.site_missing(g) >= 1.0 and (fort.spendable("wood") >= 1 if g == "holz" else fort.amount(g) >= 1.0):
			return true
	return false


## Bauleute: Freie Bewohner im Lager gehen zu Baustellen, deren Material vollständig ist.
func _builder_step() -> void:
	for b in fort.buildings:
		if b.built or not b.has_site_work():
			continue
		b.builders = b.builders.filter(func(w): return is_instance_valid(w) and w.haul.building_site() == b)
		while b.builders.size() < Config.builders_per_site:
			var best: Node3D = null
			var best_d := INF
			for r in fort.residents:
				if not _site_hand(r) or r.haul.building_site() != null or r.haul.is_carrying():
					continue
				var d: float = r.global_position.distance_squared_to(b.global_position)
				if d < best_d:
					best_d = d
					best = r
			if best == null:
				return
			best.haul.start_build(b)
			b.builders.append(best)
			b.update_label()


## Ein Bewohner hat an der Baustelle gearbeitet (Sekunden). Fertig -> Gebäude steht.
func site_work(b: Node3D, amount: float) -> void:
	fort.crafting.wear_tools(amount / maxf(b.site_seconds(), 1.0) * 4.0)   # ein Bau nutzt so viel ab wie 4 Einheiten Arbeit
	if not b.add_work(amount):
		return
	for r in fort.residents:
		r.haul.leave_site(b)
	if b.kind == "gatework":
		fort.defense._finish_gatework(b)
		return
	var again: bool = b.level > 0
	if again:
		b.settle()
		var crew: Array[Node3D] = []   # seine Leute kommen zurück, auch wenn sie inzwischen woanders helfen
		for r in fort.residents:
			if b.last_workers.has(r):
				crew.append(r)
				for o in fort.buildings:
					o.workers.erase(r)
		b.set_workers(crew)
	else:
		Run.count("built")
		b.improve()
		b.wanted = b.capacity()
	if b.kind == "cemetery":
		fort.life._update_graves()   # die Gräber ziehen auf den Friedhof
	if b.is_stall():
		fort.livestock.house_animals()
	fort.labor._assign_jobs()
	fort.hearth.fire("kette", b.work_spot())
	Sfx.play_at("gate", b.global_position, 0.0, 0.0)
	fort.message.emit("%s %s" % [b.display_name(), "stands again" if again else "finished"] + (" – choose the animals in the building menu" if b.kind == "stall" else ""))


## 16.12. (Max): Der fertige Stall bekommt seine Tierart (Gebäude-Menü).
func choose_stall(b: Node3D, k: String) -> void:
	if taken(k):
		return
	b.change_kind(k)
	b.wanted = b.capacity()
	fort.livestock.house_animals()
	fort.labor._assign_jobs()
	fort.message.emit("The stall becomes a %s" % b.display_name())


# --- Umbauen statt neu bauen (16.12., Max): Kräutergarten → Obstgarten, Lagerfeuer → Festplatz ---------------
const FEST_POS := Fortress.FIRE_POS + Vector3(-4.0, 0, 4.0)   # der Festplatz liegt links neben dem Feuer (in Spielsicht)
const CONVERT_HINT := {"festground": " (upgrade at the hearth)"}


## Was der Umbau kostet: die Baukosten der neuen Art, je Stufe einmal.
func convert_cost(to: String, lvl := 1) -> Dictionary:
	var d := BuildingData.kind_cost(to)
	for g in d:
		d[g] *= lvl
	return d


## Warum geht der Umbau (noch) nicht? "" = es geht.
func convert_blocker(to: String, lvl := 1) -> String:
	if not fort.growth.kind_unlocked(to):
		return "%s %s" % [BuildingData.NAMES[to], fort.growth.kind_needs_text(to)]
	if to == "festground":
		for h in BuildingData.plot_hexes(to, FEST_POS, BuildingData.faces_x(to, FEST_POS)):
			if hex_owner(h) != null:
				return "Already next to the fire: %s" % hex_owner(h).display_name()
	return fort.missing_text(convert_cost(to, lvl))


func _pay(c: Dictionary) -> void:
	for g in c:
		if g == "holz":
			fort.wood -= c[g]
		else:
			fort.add_good(g, -float(c[g]))


## Das Lagerfeuer wird zum Festplatz ausgebaut (sofort, bezahlt aus dem Lager) – er steht dann neben dem Feuer.
func fire_to_fest() -> void:
	if fort._has_built("festground") or convert_blocker("festground") != "":
		return
	_pay(convert_cost("festground"))
	add_site("festground", FEST_POS).improve()
	fort.message.emit("The campfire is now a Feast Ground – hold the village feast in the Feast Ground's menu")
