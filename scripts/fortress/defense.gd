## Verteidigung des Dorfs (aus fortress.gd ausgelagert, 20.12.): Pfeile und Bögen, Tor ausbauen, Schützensteg,
## Wachen, Sturmglocke, Bewohner bei Belagerung auf den Steg. fort = die Festung.
class_name Defense
extends RefCounted

const ArrowScript := preload("res://scripts/arrow.gd")
const ArrowPileScript := preload("res://scripts/fortress/arrow_pile.gd")

var fort: Fortress   # die Festung


func _init(host: Fortress) -> void:
	fort = host


# --- Pfeile (Wunsch Max, neunter Chat) -------------------------------------------------------

## Sind Pfeile im Lager? Sonst werfen die Schützen Steine (weniger Schaden, kürzere Reichweite).
func has_arrows() -> bool:
	return fort.amount("pfeile") >= 1.0


## Reichweite eines Schützen: ohne Pfeile kürzer (Steinwurf).
func shot_range(r: float) -> float:
	return (r if has_arrows() else r * Config.stone_throw_range) * (1.25 if fort.crafting.has_tech("fletching") else 1.0)


## Ein Bewohner (oder der Turm) schießt: verbraucht 1 Pfeil – ohne Pfeile fliegt ein Stein.
## by = wer den Treffer meldet (hit()), dmg = Schaden mit Pfeil.
func shoot(by: Node, from: Vector3, target: Node3D, dmg: float) -> void:
	var arrow := Node3D.new()
	arrow.set_script(ArrowScript)
	if has_arrows():
		fort.add_good("pfeile", -1.0)
		arrow.spent_to = fort
	else:
		arrow.stone = true
		dmg *= Config.stone_throw_damage
	fort.add_child(arrow)
	arrow.global_position = from
	# Brandpfeile (Technik): wer oben auf dem Schützensteg über dem Tor steht, setzt in Brand (resident.hit)
	var fire: bool = gate_level() >= 3 and not arrow.stone and from.y > 5.0
	arrow.launch(target, dmg, {"burn": Config.fire_arrow_dps} if fire else {}, by)


## Ein verschossener Pfeil landet: ein Teil bleibt brauchbar liegen (Haufen in der Nähe, sonst ein neuer).
func arrow_spent(pos: Vector3) -> void:
	if fort._rng.randf() >= Config.arrow_recover:
		return
	pos.y = 0.0
	for p in fort.get_tree().get_nodes_in_group("arrow_piles"):
		if not p.is_queued_for_deletion() and Vector2(p.global_position.x - pos.x, p.global_position.z - pos.z).length() < 3.0:
			p.add(1.0)
			return
	add_arrow_pile(pos, 1.0)


func add_arrow_pile(pos: Vector3, n: float) -> Node3D:
	var pile := Node3D.new()
	pile.set_script(ArrowPileScript)
	pile.output["pfeile"] = n
	fort.add_child(pile)
	pile.global_position = Vector3(pos.x, 0.0, pos.z)
	return pile


## Pfeile, die noch draußen liegen (für Lager-Anzeige und Speicherstand).
func arrows_lying() -> int:
	var n := 0.0
	for p in fort.get_tree().get_nodes_in_group("arrow_piles"):
		if not p.is_queued_for_deletion():
			n += p.output.get("pfeile", 0.0)
	return int(n)


## Alle Bögen: im Lager + von Bewohnern getragen.
func bows_total() -> int:
	return fort.bows + armed_count()


func armed_count() -> int:
	var n := 0
	for r in fort.residents:
		if r.has_bow:
			n += 1
	return n


## Der Bogner ruft, wenn ein Bogen fertig ist.
func _bowyer_call(workshop: Node3D) -> void:
	var calls := ["A bow is ready!", "Bow's ready – who wants it?", "Another one for the wall!", "Done! Come and get it!"]
	var text: String = calls[fort._rng.randi() % calls.size()]
	var bowyer: Node3D = null
	for w in workshop.workers:
		if is_instance_valid(w):
			bowyer = w
			break
	var where: Vector3 = bowyer.global_position if bowyer else workshop.global_position
	if bowyer:
		bowyer.shout(text)
	Sfx.play_at("call", where, 0.0, 0.05)
	# Meldung nur, wenn der Hüter den Ruf hören kann (draußen hört man ihn nicht)
	if Sfx.audible(where):
		fort.message.emit("%s (bowyer): “%s”" % [bowyer.res_name, text] if bowyer else "Workshop: “%s”" % text)


## Bögen verteilen: Bögen im Lager gehen automatisch an Bewohner ohne Bogen –
## wer draußen arbeitet, zuerst. Wer schon einen hat, behält ihn. Gibt die neuen Träger zurück.
func _hand_out_bows() -> Array:
	var got := []
	var order := fort.residents.filter(func(r): return not r.has_bow)
	order.sort_custom(func(a, b): return a.has_zone_job() and not b.has_zone_job())
	for r in order:
		if fort.bows <= 0:
			break
		r.has_bow = true
		fort.bows -= 1
		got.append(r)
	return got


