## Innenleben eines Bewohners (30.12., Max: „mehr Bewusstsein … Dopamin/Serotonin/Endorphin“): vier Botenstoffe,
## höchstens Config.memory_max Erinnerungen und daraus die Meinung über den Hüter. me = der Bewohner.
## Stimmung (me.mood) und Treue (me.loyalty) werden nur noch hieraus berechnet. Wer etwas auslöst, ruft joy, hurt, relax,
## fear, rouse, soothe oder remember – nie die Stimmung direkt setzen.
class_name ResidentMind
extends RefCounted

var drive := 50.0                  # Dopamin: Antrieb 0–100 (50 = normal)
var calm := 60.0                   # Serotonin: innere Ruhe 0–100, folgt langsam den Lebensumständen (life.mood_target + personal_mood)
var rush := 0.0                    # Endorphin: Rausch 0–100, vergeht in etwa einer Minute, betäubt den Schmerz
var stress := 0.0                  # Cortisol: Stress 0–100
var trust := 0.0                   # Meinung über den Hüter aus Kleinigkeiten (±Config.trust_max), verblasst
var memories: Array = []           # {kind, who, place, day, w, told}
var habits := {}                   # woran er sich gewöhnt hat (0–1): je mehr, desto weniger freut es ihn
var helped := {}                   # was ihm wie gut getan hat (Tätigkeit → Wirkung), danach wählt er beim nächsten Mal
var rest_day := 0                  # an diesem Tag hat er frei (vom Hüter oder weil ein Angehöriger einspringt)
var cover_day := 0                 # an diesem Tag arbeitet er für cover_for mit
var cover_for := ""
var helper: Resident = null        # wer gerade zu ihm unterwegs ist, um ihn zu trösten
var visited := 0                   # an diesem Tag hat ihn schon jemand getröstet
var spent := false                 # am Ende seiner Kraft: arbeitet nur halb (life._mood_step: höchstens ein Drittel des Dorfs)
var _debt := 0.0                   # Kater: so viel Antrieb kostet der Rausch noch
var _work_cd := 0.0                # s, bis Arbeit wieder Antrieb gibt
var _threat: Node3D = null         # wer ihn zuletzt verletzt hat …
var foe := ""                      # Art des letzten Angreifers (Chronik)
var _threat_t := 0.0               # … gilt noch so viele s (stirbt er in der Zeit durch den Hüter, war das eine Rettung)
var _sat := 0.0                    # s, die der Hüter heute schon bei ihm sitzt
var _sat_day := 0

var me: Resident


func _init(host: Resident) -> void:
	me = host


func mood() -> float:
	return clampf(calm + (drive - 50.0) * 0.5 + rush * 0.25 - stress * 0.5, 0.0, 100.0)


## Meinung über den Hüter 0–100 (50 = neutral).
func opinion() -> float:
	var o := 50.0 + trust
	for m in memories:
		o += KINDS[m["kind"]][1] * m["w"]
	return clampf(o, 0.0, 100.0)


## Leidet er so, dass ihm jemand helfen sollte?
func suffers() -> bool:
	return me.grief > 0.0 or mood() < Config.drive_mood_low


func is_helped() -> bool:
	return is_instance_valid(helper) and helper._act == "comfort" and helper.routine._own_target == me


## Wie lange hält er im Kampf stand? 1 = normal, weniger = flieht später (Rausch, vom Hüter gerettet).
func nerve() -> float:
	return 0.3 if numb_to_pain() else (0.6 if has_memory("saved") else 1.0)


## Fürs Menü: was in ihm überwiegt, in einem Wort ("" = nichts Besonderes).
func feel_text() -> String:
	if numb_to_pain():
		return "feels no pain"
	if stress > 45.0:
		return "on edge"
	if drive < 32.0:
		return "hollow"
	if drive > Config.driven_at:
		return "driven"
	return "at peace" if at_peace() else ""


func at_peace() -> bool:
	return calm > 80.0 and stress < 8.0


## So viel drücken oder heben seine Erinnerungen die innere Ruhe (life._mood_step).
func weight() -> float:
	var s := 0.0
	for m in memories:
		s += KINDS[m["kind"]][3] * m["w"]
	return s


# --- Botenstoffe ------------------------------------------------------------------------------------------------------

## Alle Mengen in Stimmungspunkten. what = woran man sich gewöhnt ("" = nie): dieselbe Freude oft hintereinander wirkt weniger.
func joy(n: float, what := "") -> void:
	if what != "":
		var h: float = habits.get(what, 0.0)
		habits[what] = minf(h + Config.habit_step, 1.0)
		n *= 1.0 - Config.habit_loss * h
	drive = minf(drive + n * 2.0, 100.0)


