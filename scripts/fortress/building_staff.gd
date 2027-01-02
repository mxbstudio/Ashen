## Arbeitende eines Gebäudes (aus building.gd ausgelagert, 20.12.): Rollen und ihre Boni, Arbeitsplätze und
## Animationen am Gebäude, Sitzplätze im Wirtshaus. me = das Gebäude.
class_name BuildingStaff
extends RefCounted

var me: Building


func _init(host: Building) -> void:
	me = host


## 56. Chat (Max: „Rollen statt mehr vom Gleichen“): Platz 1–2 machen die Hauptarbeit, ab Platz 3 Helfer mit eigener
## Wirkung (die Reihenfolge der Einteilung zählt). [Hauptarbeit, Helfer Platz 3, Helfer Platz 4];
## Helfer = [Name, Wirkung, Wert, Animation, Werkzeug, Text]. Wirkungen (helper()):
## speed = Arbeit +Wert · yield = +Wert Ware je hergestellter · save = Holz-Zutat −Wert · regrow = Bäume/Pilze wachsen
## Wert× schneller (pflanzt auch schon vor der Försterei) · grow = Felder wachsen +Wert schneller · mill = Mühle Wert×
## schneller · mood = Stimmung beim Essen +Wert · learn = arbeitet halb mit, lernt Wert× schneller ·
## slaughter = +1 Fleisch und Haut je geschlachtetem Tier.
const ROLES := {
	"woodcutter": ["Woodcutter", ["Planter", "regrow", 2.0, "Farm_PlantSeed", "", "replants, trees grow twice as fast"],
			["Splitter", "yield", 0.25, "TreeChopping", "axt", "+25 % wood"]],
	"gatherer": ["Gatherer", ["Mushroom Keeper", "regrow", 2.0, "Farm_Watering", "", "Mushrooms regrow twice as fast"],
			["Sorter", "yield", 0.25, "PickUp_Table", "", "+25 % mushrooms"]],
	"farm": ["Farmer", ["Farmhand", "grow", 0.25, "Push", "", "plows, grain grows 25 % faster"],
			["Thresher", "yield", 0.34, "PickUp_Table", "", "+1 grain per grid field"]],
	"kitchen": ["Cook", ["Kitchen Hand", "speed", 0.3, "Chest_Open", "", "cooks 30 % faster"],
			["Innkeeper", "mood", 3.0, "Interact", "", "+3 mood when eating"]],
	"bakery": ["Baker", ["Miller", "mill", 2.0, "Push", "", "Mill grinds twice as fast"],
			["Stoker", "save", 0.34, "Fixing_Kneeling", "", "a third less wood"]],
	"sawmill": ["Sawyer", ["Cutter", "yield", 0.17, "Fixing_Kneeling", "hammer", "+1 plank per 3 wood"]],
	"charcoal": ["Charcoal Burner", ["Kiln Keeper", "save", 0.25, "Interact", "", "a quarter less wood"]],
	"mine": ["Hewer", ["Hauler", "speed", 0.3, "Push", "", "+30 % ore"]],
	"workshop": ["Smith", ["Striker", "speed", 0.5, "TreeChopping", "hammer", "50 % faster"],
			["Apprentice", "learn", 2.0, "Fixing_Kneeling", "hammer", "helps at half pace, learns twice as fast"]],
	"smithy": ["Smith", ["Striker", "speed", 0.5, "TreeChopping", "hammer", "50 % faster"],
			["Apprentice", "learn", 2.0, "Fixing_Kneeling", "hammer", "helps at half pace, learns twice as fast"]],
	"quarry": ["Quarryman", ["Stonemason", "yield", 0.25, "Fixing_Kneeling", "hammer", "every 4th stone doubled"]],
	"herbgarden": ["Gardener", ["Dryer", "yield", 0.5, "PickUp_Table", "", "+1 herb per harvest"]],
	"ashcatcher": ["Ash Gatherer", ["Sifter", "yield", 0.5, "PickUp_Table", "", "+1 ash every second emptying"]],
	"fisherhut": ["Fisher", ["Net Mender", "speed", 0.25, "Fixing_Kneeling", "", "+25 % fish"]],
	"cattle": ["Herder", ["Milker", "speed", 0.3, "Farm_Harvest", "", "+30 % milk"],
			["Butcher", "slaughter", 1.0, "Fixing_Kneeling", "", "+1 meat and hide per animal"]],
	"pigsty": ["Herder", ["Feeder", "speed", 0.3, "Farm_Harvest", "", "ready for slaughter 30 % sooner"],
			["Butcher", "slaughter", 1.0, "Fixing_Kneeling", "", "+1 meat and hide per animal"]],
	"henhouse": ["Hen Keeper", ["Egg Collector", "speed", 0.3, "Farm_Harvest", "", "+30 % eggs"]],
	"sheepfold": ["Shepherd", ["Shearer", "speed", 0.3, "Farm_Harvest", "", "+30 % cloth"],
			["Butcher", "slaughter", 1.0, "Fixing_Kneeling", "", "+1 meat and hide per animal"]],


}
var _roles_on: Array = []          # Wirkungen der Helfer, die gerade arbeiten (aus _advance, jede Sekunde)
var _extra := 0.0                  # angefangene Zusatz-Ware (yield)