## Wie viele Bewohner sind gerade draußen vor der Mauer?
func residents_outside() -> int:
	var n := 0
	for r in fort.residents:
		if r.is_exposed():
			n += 1
	return n


# --- Tor ausbauen (Etappe 10) ------------------------------------------------------------

const GATEWORK_POS := Vector3(4.6, 0, -9.0)   # Baustelle der Torverstärkung (innen, rechts neben dem Tor)


## Material je neuer Torstufe
## 19.12.: Stufe 3 bringt die Feuerpfeile (vorher Technik der Wachstube), Stufe 5 den zweiten Steg; Steinwerk ist in den Stufen aufgegangen.
const GATE_COSTS := {2: {"holz": 8, "stein": 6}, 3: {"bretter": 10, "eisen": 4, "holzkohle": 6},
		4: {"eisen": 18, "stein": 16, "bretter": 10}, 5: {"bretter": 24, "stein": 30, "eisen": 32}}


func gate_node() -> Node3D:
	return fort.get_tree().get_first_node_in_group("gate")


func gate_level() -> int:
	var g := gate_node()
	return g.level if g else 1


## Welches Gebäude braucht Torstufe l? (fünfzehnter Chat, statt Ausbaustufe 2/5/6)
const GATE_NEEDS := {2: "sawmill", 3: "smithy", 4: "quarry", 5: "workshop"}


## Was die Stufe bringt (steht auf dem Knopf am Tor).
const GATE_GAIN := {2: "+2 archers", 3: "+2 archers, fire arrows", 4: "+2 archers", 5: "upper walkway, +4 archers"}


func gatework_site() -> Node3D:
	for b in fort.buildings:
		if b.kind == "gatework":
			return b
	return null


## Warum kann das Tor gerade nicht verstärkt werden? "" = es geht.
func gate_upgrade_blocker() -> String:
	var l := gate_level()
	if l >= gate_node().MAX_LEVEL:
		return "The gate is fully built"
	if gatework_site() != null:
		return "The gate reinforcement is already underway"
	var need: String = GATE_NEEDS[l + 1]
	if not fort._has_built(need):
		return "%s needs: %s" % [gate_node().level_name(l + 1), BuildingData.NAMES[need]]
	return fort.missing_text(GATE_COSTS[l + 1], true)


## Baustelle für die nächste Torstufe anlegen – das Material tragen die Träger hin, die Bauleute verstärken das Tor.
func start_gate_upgrade() -> void:
	if gate_upgrade_blocker() != "":
		return
	fort.construction.add_site("gatework", GATEWORK_POS)
	fort.message.emit("Gate reinforcement: %s – materials: %s" % [gate_node().level_name(gate_level() + 1),
			BuildingData.cost_text(GATE_COSTS[gate_level() + 1])])


func _finish_gatework(b: Node3D) -> void:
	fort.buildings.erase(b)
	b.queue_free()
	var g := gate_node()
	if g:
		g.set_level(g.level + 1)
		Sfx.play_at("gate", g.global_position, 2.0, 0.0)
		fort.message.emit("The gate is now a %s (%d health)." % [g.level_name(), int(g.max_hp())])


# --- Schützensteg über dem Tor (37. Chat, ersetzt den Wehrgang) ----------------------------

const GateNestScript := preload("res://scripts/fortress/gate_nest.gd")

var _nest: Node3D = GateNestScript.new()


## Plätze auf dem Steg: 2 je Torstufe (bis 8), das Torhaus oben noch 4.
func nest_posts() -> Array:
	var out := []
	for i in (12 if gate_level() >= 5 else 2 * gate_level()):
		out.append([_nest, _nest.post(i)])
	return out


# --- Wachen (Etappe 10) ------------------------------------------------------------------

## Plätze für Wachen am Tor (mehr mit stärkerem Tor).
func guard_slots() -> int:
	return Config.guard_posts + 2 * (gate_level() - 1)


## So viele Wachen kann es geben: Plätze, aber nur so viele, wie Speere im Lager liegen.
func guard_count() -> int:
	return mini(guard_slots(), int(fort.amount("speere")))


## So viele Teile g (Speer, Helm, Schild, Wams) fehlen den Wachen noch, b = die Schmiede (was dort fertig liegt, zählt mit).
func guards_need(g: String, b: Node3D) -> int:
	var worn: int = fort.residents.filter(func(r): return r.wgear.has(g)).size()
	return maxi(guard_slots() - worn - int(fort.amount(g) + b.output.get(g, 0.0)), 0)


func guard_posts_pos() -> Array:
	var g := gate_node()
	var out := []
	if g == null:
		return out
	var n := guard_count()
	for i in n:
		var row := i / 6
		var col := i % 6
		out.append(g.global_position + Vector3(-2.5 + col * 1.0, 0, 1.4 + row * 0.9))
	return out


## Bewohner, die gerade am Tor Wache stehen.
func guards() -> Array:
	return fort.residents.filter(func(r): return r.state == 8 and r.fight.on_post and r.fight.is_guard())


