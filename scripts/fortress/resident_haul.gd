## Tragen und Bauen eines Bewohners (aus resident.gd ausgelagert, 20.12.): Transportaufträge, Träger des Helden,
## an Baustellen mitbauen. me = der Bewohner.
class_name ResidentHaul
extends RefCounted

var _site: Node3D = null            # Baustelle, an der er gerade baut (Etappe 4)

var me: Resident


func _init(host: Resident) -> void:
	me = host


# --- Träger des Helden (18.12., Max) ----------------------------------------------------------------------------------
## fortress.transport._porter_step macht freie Bewohner zu Trägern (Knopf „Porters“) – sie kommen sofort und laufen hinter dem
## Helden her. 19.12. (Max): Ist seine Trage voll, nimmt der Erste den ganzen Schwung (Holz, Essen, Stein) und bringt ihn
## zum Lagerplatz (_go_home), dann kommt er wieder; die anderen warten, bis die Trage wieder voll ist.
var porter := false
var cargo_more := {}                # Träger: was er außer cargo_kind noch trägt
var _follow_t := 0.0


func start_follow() -> void:
	me._stand_up()
	me.state = Resident.State.FOLLOW
	me.activity = "follows the hero as a porter"
	_follow_t = 0.0
	me._path.clear()


## Abbestellt: was er trägt, bringt er noch ins Lager.
func release_porter() -> void:
	porter = false
	if me.state == Resident.State.FOLLOW:
		me._go_home()


func _follow_step(delta: float) -> void:
	var p := me.get_tree().get_first_node_in_group("player") as Node3D
	if p == null or not p.is_alive() or Lights.below:
		me._go_home()
		return
	var to := Vector3(p.global_position.x - me.global_position.x, 0, p.global_position.z - me.global_position.z)
	_follow_t -= delta
	if _follow_t <= 0.0:
		_follow_t = 0.5
		var kinds: Array = p.porter_load()
		if not kinds.is_empty() and to.length() < 3.0:
			me.cargo = 0
			cargo_more = {}
			for k in kinds:
				var n: int = p.hand_over(k)
				if n > me.cargo:
					if me.cargo > 0:
						cargo_more[me.cargo_kind] = me.cargo
					me.cargo = n
					me.cargo_kind = k
				else:
					cargo_more[k] = n
			me._number("takes the load (%d)" % (me.cargo + cargo_more.values().reduce(func(a, b): return a + b, 0)), Color(0.85, 0.95, 0.7))
			me._go_home()
			me.activity = "brings the hero's load to storage"
			return
		if to.length() > 2.6:
			var back := to.normalized()
			me._path_to(p.global_position - back * 1.8 + back.cross(Vector3.UP) * me._rng.randf_range(-1.2, 1.2))
		else:
			me._path.clear()
	if not me._path.is_empty():
		me._follow_path(delta, me._speed() * 1.2)


# --- Träger (Etappe 3 der Mauer) ------------------------------------------------------

## Trägt er gerade (Auftrag läuft)?
func is_carrying() -> bool:
	return me.state == Resident.State.CARRY


## Hat er einen Auftrag angenommen (auch wenn er gerade unterbrochen wurde)?
func has_carry_job() -> bool:
	return not me._carry.is_empty()


## Kann er jetzt einen Trageauftrag übernehmen? (drinnen, gesund genug, Arbeitszeit, nicht schon beschäftigt)
func can_carry() -> bool:
	return me.state == Resident.State.HOME and me._carry.is_empty() and not me.is_child() and not me._fleeing and not porter \
			and me.satiety >= Config.hungry_below + 8.0 \
			and me.hp >= me.max_hp() * 0.6 and not me.is_exposed() and me.on_shift() and me.cargo == 0


## Was er gerade in Händen trägt ({} = nichts) – für Lager-Anzeige und Speicherstand.
func carried() -> Dictionary:
	if me._carry.is_empty() or me._carry.get("got", 0) <= 0:
		return {}
	return {"good": me._carry["good"], "n": me._carry["got"]}


## Auftrag annehmen: zur Abholstelle laufen.
func start_carry(q: Dictionary) -> void:
	me._carry = q.duplicate()
	me._carry["phase"] = 0
	me._carry["got"] = 0
	var src = q["from"]
	if src.has_method("output_free"):
		src.reserved[q["good"]] = src.reserved.get(q["good"], 0.0) + q["n"]
	var dst = q["to"]
	if "incoming" in dst:
		dst.incoming[q["good"]] = dst.incoming.get(q["good"], 0.0) + q["n"]
	me.state = Resident.State.CARRY
	me._stand_up()
	me.activity = "fetching %d %s" % [q["n"], Goods.name_of(q["good"])]
	_route(_spot_of(src, dst))


## Weg zu einem Ziel – liegt es auf der anderen Seite der Mauer (Pfeilhaufen draußen), geht es durchs Tor.
func _route(to: Vector3) -> void:
	me._path.clear()
	var outside := to.z < -12.3
	if me.is_exposed() and not outside:
		me._path.append(Resident.GATE_OUT)
		me._path.append(Resident.GATE_IN)
	elif not me.is_exposed() and outside:
		me._path.append(Resident.GATE_IN)
		me._path.append(Resident.GATE_OUT)
	me._path.append(to)


## Wo er bei n steht. Ist n der Lagerplatz, geht er zum Lager, das other am nächsten liegt.
func _spot_of(n: Node3D, other: Node3D) -> Vector3:
	if n == me._fort().stockpile:
		n = me._fort().store_near(other.global_position)
	if n.has_method("drop_spot"):
		return n.drop_spot(me._rng)
	if n.has_method("work_spot"):
		return n.work_spot() + Vector3(me._rng.randf_range(-0.6, 0.6), 0, me._rng.randf_range(-0.6, 0.6))
	return n.global_position