## Platz-Nr. eines Bewohners (0, 1 = Hauptarbeit, ab 2 Helfer; Ställe ab 1).
func role_index(w: Node3D) -> int:
	return me.workers.find(w)


## Plätze mit Hauptarbeit (Ställe: nur der Hirte).
func _mains() -> int:
	return 1 if me.is_stall() else 2


## Helfer-Rolle zu Platz i ([] = Hauptarbeit).
func _role(i: int) -> Array:
	var r: Array = ROLES.get(me.kind, [])
	var k := i - _mains() + 1
	return r[k] if k >= 1 and k < r.size() else []


func role_name(w: Node3D) -> String:
	if not ROLES.has(me.kind):
		return ""
	var r := _role(role_index(w))
	return r[0] if not r.is_empty() else ROLES[me.kind][0]


## Wert der Helfer-Wirkung, wenn der Helfer gerade arbeitet, sonst 0.
func helper(effect: String) -> float:
	for r in _roles_on:
		if r[1] == effect:
			return r[2]
	return 0.0


## Die Plätze als Text, z. B. „Holzfäller ×2 · Pflanzer · Spalter“ (Bewohner-Menü).
func roles_text(l := -1) -> String:
	if not ROLES.has(me.kind):
		return ""
	var n := me.capacity(l)
	var parts := ["%s ×%d" % [ROLES[me.kind][0], mini(n, _mains())] if mini(n, _mains()) > 1 else ROLES[me.kind][0]]
	for i in range(_mains(), n):
		var r := _role(i)
		if not r.is_empty():
			parts.append(r[0])
	return " · ".join(parts)


## Neue Helfer-Rolle durch Stufe l (Verbessern-Knopf), sonst "".
func role_unlock_text(l: int) -> String:
	var out := []
	for i in range(me.capacity(l - 1), me.capacity(l)):
		var r := _role(i)
		if not r.is_empty():
			out.append("%s: %s" % [r[0], r[5]])
	return ("\nNew: " + ", ".join(out)) if not out.is_empty() else ""


## Arbeits-Animation am Gebäude [Animation, Werkzeug] – Helfer haben ihre eigene.
func work_anim(w: Node3D) -> Array:
	var r := _role(role_index(w))
	if not r.is_empty():
		return [r[3], r[4]]
	return me.farming.work_anim(w) if me.is_field() else WORK_ANIM[me.kind]


## Zusatz-Ware der Helfer („yield“): von n hergestellten Stück so viele mehr.
func _bonus(n: float) -> int:
	var y := helper("yield")
	if y <= 0.0 or n <= 0.0:
		return 0
	_extra += n * y
	var k := floori(_extra)
	_extra -= k
	return k