# --- Sturmglocke (59. Chat, Vorbild Stadtglocke aus Age of Empires 2) ----------------------------------------
## Läutet man sie, gehen alle Bewohner heim wie zur Nachtruhe (resident._ph) und schießen aus den Häusern: jedes Haus
## schießt so oft, wie Bewohner darin sind. Entwarnung per Knopf oder von selbst am Morgen.
var bell_on := false
var _bell_cd := {}


func ring_bell(on: bool) -> void:
	bell_on = on
	_bell_cd.clear()
	Sfx.play("gate")
	fort.message.emit("Alarm bell! Everyone into the houses – they shoot from the windows" if on else "All clear – back to work")


func _bell_step(dt: float) -> void:
	if not bell_on:
		return
	for h in fort.huts:
		var inside: Array = h.residents.filter(func(r): return is_instance_valid(r) and not r.is_child() \
				and r.global_position.distance_to(h.global_position) < Config.bell_house_reach)
		if inside.is_empty():
			continue
		_bell_cd[h] = _bell_cd.get(h, 0.0) - dt
		if _bell_cd[h] > 0.0:
			continue
		var from: Vector3 = h.global_position + Vector3(0, 2.5, 0)
		var best: Node3D = null
		var best_d := shot_range(Config.resident_bow_range)
		for e in fort.get_tree().get_nodes_in_group("enemies"):
			var d: float = from.distance_to(e.global_position)
			if e.is_alive() and d < best_d and Lights.can_see(e.global_position, from):
				best_d = d
				best = e
		if best == null:
			continue
		_bell_cd[h] = Config.resident_bow_interval / inside.size()
		shoot(inside[0], from, best, Config.resident_bow_damage)
		Sfx.play_at("shoot", from, -10.0)


# --- Belagerung: Bewohner auf den Schützensteg über dem Tor (37. Chat; 39. Chat: Wachturm im Dorf gestrichen) ---

## Ember Arsenal: die Pfeile des Dorfs brennen.
func kindle(e: Node3D) -> void:
	if fort.way("workshop_b") and e.is_alive():
		e.ignite(Config.arsenal_burn, Config.ember_burn_time)


## Iron Guard: die besten Kämpfer in schwerer Rüstung, draußen vor dem Tor.
func _post_iron() -> void:
	for r in fort.residents:
		if r.fight.iron and r.state != 8:
			r.fight.stop_defend()   # geflohen oder verletzt heim: der Platz wird neu besetzt
	var free: Array = fort.residents.filter(func(r): return r.state in [0, 9] and r.sick <= 0.0 and r.hp >= r.max_hp() * 0.4 and not r.is_child())
	free.sort_custom(func(a, b): return a.combat > b.combat)
	for i in Config.iron_guards:
		var post: Vector3 = gate_node().global_position + Vector3((i - (Config.iron_guards - 1) * 0.5) * 3.2, 0, -2.6)
		if free.is_empty() or fort.residents.any(func(r): return r.fight.iron and r.fight._post == post):
			continue
		var r: Resident = free.pop_front()
		if r.state == 9:
			r.routine._end_life()
		r.fight.iron = true
		r.add_to_group("iron")
		r.fight.defend(gate_node(), post)


## Wer gerade in der Festung ist (und nicht schwer verletzt), steigt auf einen freien Platz.
func update_defense() -> void:
	if fort.way("workshop_a") and gate_node() != null:
		_post_iron()
	# Wachen zuerst ans Tor (mit Speeren aus dem Lager)
	var gposts := guard_posts_pos()
	var gtaken := 0
	for r in fort.residents:
		if r.state == 8 and r.fight.is_guard() and not r.fight.iron:
			gtaken += 1
	var spare := int(fort.amount("speere"))   # Speere im Lager
	var keen := fort.residents.duplicate()   # 30.12.: wen der Hüter rettete oder wer ihm vertraut, meldet sich zuerst
	keen.sort_custom(func(a, b): return a.loyalty > b.loyalty)
	for r in keen:
		if gtaken >= gposts.size():
			break
		if r.state in [0, 9] and r.hp >= r.max_hp() * 0.4 and not r.is_child():
			if spare <= 0:
				continue
			spare -= 1
			if r.state == 9:
				r.routine._end_life()
			r.fight.defend(gate_node(), gposts[gtaken])
			r.body.wgear_take()   # 15. Chat: Wachen nehmen, was an Ausrüstung übrig ist
			gtaken += 1
	var posts := nest_posts()
	var taken := 0
	for r in fort.residents:
		if r.state == 8 and not r.fight.is_guard():
			taken += 1
	for r in fort.residents:
		if taken >= posts.size():
			return
		if r.state in [0, 9] and r.hp >= r.max_hp() * 0.4 and not r.is_child():
			if r.state == 9:
				r.routine._end_life()
			var p: Array = posts[taken]
			r.fight.defend(p[0], p[1])
			taken += 1


func end_defense() -> void:
	for r in fort.residents:
		r.fight.stop_defend()


## Bewohner, die oben auf dem Turm stehen.
func defenders() -> Array:
	return fort.residents.filter(func(r): return r.state == 8 and r.fight.on_post and not r.fight.is_guard())