func hurt(n: float) -> void:
	drive = maxf(drive - n * 2.0, 0.0)


## Er bekam nicht, woran er gewöhnt ist (Bier): je mehr Gewohnheit, desto schlimmer.
func miss(what: String, n: float) -> void:
	hurt(n * habits.get(what, 0.0))


## Beruhigt: erst sinkt der Stress, der Rest hebt die innere Ruhe.
func relax(n: float) -> void:
	var s := minf(stress, n * 2.0)
	stress -= s
	calm = minf(calm + n - s * 0.5, 100.0)


## Schreck und Druck machen Stress, Ängstlichen mehr.
func fear(n: float) -> void:
	stress = minf(stress + n * (3.0 if me.has_trait("aengstlich") else 2.0), 100.0)


func rouse(n: float) -> void:
	rush = minf(rush + n, 100.0)


## Betäubt der Rausch gerade den Schmerz?
func numb_to_pain() -> bool:
	return rush >= Config.rush_painless


## Was tut gerade ihm gut? Jeder hat seinen eigenen Geschmack; er merkt sich, was geholfen hat.
func soothe(what: String, n: float) -> void:
	var got := n * _taste(what)
	relax(got)
	helped[what] = lerpf(helped.get(what, got), got, 0.5)


func _taste(what: String) -> float:
	var t: Dictionary = {"altar": "prediger", "tavern": "vielfrass", "social": "aengstlich", "sleep": "kraenklich"}
	return 0.6 + 0.8 * fposmod(hash(me.res_name + what) / 1000.0, 1.0) + (0.6 if me.has_trait(t.get(what, "")) else 0.0)


## Aus opts das, was ihm bisher am besten half; Unbekanntes probiert er aus.
func best_relief(opts: Array) -> String:
	var best: String = opts[0]
	var top := -1.0
	for a in opts:
		var v: float = helped.get(a, Config.drive_church_mood) + me._rng.randf() * 3.0
		if v > top:
			top = v
			best = a
	return best


## Alle 0,5 s (life._mood_step). target = innere Ruhe, zu der seine Lebensumstände führen.
func step(dt: float, target: float) -> void:
	calm = move_toward(calm, target, Config.mood_rate * dt)
	drive = 50.0 + (drive - 50.0) * pow(0.5, dt / Config.drive_half)
	var was := rush
	rush *= pow(0.5, dt / Config.rush_half)
	_debt += (was - rush) * Config.rush_debt
	if rush < 10.0 and _debt > 0.0:
		var d := _debt * (1.0 - pow(0.5, dt / Config.drive_half))
		_debt -= d
		drive = maxf(drive - d, 0.0)
	# Ruhe, Schlaf und Feuer bauen Stress ab
	var rest := 0.5 + calm / 100.0 + (1.0 if me._lying else 0.0)
	stress *= pow(0.5, dt / Config.stress_half * rest)
	trust *= pow(0.5, dt / (Config.day_length * Config.trust_half))
	for k in habits:
		habits[k] *= pow(0.5, dt / (Config.day_length * Config.habit_half))
	_work_cd -= dt
	_threat_t -= dt
	_keeper_near(dt)


## Der Hüter setzt sich zu einem, dem es schlecht geht (einmal am Tag, Config.sit_time s in seiner Nähe).
func _keeper_near(dt: float) -> void:
	var f := me._fort()
	if _sat_day == f.day or not me.state in [Resident.State.LIFE, Resident.State.HOME] or me.is_exposed() or me._lying or not suffers():
		return
	var h := me.get_tree().get_first_node_in_group("player") as Node3D
	if h == null or not h.is_alive() or f.under_siege() or h.global_position.distance_to(me.global_position) > Config.sit_range:
		_sat = maxf(_sat - dt, 0.0)
		return
	_sat += dt
	if _sat >= Config.sit_time:
		_sat = 0.0
		_sat_day = f.day
		relax(Config.sit_relief)
		me.grief = maxf(me.grief - Config.grave_visit_grief, 0.0)
		remember("sat")


## Etwas geschafft (24. Chat, Max: Stolz): gibt Antrieb. work = gewöhnliche Arbeit, zählt höchstens alle Config.pride_work_cooldown s.
func accomplish(n: float, work: bool) -> void:
	if work:
		if _work_cd > 0.0:
			return
		_work_cd = Config.pride_work_cooldown
	joy(n)


# --- Erinnerungen -----------------------------------------------------------------------------------------------------