## 50. Chat (Max: man soll die Arbeiter am Gebäude arbeiten sehen): Arbeits-Animation (figur.gd WORK) und Werkzeug je Art.
const WORK_ANIM := {"woodcutter": ["TreeChopping", "axt"], "mine": ["TreeChopping", "hacke"],
		"quarry": ["TreeChopping", "hacke"], "smithy": ["TreeChopping", "hammer"],
		"workshop": ["Fixing_Kneeling", "hammer"], "sawmill": ["Fixing_Kneeling", "hammer"],
		"kitchen": ["PickUp_Table", ""], "bakery": ["PickUp_Table", ""], "charcoal": ["PickUp_Table", ""],
		"storehouse": ["Chest_Open", ""], "infirmary": ["Interact", ""],
		"gatherer": ["Farm_Weed", ""], "farm": ["Farm_Weed", ""], "herbgarden": ["Farm_Watering", ""], "ashcatcher": ["Chest_Open", ""],
		"henhouse": ["Farm_PlantSeed", ""], "cattle": ["Farm_Watering", ""], "pigsty": ["Farm_Watering", ""],
		"sheepfold": ["Farm_Watering", ""]}


## Der Flügel, in dem Platz i liegt: nach dem Haupthaus je Flügel Config.wing_jobs, dann die Geschosse (null = Haupthaus).
func _wing(i: int) -> Wing:
	var n := i - me.main_places()
	return me.wings[n / Config.wing_jobs] if n >= 0 and n < me.wings.size() * Config.wing_jobs else null


## Arbeitsplatz Nr. i draußen vor der Seite, die zur Kamera zeigt (Modell-Vorderseite +z, gespiegelt +x), damit
## man den Arbeiter sieht statt ihn hinter dem Gebäude zu verlieren. [Stelle, Blickwinkel, weg vom Haus]; Farm: am Beet.
## Der Erste steht am Arbeitsplatz, den das Modell mitbringt (Meta „arbeit“), falls es einen gibt.
func work_place(i: int) -> Array:
	var wing := _wing(i)
	var q: Node3D = wing if wing else me
	if wing:
		i = (i - me.main_places()) % Config.wing_jobs
	if me.is_field() and me.built and me.cell_count() > 0 and i < me.workers.size() and _role(i).is_empty():
		return me.farming.spot(me.workers[i])
	if i == 0 and is_instance_valid(q.look) and q.look.has_meta("work") and q.tower == Vector2.INF \
			and (wing == null or _free_for_work(me.get_parent(), q.look.get_meta("work")[0].global_position, wing)):
		var pr: Array = q.look.get_meta("work")
		var p: Vector3 = pr[0].global_position
		var d: Vector3 = pr[1].global_position - p
		var out := Vector3(p.x - q.global_position.x, 0, p.z - q.global_position.z).normalized()
		return [Vector3(p.x, 0, p.z), atan2(d.x, d.z), out]
	var c := q.global_position
	var fp: Vector2 = q.footprint() / 2.0
	var lo := Vector2(c.x, c.z) - fp
	var hi := Vector2(c.x, c.z) + fp
	var flip := false
	if is_instance_valid(q.look):
		var bb: AABB = q.look.global_transform * (q.look.get_child(0) as MeshInstance3D).get_aabb()
		lo = Vector2(bb.position.x, bb.position.z)
		hi = Vector2(bb.end.x, bb.end.z)
		flip = q.look.get_meta("flip")
	var side: float = [0.0, -1.5, 1.5, -3.0, 3.0][i % 5]
	var f := me.get_parent()
	for front_x in ([flip, not flip]):   # erst vor der Tür, sonst an der anderen Kameraseite
		var p := Vector3(c.x + side, 0, hi.y + 0.6) if not front_x else Vector3(hi.x + 0.6, 0, c.z + side)
		p.x = clampf(p.x, lo.x + 0.5, hi.x + 0.6)
		p.z = clampf(p.z, lo.y + 0.5, hi.y + 0.6)
		if f == null or not f is Fortress or _free_for_work(f, p, q):
			return [p, deg_to_rad(135.0) if not front_x else deg_to_rad(-45.0),   # seitlich zur Kamera, halb zum Haus
					Vector3.RIGHT if front_x else Vector3.BACK]                      # [2] = Richtung vom Haus weg
	return [work_spot_front(), 0.0, Vector3.BACK]