func _carry_step(delta: float) -> void:
	var src = me._carry.get("from")
	var dst = me._carry.get("to")
	if not is_instance_valid(src) or not is_instance_valid(dst):
		drop_carry()
		_after_carry()
		return
	me.train("tragen", delta)
	var spd := Config.carrier_speed * me._walk() * (Config.trait_fast if me.has_trait("flink") else 1.0)
	if not me._follow_path(delta, spd * (1.0 + Config.carry_skill_speed * me.skill_level("tragen"))):
		return
	var g: String = me._carry["good"]
	var fort := me._fort()
	if me._carry["phase"] == 0:
		# abholen
		var got := 0
		if src.has_method("output_free"):
			src.reserved[g] = maxf(src.reserved.get(g, 0.0) - me._carry["n"], 0.0)
			got = int(minf(me._carry["n"], src.output.get(g, 0.0)))
			src.output[g] = src.output.get(g, 0.0) - got
			src.update_label()
		elif fort:
			got = int(minf(me._carry["n"], fort.amount(g)))
			if g == "holz":
				got = mini(got, fort.spendable("wood"))   # 37. Chat (Max): die Reserve fürs Feuer bleibt liegen
			fort.add_good(g, -got)
		if got <= 0:
			drop_carry()
			_after_carry()
			return
		me._carry["got"] = got
		me._load_mat.albedo_color = Goods.color_of(g)
		me._carry["phase"] = 1
		me.activity = "bringing %d %s" % [got, Goods.name_of(g)]
		_route(_spot_of(dst, me))
		return
	# abliefern
	var n: int = me._carry["got"]
	if dst.has_method("input_wanted"):
		dst.incoming[g] = maxf(dst.incoming.get(g, 0.0) - me._carry["n"], 0.0)
		dst.input[g] = dst.input.get(g, 0.0) + n
		dst.update_label()
	elif fort:
		fort.add_good(g, n)
	me._number("+%d %s" % [n, Goods.name_of(g)], Goods.color_of(g).lightened(0.3))
	me._carry = {}
	if fort:
		fort.hearth.fire("flink", me.global_position)
		fort.hearth.hero.builds.powers["cuts"].hauled()
	_after_carry()


## Auftrag abbrechen: Reservierungen freigeben; was er schon trägt, kommt ins Lager (lost = es ist verloren).
func drop_carry(lost := false) -> void:
	if me._carry.is_empty():
		return
	var src = me._carry.get("from")
	var dst = me._carry.get("to")
	var g: String = me._carry["good"]
	if me._carry["phase"] == 0 and is_instance_valid(src) and src.has_method("output_free"):
		src.reserved[g] = maxf(src.reserved.get(g, 0.0) - me._carry["n"], 0.0)
	if is_instance_valid(dst) and "incoming" in dst:
		dst.incoming[g] = maxf(dst.incoming.get(g, 0.0) - me._carry["n"], 0.0)
	if me._carry.get("got", 0) > 0 and not lost:
		var fort := me._fort()
		if fort:
			fort.add_good(g, me._carry["got"])
	me._carry = {}


func _after_carry() -> void:
	if me.state == Resident.State.CARRY:
		me.state = Resident.State.HOME
	me.activity = ""
	me._wait = 0.5
	me._pick_home_target()


# --- Bauen (Etappe 4 der Mauer) ---------------------------------------------------------

## An dieser Baustelle bauen (von der Festung zugeteilt, wenn das Material da ist).
func start_build(site: Node3D) -> void:
	_site = site
	me.state = Resident.State.BUILD
	me._stand_up()
	me.activity = "building: %s" % site.display_name()
	me._path.clear()
	var h: Vector2 = site.yard.footprint()
	# eine Stelle am Rand der Baustelle, zur Kamera hin (50. Chat: man sieht ihn hämmern)
	var side := Vector3(1, 0, 1).normalized().rotated(Vector3.UP, me._rng.randf_range(-0.9, 0.9))
	var r := absf(side.x) * h.x / 2.0 + absf(side.z) * h.y / 2.0 + 0.45
	me._path.append(site.yard.global_position + side * r)


## Baustelle, an der er gerade baut (oder null).
func building_site() -> Node3D:
	return _site if me.state == Resident.State.BUILD and is_instance_valid(_site) else null


## Baustelle ist fertig oder wurde aufgegeben: aufhören.
func leave_site(site: Node3D) -> void:
	if _site == site:
		_stop_build()


func _stop_build() -> void:
	if is_instance_valid(_site):
		_site.builders.erase(me)
		_site.update_label()
	_site = null
	me.rotation.z = 0.0
	if me.state == Resident.State.BUILD:
		me.state = Resident.State.HOME
		me.activity = ""
		me._wait = 0.5
		me._pick_home_target()


func _build_step(delta: float) -> void:
	var f := me._fort()
	if not is_instance_valid(_site) or f == null or not me.on_shift() \
			or Zones.recalled(me.get_tree()) or me.satiety < Config.hungry_below or not _site.has_site_work():
		_stop_build()   # (kein Material für weitere Arbeit da: er hilft lieber tragen)
		return
	if not me._follow_path(delta, me._speed()):
		return
	var to: Vector3 = _site.yard.global_position - me.global_position
	me.rotation.y = atan2(to.x, to.z)
	me._gather_t += delta
	f.construction.site_work(_site, delta * me.efficiency() * me.skill_factor("bauen") * f.crafting.tool_speed())
	me.train("bauen", delta)