## Art → [so stark am Anfang, Meinung über den Hüter bei voller Stärke, verblasst je Tag auf, innere Ruhe ±, Text im Menü]
const KINDS := {
	"dead": [1.0, 0.0, 0.93, -14.0, "lost {n}"],
	"blame": [1.0, -25.0, 0.95, -4.0, "saw {n} die while the Keeper stood by"],
	"saved": [0.95, 25.0, 0.95, 5.0, "was saved by the Keeper"],
	"broken": [0.8, -20.0, 0.85, -6.0, "was promised something that never came"],
	"kept": [0.6, 15.0, 0.85, 3.0, "saw the Keeper keep a promise"],
	"spoke": [0.7, 12.0, 0.9, 4.0, "heard the Keeper speak for {n}"],
	"sat": [0.6, 12.0, 0.85, 3.0, "was not left alone by the Keeper"],
	"rest": [0.5, 10.0, 0.8, 3.0, "was given a day of rest"],
	"watched": [0.8, -25.0, 0.9, -8.0, "is watched on the Keeper's word"],
	"forged": [1.0, 40.0, 1.0, 5.0, "was forged in the Keeper's embers"],
	"wound": [0.75, 0.0, 0.85, -3.0, "survived a wound"],
	"breach": [0.7, 0.0, 0.8, -3.0, "saw the gate fall"],
	"hunger": [0.6, 0.0, 0.7, -4.0, "went hungry"],
	"comforted": [0.6, 0.0, 0.85, 3.0, "was comforted by {n}"],
	"quarrel": [0.4, 0.0, 0.6, -3.0, "quarreled with {n}"],
	"love": [0.8, 0.0, 0.95, 5.0, "found {n}"],
	"child": [0.9, 0.0, 0.97, 5.0, "held {n} for the first time"],
	"home": [0.5, 0.0, 0.8, 3.0, "got a roof"],
	"feast": [0.4, 0.0, 0.7, 2.0, "danced at the feast"],
}


## Merkt sich etwas. Dieselbe Sache frischt die alte Erinnerung auf; das Schwächste wird vergessen.
func remember(kind: String, who := "", at := Vector3.INF) -> void:
	if me.is_child() or not me.is_inside_tree():
		return
	for m in memories:
		if m["kind"] == kind and m["who"] == who:
			memories.erase(m)
			break
	var p := at if at != Vector3.INF else me.global_position
	memories.append({"kind": kind, "who": who, "place": me._fort().musings.place_at(p), "x": p.x, "z": p.z,
			"day": me._fort().day, "w": KINDS[kind][0], "told": 0})
	_sort()


func has_memory(kind: String, who := "") -> bool:
	return memories.any(func(m): return m["kind"] == kind and (who == "" or m["who"] == who))


func new_day() -> void:
	for m in memories:
		m["w"] *= KINDS[m["kind"]][2]
	memories = memories.filter(func(m): return m["w"] > 0.15)
	_sort()


func _sort() -> void:
	memories.sort_custom(func(a, b): return a["w"] > b["w"])
	if memories.size() > Config.memory_max:
		memories.resize(Config.memory_max)


## Fürs Menü: die stärksten Erinnerungen in einfachen Worten.
func memory_text() -> String:
	var out := []
	for m in memories.slice(0, 3):
		var ago: int = me._fort().day - m["day"]
		out.append("%s (%s)" % [KINDS[m["kind"]][4].format({"n": m["who"]}),
				"today" if ago <= 0 else ("yesterday" if ago == 1 else "%d days ago" % ago)])
	return "Remembers: " + ", ".join(out) if not out.is_empty() else ""


func opinion_text() -> String:
	var o := opinion()
	return "Would follow the Keeper anywhere" if o >= 80.0 else ("Trusts the Keeper" if o >= 62.0 \
			else ("" if o > 38.0 else ("Doubts the Keeper" if o > 20.0 else "Turned away from the Keeper")))


## Wo sein Angehöriger starb, geht er am nächsten Tag nicht hin.
func shuns(zone: String) -> bool:
	if not memories.any(func(m): return m["kind"] == "dead" and me._fort().day - m["day"] <= Config.shun_days):
		return false
	var c := Zones.center(me.get_tree(), zone)
	return memories.any(func(m): return m["kind"] == "dead" and me._fort().day - m["day"] <= Config.shun_days \
			and Vector2(m["x"] - c.x, m["z"] - c.z).length() < Config.shun_range)


## o ist tot. near = gehörte zu ihm: Das bleibt. Stand der Hüter lebend daneben, gibt er ihm die Schuld.
func mourn(o: Resident, near: bool) -> void:
	memories = memories.filter(func(m): return m["who"] != o.res_name)   # was mit ihm war, wird zum Verlust
	if not near:
		return
	remember("dead", o.res_name, o.global_position)
	var h := me.get_tree().get_first_node_in_group("player") as Node3D
	if h != null and h.is_alive() and h.global_position.distance_to(o.global_position) < 8.0:
		remember("blame", o.res_name, o.global_position)