var seats: Array = []              # 52. Chat: Wirtshaus – Sitzplätze an den Tischen [Stelle, Blickwinkel]
var _seated := {}                  # Platz-Nr. → Bewohner


## Wirtshaus: Plätze auf den Bänken des Modells (Meta „sitze“) – Gäste setzen sich zum Essen und Trinken.
func _build_seats() -> void:
	seats.clear()
	_seated.clear()
	if not me.is_inn() or not is_instance_valid(me.look):
		return
	for pr in me.look.get_meta("seats", []):
		var d: Vector3 = pr[1].global_position - pr[0].global_position
		seats.append([Vector3(pr[0].global_position.x, 0, pr[0].global_position.z), atan2(d.x, d.z)])


## Mercy Ward: bis zu Config.ward_saves Sterbende am Tag überleben hier.
var _saved := [0, 0]               # [Tag, Zahl]

func take_in(r: Resident) -> bool:
	var f := me.get_parent() as Fortress
	if _saved[0] != f.day:
		_saved = [f.day, 0]
	if _saved[1] >= Config.ward_saves:
		return false
	_saved[1] += 1
	r.fall_sick(Config.day_length * Config.ward_share)
	f.message.emit("%s was dying. The Mercy Ward holds on (%d of %d today)" % [r.res_name, _saved[1], Config.ward_saves])
	return true


## Freies Krankenbett [Fußende, Kopfende]; sind alle belegt, das letzte.
func free_bed() -> Array:
	var out := []
	for pr in me.look.get_meta("beds"):
		out = pr.map(func(n): return n.global_position)
		if not me.get_parent().residents.any(func(r): return r._sickbed == out):
			break
	return out


## Freien Platz am Tisch nehmen (Nr., −1 = alles voll).
func take_seat(r: Node3D) -> int:
	for i in seats.size():
		var o: Variant = _seated.get(i)
		if o == null or not is_instance_valid(o) or o == r or o.routine._seat_b != me:
			_seated[i] = r
			return i
	return -1


func free_seat(r: Node3D) -> void:
	for i in _seated.keys():
		if _seated[i] == r:
			_seated.erase(i)


## 52. Chat (Max: Arbeitende besser ins Gebäude einbinden): Arbeitet er drinnen (unsichtbar)? Nur der Erste arbeitet
## draußen vor dem Haus, die anderen gehen durch die Tür hinein; Felder, Gärten und Ställe alle draußen.
func inside_work(r: Node3D) -> bool:
	var i := me.workers.find(r)
	if _wing(i) and (i - me.main_places()) % Config.wing_jobs == 0:
		return false                   # an jedem Flügel sieht man einen
	return WORK_ANIM.has(me.kind) and not String(WORK_ANIM[me.kind][0]).begins_with("Farm_") \
			and i >= 1 and _role(i).is_empty()   # 56. Chat: Helfer arbeiten sichtbar draußen


func _free_for_work(f: Node3D, p: Vector3, q: Node3D) -> bool:
	if not f.construction.is_free_ground(p, 0.5):
		return false
	var lp := p - f.global_position
	var mine: Array = q.rect()
	for a in f.construction.blocked_areas():
		if a != mine and lp.x > a[0] - 0.4 and lp.x < a[2] + 0.4 and lp.z > a[1] - 0.4 and lp.z < a[3] + 0.4:
			return false
	return true


## Vor der Tür, sonst vor dem Gebäude Richtung Feuer.
func work_spot_front() -> Vector3:
	if me.kind in BuildingData.JOINS and Hex.is_inside(me.position):
		return me.get_parent().global_position + me.door
	var to_center := -me.global_position
	to_center.y = 0
	var d := to_center.normalized()
	var hs := me.footprint()
	var extent := absf(d.x) * hs.x / 2.0 + absf(d.z) * hs.y / 2.0   # so weit reicht das Haus in diese Richtung
	return me.global_position + d * maxf(2.4, extent + 0.7)