## Der Hüter gibt ihm frei (Bewohner-Menü).
func give_rest() -> void:
	rest_day = me._fort().day
	relax(4.0)
	remember("rest")


# --- Rettung ----------------------------------------------------------------------------------------------------------

func attacked_by(e: Node3D, share: float) -> void:
	fear(2.5)
	rouse(share * 100.0)
	if is_instance_valid(e) and e.is_in_group("enemies"):
		_threat = e
		foe = Run.foe_kind(e)
		_threat_t = Config.save_window
	if me.hp > 0.0 and me.hp < me.max_hp() * 0.4 and not memories.any(func(m): return m["kind"] == "wound" and m["day"] == me._fort().day):
		remember("wound")


## Der Hüter hat e erschlagen.
func keeper_killed(e: Node3D) -> void:
	if _threat_t > 0.0 and _threat == e and me.hp <= me.max_hp() * Config.save_below:
		_threat_t = 0.0
		if not memories.any(func(m): return m["kind"] == "saved" and m["day"] == me._fort().day):
			remember("saved")
			Chronicle.moment("saved", 1.0 + 2.0 * (1.0 - me.hp / me.max_hp()), {"n": me._fort().day, "who": me.res_name, "hp": me.hp / me.max_hp()})
			relax(4.0)


# --- Beistand ---------------------------------------------------------------------------------------------------------

## Tröstet o. Ein ruhiger Helfer hilft viel und nimmt etwas vom Stress auf sich; ist er selbst am Ende, streiten sie.
func comfort(o: Resident) -> bool:
	o.mind.visited = me._fort().day
	var ok := me._rng.randf() < clampf(0.25 + mood() / 100.0 + (0.15 if me.has_trait("prediger") else 0.0), 0.2, 0.95)
	if ok:
		var n: float = Config.comfort_relief * (0.6 + calm / 100.0)
		o.mind.relax(n)
		o.grief = maxf(o.grief - Config.grave_visit_grief, 0.0)
		fear(n * Config.comfort_cost)
		o.mind.remember("comforted", me.res_name)
		if o.satiety < 60.0 and me.pantry >= 1.0:   # bringt etwas aus dem eigenen Vorrat mit
			me.pantry -= 1.0
			me.pantry_veg = minf(me.pantry_veg, me.pantry)
			o.satiety = minf(o.satiety + Config.meal_satiety, 100.0)
		var next: int = me._fort().day + 1
		if o.mood < 35.0 and me.job != null and o.job != null and cover_day < next:
			cover_day = next   # springt morgen für ihn ein, er darf sich ausruhen
			cover_for = o.res_name
			o.mind.rest_day = next
	else:
		fear(Config.quarrel_stress)
		o.mind.fear(Config.quarrel_stress)
		o.mind.remember("quarrel", me.res_name)
	return ok


# --- Spielstand -------------------------------------------------------------------------------------------------------

func store() -> Dictionary:
	return {"drive": drive, "calm": calm, "rush": rush, "stress": stress, "debt": _debt, "trust": trust, "memories": memories.duplicate(true),
			"habits": habits.duplicate(), "helped": helped.duplicate(), "rest_day": rest_day, "cover": [cover_day, cover_for], "days": [_sat_day, visited]}


## d = Bewohner-Daten. Alte Stände kennen nur Stimmung und Treue.
func load_from(d: Dictionary) -> void:
	var s: Dictionary = d.get("mind", {})
	drive = float(s.get("drive", 50.0))
	calm = float(s.get("calm", d.get("mood", Config.mood_start)))
	rush = float(s.get("rush", 0.0))
	stress = float(s.get("stress", 0.0))
	_debt = float(s.get("debt", 0.0))
	trust = float(s.get("trust", clampf(float(d.get("loyalty", 50.0)) - 50.0, -Config.trust_max, Config.trust_max)))
	memories = []
	for m in s.get("memories", []):
		if KINDS.has(m.get("kind", "")):
			memories.append(m.duplicate())
			memories[-1]["day"] = int(m["day"])
			memories[-1]["told"] = int(m["told"])
	habits = s.get("habits", {}).duplicate()
	helped = s.get("helped", {}).duplicate()
	rest_day = int(s.get("rest_day", 0))
	var c: Array = s.get("cover", [0, ""])
	cover_day = int(c[0])
	cover_for = str(c[1])
	var days: Array = s.get("days", [0, 0])
	_sat_day = int(days[0])
	visited = int(days[1])
