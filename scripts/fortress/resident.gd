## Ein Bewohner.
## Drinnen: arbeitet in seinem Gebäude oder bummelt ums Feuer (und heilt dort).
## Mit Zonen-Arbeit (Holzfäller/Sammler): läuft durchs Tor in die Zone, sammelt ein paar Einheiten,
## bringt sie zum Feuer und läuft wieder los. Arbeitet nur, solange die Zone hell ist und keine
## Belagerung droht. Draußen können Gegner ihn angreifen – verletzt flieht er heim.
## Steinbrecher holen Stein von den Felsen der Zone.
## Mit Bogen (aus der Werkstatt) schießt er draußen selbst auf Gegner in der Nähe.
## Geht eine Feuerstelle bald aus, bringt er Holz hin (Holzfäller in der Nähe direkt aus ihrer Ladung).
## Nebenbei: Ist er draußen im Lichtkreis einer Fackel/Feuerstelle, die unter 50 % ist, legt er kurz
## 1 Holz nach (aus seiner Ladung, sonst aus dem Lager) und macht dann weiter.
## v0.3 – Eigenleben: Name, 1–2 Eigenschaften (resident_data.gd), Stimmung 0–100, manchmal verbunden
## mit einem anderen Bewohner (Geschwister/Paar). Stirbt der Verbundene, trauert er.
## Gute Stimmung: arbeitet schneller. Verzweifelt: arbeitet halb so schnell und verlässt vielleicht die Festung.
class_name Resident
extends Node3D

const HpBar := preload("res://scripts/hp_bar.gd")
const DamageNumber := preload("res://scripts/damage_number.gd")
const ArrowScript := preload("res://scripts/arrow.gd")

enum State { HOME, OUT, WORK, BACK, _GONE3, _GONE4, _GONE1, _GONE2, DEFEND, LIFE, CARRY, BUILD, HELP, _GONE5, WATCH, HEAL, FOLLOW }

const GATE_IN := Vector3(0, 0, -9.5)     # innen vor dem Tor
const GATE_OUT := Vector3(0, 0, -15.0)   # draußen vor dem Tor

var job: Node3D = null             # Gebäude, in dem er arbeitet (oder null)
var sleep_q := -1.0                # Schlafqualität der letzten Nacht (0–1,15; −1 = noch nicht geschlafen), elfter Chat
var mourns := ""                   # um wen er trauert (Grabbesuch auf dem Friedhof)
var wgear := {}                    # 15. Chat: getragene Ausrüstung (Wachhelm, Schild, Lederwams) für Patrouille/Wache
var sleep_place := ""              # wo er zuletzt geschlafen hat ("Haus", "am Feuer")
var zone_id := ""                  # Zonen-Arbeit: in welcher Zone ("" = keine)
var zone_kind := ""                # "wood" (Holzfäller), "food" (Sammler) oder "stone" (Steinbrecher)
var _alt_zone := ""                # Ausweich-Arbeit: in der eigenen Zone ist nichts mehr zu holen -> hilft hier
var _alt_kind := ""
var _alt_check := 0.0
var hp := 0.0
var cargo := 0                      # getragene Einheiten
var cargo_kind := "wood"            # was er gerade trägt
var has_bow := false                # trägt einen Bogen (verteilt von der Festung)
var auto_job := false               # Zonen-Arbeit selbst gewählt (zählt weiter als "frei")
var res_name := ""                  # Name (v0.3)
var traits: Array = []              # Eigenschaften, z. B. ["flink"]
var mind := ResidentMind.new(self)  # 30.12.: Botenstoffe, Erinnerungen, Meinung über den Hüter (resident_mind.gd)
var mood: float:                    # Stimmung 0–100, berechnet aus den Botenstoffen
	get: return mind.mood()
var bond_name := ""                 # mit wem verbunden ("" = niemand)
var bond_kind := ""                 # "Geschwister" oder "Paar"
var madness := 0.0                  # Pilz-Wahn 0–100 (23.12.): steigt mit Pilzen, sinkt mit anderem Essen und am Altar
var prayed_day := 0                 # an diesem Tag hat er schon gebetet
var grief := 0.0                    # s Trauer übrig
# --- eigenes Leben (v0.4) ---
var satiety := 80.0                 # Sättigung 0–100 (sinkt, Essen füllt auf)
var energy := 100.0                 # Kraft 0–100 (sinkt im Wachsein, Schlaf füllt auf)
var combat := 0.0                   # Kampf-Stufe 0–5 (Training am Übungsplatz, Schießen von Turm und Mauer)
var meals: Array = []               # letzte Mahlzeiten (Sorten) – für die Abwechslung (neunter Chat)
var forged := false                # 24.12.: im Glut-Ritual geschmiedet (Emberforged)
var skills := {}                    # Können (Wunsch Max): Art -> Übungszeit in s, siehe SKILLS / skill_level()
var age := 99999.0                  # s seit der Geburt (Kinder: < Config.child_grow)
var house: Node3D = null            # eigenes Haus (oder null)
var pantry := 0.0                   # Nahrung im eigenen Haus
var pantry_veg := 0.0               # … davon Gemüse aus dem Garten (macht nicht wahnsinnig)
var courtship := 0.0                # gemeinsame Zeit am Feuer mit einem möglichen Partner
var pocket_ore := 0                # 22. Chat: Eisenerz aus den Grauen Klippen (wird mit der Ladung abgegeben)
var activity := ""                  # was er gerade tut (für das Menü)
var _name_label: Label3D
var state := State.HOME

var _path: Array[Vector3] = []
var _target := Vector3.ZERO
var _wait := 0.0
var _gather_t := 0.0
var _chop := ""                    # Holz: laufender Axthieb (Axthieb.POSES) oder "geht" zur nächsten Stelle am Baum
var _chop_was := ""                # … im letzten Bild
var _chop_t := 0.0                 # Arbeit seit dem letzten Hieb (in Holz)
var _struck := false               # die Axt ist gerade eingeschlagen (resident_body)
var _node: Node3D = null           # Pilzstelle, an der er gerade sammelt (Sammler)
var _tree := -1                    # Baum, an dem er gerade hackt (Holzfäller)
var _fleeing := false
var has_dagger := false             # selbst geschnitzter Steindolch (Freizeit-Projekt, zehnter Chat)
var dagger_wood := 0                # dafür selbst geschlagenes Holz (0/1)
var dagger_stone := 0               # dafür selbst gebrochener Stein (0/1)
var pocket_arrows := 0             # beiläufig eingesammelte Pfeile (zehnter Chat), kommen im Lager an, sobald er drinnen ist
var _detour_pile: Node3D = null    # Pfeilhaufen, zu dem er gerade einen kleinen Schlenker macht
var _detour_t := 0.0
var _exp_goal := Vector3.INF       # Wegsuche (17. Chat): für diesen Wegpunkt wurden Zwischenpunkte gesucht …
var _exp_n := 0                    # … und so viele davon stehen noch vor ihm in _path
var _scared_t := 0.0               # s: nach einem Angriff bleibt er so lange im Dorf (Wunsch Max, achter Chat)
var _flash := 0.0
var _rng := RandomNumberGenerator.new()
var _work_face := 0.0               # 50. Chat: Blickrichtung am Arbeitsplatz (building.staff.work_place)
var fig: Figur                       # 42. Chat: Bauer mit Skelett (Quaternius-Kleidung), beim ersten Bild gebaut
var _hp_bar: Node3D
var _load_mesh: MeshInstance3D
var _load_mat := StandardMaterial3D.new()
var _load_bm := false
var _bow_mesh: MeshInstance3D
var _ghost_t := 0.0                 # s, in denen er Häuser nicht umgeht (war festgehangen)
var _prog_t := 0.0
var _prog_pos := Vector3.ZERO
var _carry := {}                    # Träger-Auftrag (Etappe 3): {from, to, good, n, phase 0 = hin / 1 = zurück, got}

## Teilsysteme (20.12. aus dieser Datei ausgelagert, je eigene Datei resident_*.gd):
var routine := ResidentRoutine.new(self)    # Freizeit-Wahl, Essen, Schlafen, Sitzplatz, Nachtarbeit, Ansporn
var duty := ResidentDuty.new(self)          # Freizeit-Pflicht (Holz, Brei, Essen), Bitten an den Hüter, Gedanken
var haul := ResidentHaul.new(self)          # Tragen, Träger des Helden, an Baustellen bauen
var fight := ResidentFight.new(self)        # Bogen, Steg und Wache, Hilfe, Fischer-Wache, Heiler
var body := ResidentBody.new(self)          # Figur-Animation, Karren, Wachausrüstung


func _ready() -> void:
	add_to_group("residents")
	add_to_group("prey")
	_rng.randomize()
	hp = Config.resident_hp
	# Ladung auf dem Rücken (nur sichtbar, wenn er etwas trägt)
	_load_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.45, 0.3, 0.3)
	_load_mesh.mesh = bm
	_load_mesh.material_override = _load_mat
	_load_mesh.position = Vector3(0, 1.15, -0.3)
	_load_mesh.visible = false
	add_child(_load_mesh)
	# Bogen auf dem Rücken (nur sichtbar, wenn er einen trägt)
	_bow_mesh = MeshInstance3D.new()
	var bow := BoxMesh.new()
	bow.size = Vector3(0.06, 1.1, 0.06)
	_bow_mesh.mesh = bow
	var bow_mat := StandardMaterial3D.new()
	bow_mat.albedo_color = Color(0.55, 0.35, 0.18)
	_bow_mesh.material_override = bow_mat
	_bow_mesh.position = Vector3(0.22, 1.15, -0.22)
	_bow_mesh.rotation.z = 0.35
	_bow_mesh.visible = false
	add_child(_bow_mesh)
	_hp_bar = Node3D.new()
	_hp_bar.set_script(HpBar)
	add_child(_hp_bar)
	_hp_bar.setup(0.8)
	_hp_bar.position.y = 2.2
	_hp_bar._fill.material_override.albedo_color = Color(0.4, 0.85, 0.4)
	# Hungerleiste: dünn, weiß, unter der Lebensleiste
	_hunger_bar = Node3D.new()
	_hunger_bar.set_script(HpBar)
	add_child(_hunger_bar)
	_hunger_bar.setup(0.8)
	_hunger_bar.scale = Vector3(0.8, 0.45, 0.8)
	_hunger_bar.position.y = 2.1
	_hunger_bar._fill.material_override.albedo_color = Color(0.95, 0.95, 0.95)
	# Energieleiste: dünn, gelb, unter der Hungerleiste
	_energy_bar = Node3D.new()
	_energy_bar.set_script(HpBar)
	add_child(_energy_bar)
	_energy_bar.setup(0.8)
	_energy_bar.scale = Vector3(0.8, 0.45, 0.8)
	_energy_bar.position.y = 2.0
	_energy_bar._fill.material_override.albedo_color = Color(1.0, 0.82, 0.25)
	_name_label = Label3D.new()
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.fixed_size = true
	_name_label.pixel_size = 0.0008
	_name_label.font_size = 26
	_name_label.outline_size = 8
	_name_label.position.y = 2.5
	_name_label.visible = false
	add_child(_name_label)
	body._build_cart()
	_pick_home_target()


## Name, Eigenschaften usw. setzen (von der Festung, gleich nach dem Erschaffen).
func setup_identity(d: Dictionary) -> void:
	res_name = d.get("name", "Nameless")
	wits = int(d.get("wits", ResidentData.roll_wits(_rng)))
	traits = Array(d.get("traits", []))
	mind.load_from(d)
	bond_name = d.get("bond", "")
	bond_kind = d.get("bond_kind", "")
	grief = float(d.get("grief", 0.0))
	madness = float(d.get("madness", 0.0))
	prayed_day = int(d.get("prayed", 0))
	sick = float(d.get("sick", 0.0))
	satiety = float(d.get("satiety", _rng.randf_range(45.0, 95.0)))   # verschieden satt -> essen nicht alle gleichzeitig
	energy = float(d.get("energy", 100.0))
	shift_off = float(d.get("shift", _rng.randf_range(-Config.shift_spread, Config.shift_spread)))
	sleep_q = float(d.get("sleep_q", -1.0))
	mourns = str(d.get("mourns", ""))
	wgear.clear()
	for g in d.get("wgear", []):
		if GearData.WATCH.has(str(g)):
			wgear[str(g)] = true
	body._show_wgear()
	sleep_place = str(d.get("sleep_place", ""))
	pocket_arrows = int(d.get("pocket_arrows", 0))
	var dg: Array = d.get("dagger", [false, 0, 0])
	has_dagger = bool(dg[0])
	dagger_wood = int(dg[1])
	dagger_stone = int(dg[2])
	meals = Array(d.get("meals", [])).map(func(x): return str(x))
	combat = float(d.get("combat", 0.0))
	forged = bool(d.get("forged", false))
	skills = {}
	var sk: Dictionary = d.get("skills", {})
	for k in sk:
		skills[str(k)] = float(sk[k])
	age = float(d.get("age", 99999.0))
	pantry = float(d.get("pantry", 0.0))
	pantry_veg = float(d.get("pantry_veg", 0.0))
	hp = float(d.get("hp", max_hp()))
	_update_hp_bar()
	routine._update_size()


func identity() -> Dictionary:
	var fort := get_tree().get_first_node_in_group("fortress") if is_inside_tree() else null
	return {"name": res_name, "wits": wits, "traits": traits, "mind": mind.store(), "bond": bond_name, "bond_kind": bond_kind,
			"grief": grief, "madness": madness, "prayed": prayed_day, "sick": sick, "hp": hp, "shift": shift_off, "satiety": satiety, "energy": energy, "meals": meals.duplicate(), "combat": combat, "age": age,
			"pantry": pantry, "pantry_veg": pantry_veg, "skills": skills.duplicate(), "forged": forged, "pocket_arrows": pocket_arrows,
			"sleep_q": sleep_q, "sleep_place": sleep_place, "mourns": mourns, "wgear": wgear.keys(),
			"dagger": [has_dagger, dagger_wood, dagger_stone],
			"house": fort.huts.find(house) if fort and house else -1}


const MAD := ["", "hears the mushrooms", "talks to the mushrooms", "lost to the mushrooms"]


## Pilz-Wahn wie beim Helden: 0 klar, 1 ab 25, 2 ab 50, 3 ab 75.
func mad_stage() -> int:
	return clampi(int(madness / 25.0), 0, 3)


## Gegessen: Pilze treiben in den Wahn, alles andere holt zurück.
func digest(pilze: float, other: float) -> void:
	var was := mad_stage()
	madness = clampf(madness + pilze * Config.shroom_madness - other * Config.sane_food, 0.0, 100.0)
	if mad_stage() > was:
		_fort().life.went_mad(self)


## Der Hüter hat e erschlagen (enemy_base.gd).
func keeper_killed(e: Node3D) -> void:
	mind.keeper_killed(e)


func has_trait(t: String) -> bool:
	return traits.has(t)


func max_hp() -> float:
	var m := Config.resident_hp
	if has_trait("zaeh"):
		m *= 1.5
	if has_trait("kraenklich"):
		m *= 0.75
	m *= 1.0 + 0.1 * floorf(combat)   # Kampftraining macht zäher
	m *= [1.0, 1.0, Config.proven_hp, Config.forged_hp][rank()]
	if is_child():
		m *= 0.5
	if wgear.has("wachhelm"):
		m += Config.watch_helm_hp      # 15. Chat: Ausrüstung statt fest +50 % für Patrouillen
	if wgear.has("lederwams"):
		m += Config.watch_vest_hp
	return m


## Arbeitstempo: Stimmung, Trauer, Fleiß.
func efficiency() -> float:
	var e := 1.0
	if mood >= 75.0:
		e = 1.15
	elif mind.spent:
		e = 0.5
	if mind.cover_day == _fort().day:
		e *= Config.cover_work   # 30.12.: springt für einen Erschöpften ein
	if grief > 0.0:
		e *= 0.6
	if has_trait("fleissig"):
		e *= 1.25
	if energy < 25.0:
		e *= 0.6   # übermüdet
	if forged:
		e *= Config.forged_work
	if routine._overtime:
		e *= Config.overtime_speed   # 18.12.: Nachtarbeit im Dunkeln
	if _rally_t > 0.0:
		e *= 1.0 + _rally_haste
	if spurred():
		e *= 1.0 + Config.hero_spur  # 18.12.: Ansporn – der Held ist in der Nähe
	return e


## 18.12. (Max): Ansporn – steht der Held nah dabei, arbeitet er schneller.
func spurred() -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	return p != null and Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() \
			< Config.hero_spur_range


## --- Können (Wunsch Max): Wer etwas oft tut, wird darin besser und schneller. ---
## Übungszeit in Sekunden je Art; Stufe n ist erreicht nach Config.skill_xp_base × (1 + 2 + … + n) s.
## Jede Stufe macht Config.skill_bonus schneller (Kampf: wie bisher combat, +20 % Schaden je Stufe).
const SKILLS := {"bauen": "Build", "holz": "Wood", "sammeln": "Gather", "feld": "Fieldwork", "vieh": "Livestock",
		"handwerk": "Crafts", "tragen": "Carrying", "kampf": "Combat", "heilen": "Healing"}


func skill_level(cat: String) -> int:
	if cat == "kampf":
		return int(combat)
	var xp: float = skills.get(cat, 0.0)
	var n := 0
	while n < Config.skill_max and xp >= Config.skill_xp_base * (n + 1) * (n + 2) / 2.0:
		n += 1
	return n


## 24.12. (Max: Bewohner sollen stärker werden, und man sieht es ihnen an): 1 Newcomer, 2 Proven (durch Übung),
## 3 Emberforged (Glut-Ritual, routine.start_forge).
const RANKS := ["", "Newcomer", "Proven", "Emberforged"]


func rank() -> int:
	if forged:
		return 3
	return 2 if not is_child() and SKILLS.keys().any(func(k): return skill_level(k) >= Config.proven_level) else 1


## Tempo-Faktor durch Übung (1 = ungeübt).
func skill_factor(cat: String) -> float:
	if cat == "" or cat == "kampf":
		return 1.0
	return 1.0 + Config.skill_bonus * skill_level(cat)


## sec Sekunden geübt. Neue Stufe -> kurze Anzeige über dem Kopf.
func train(cat: String, sec: float) -> void:
	if cat == "" or sec <= 0.0 or is_child():
		return
	var before := skill_level(cat)
	if cat == "kampf":
		combat = minf(combat + sec / Config.train_seconds_per_level, float(Config.combat_max))
	else:
		skills[cat] = skills.get(cat, 0.0) + sec
	var now := skill_level(cat)
	if now > before:
		_number("%s %d" % [SKILLS[cat], now], Color(1, 0.85, 0.45))
		var f := _fort()
		if f and Sfx.audible(global_position):
			f.message.emit("%s has improved: %s level %d" % [res_name, SKILLS[cat], now])
		accomplish(Config.pride_skill)   # 24. Chat: besser werden macht ein klein wenig stolz


## 24. Chat (Wunsch Max): etwas geschafft (Arbeit oder Freizeit) bzw. besser geworden -> Stolz, gibt Antrieb.
## work = gewöhnliche Arbeit, die oft vorkommt: zählt höchstens alle Config.pride_work_cooldown s.
func accomplish(amount: float, work := false) -> void:
	if is_child() or amount <= 0.0:
		return
	mind.accomplish(amount, work)


## Kurz für Menüs: "Bauen 2, Holz 1" (nur geübte Arten).
func skills_text() -> String:
	var parts := []
	for k in SKILLS:
		var l := skill_level(k)
		if l > 0:
			parts.append("%s %d" % [SKILLS[k], l])
	return ", ".join(parts)


func appetite() -> float:
	var a := 1.0
	if has_trait("vielfrass"):
		a = 2.0
	elif has_trait("genuegsam"):
		a = 0.5
	return a * (0.5 if is_child() else 1.0)


func _speed() -> float:
	return Config.worker_speed * _walk() * (Config.trait_fast if has_trait("flink") else 1.0) * (1.0 + _rally_spd if _rally_t > 0.0 else 1.0)


## Tagesabschnitt dieses Bewohners; bei Sturmglocke (fortress.defense.bell_on) Nachtruhe – alle gehen heim.
func _ph() -> String:
	var f := _fort()
	if f.defense.bell_on:
		return "night"
	var p: String = "work" if routine._overtime else f.phase(shift())
	return "free" if p == "work" and mind.rest_day == f.day else p   # 30.12.: freier Tag


## Schubkarre (Technik): schneller unterwegs.
func _walk() -> float:
	var f := _fort()
	return f.crafting.walk_factor() if f else 1.0


func carry_cap() -> int:
	var f := _fort()
	return roundi(Config.worker_carry * (f.crafting.carry_load(job if body._has_cart() else null) / float(Config.carrier_load) if f else 1.0)) \
			+ (2 if has_trait("kraeftig") else 0)


## Weigert er sich gerade hinauszugehen? (Ängstlich bei schlechter Stimmung)
func refuses() -> bool:
	return not forged and has_trait("aengstlich") and mood < 40.0 and loyalty < 70.0   # 19.12.: wer dem Hüter treu ist, geht trotzdem


## Kurzbeschreibung für Menüs: "Hanna (Flink, Zäh)"
func title() -> String:
	var names := traits.map(func(t): return ResidentData.trait_name(t))
	return "%s (%s)" % [res_name, ", ".join(names)] if not names.is_empty() else res_name


func has_zone_job() -> bool:
	return zone_id != ""


## Frei = von Max in kein Gebäude eingeteilt (selbstständige Helfer zählen als frei).
func is_free() -> bool:
	if sick > 0.0:
		return false
	return job == null and not haul.porter and (not has_zone_job() or auto_job) and not is_child()


## Tut er gerade etwas Anstrengendes? (Wunsch Max, 1.12.: Energie sinkt nur dann.)
## Holz fällen, Stein brechen, sammeln, tragen, bauen, kämpfen/verteidigen, üben, im Gebäude arbeiten,
## Fackeln versorgen, am eigenen Haus/Garten arbeiten. Herumstehen, Reden, Essen, Spielen nicht.
func is_working() -> bool:
	if on_break or _lying:
		return false
	match state:
		State.WORK, State.BACK, State.CARRY, State.BUILD, State.DEFEND, State.HELP, State.WATCH, State.HEAL, State.FOLLOW:
			return true
		State.LIFE:
			return _act in ["garden_build", "garden", "forage", "train", "dagger", "practice"]
		State.HOME:
			var f := _fort()
			return job != null and is_instance_valid(job) and job.built and not job.resting \
					and job.workers.has(self) and f != null and _ph() == "work"
	return false


## Steht er draußen vor der Mauer (dort können Gegner ihn erreichen)?
func is_exposed() -> bool:
	return global_position.z < -12.3


## Schläft er sicher hinter Türen (im Haus) oder hat er sich verbarrikadiert? Dann kommen Eindringlinge nicht an ihn heran.
func is_sheltered() -> bool:
	if sick > 0.0 or get_tree().get_first_node_in_group("siege").barricaded():
		return true
	return _act == "sleep" and _lying and house != null


func is_alive() -> bool:
	return hp > 0.0


## Darf er gerade in seiner Zone arbeiten?
func can_work() -> bool:
	if _alt_zone != "" and not Zones.is_lit(get_tree(), _alt_zone):
		_alt_zone = ""   # Ausweich-Zone ist dunkel geworden: wieder die eigene Arbeit
		_alt_kind = ""
	return has_zone_job() and Zones.is_lit(get_tree(), wz()) and not Zones.recalled(get_tree()) and not refuses() and not mind.shuns(wz()) \
			and on_shift() and not is_child() and _scared_t <= 0.0 \
			and not (job and is_instance_valid(job) and job.hut_kind() != "" and job.staff.role_index(self) >= 2)   # 56. Chat: Helfer bleiben an der Hütte


## Gebäude-Arbeit zuteilen (von der Festung).
func assign(building: Node3D) -> void:
	if building == job:
		return
	if state == State.HEAL and (building == null or building.kind != "infirmary"):
		_go_home()   # 27. Chat: kein Heiler mehr
	job = building
	# Holzfäller-/Sammlerhütte: gearbeitet wird draußen hinter der Mauer, rund um die Hütte (wie in einer Zone)
	if job and job.hut_kind() != "":
		set_zone_job(Zones.hut_id(job), job.hut_kind())
	elif zone_id.begins_with("b:"):
		set_zone_job("", "")
	if state == State.HOME:
		_pick_home_target()


## Zonen-Arbeit zuteilen ("" = keine).
func set_zone_job(id: String, kind: String, auto := false) -> void:
	auto_job = auto and id != ""
	if id == zone_id and kind == zone_kind:
		return
	zone_id = id
	zone_kind = kind
	_alt_zone = ""
	_alt_kind = ""
	_node = null
	_tree = -1
	if not state in [State.HOME, State.DEFEND, State.CARRY, State.BUILD, State.LIFE]:   # 30.12.: neue Arbeit stört die Freizeit nicht
		_go_home()


## Getroffen (draußen – oder im Lager, wenn das Tor gefallen ist).
func take_damage(amount: float, _from: Node3D = null) -> void:
	if not is_alive():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < _invuln_until:
		_number("protected", Color(0.55, 0.8, 1.0))
		return   # Letzter Wall (20. Chat)
	var hero := get_tree().get_first_node_in_group("player")
	if hero and hero.has_method("torch_cover"):
		amount *= 1.0 - hero.torch_cover(global_position)   # Fackelträger (20. Chat)
	if fight.iron:
		amount *= 1.0 - Config.iron_block
	if wgear.has("schild"):
		amount *= 1.0 - Config.watch_shield_block   # 15. Chat: Schild
	if _shield > 0.0:   # Schutzwall fängt zuerst ab
		var a := minf(_shield, amount)
		_shield -= a
		amount -= a
		_update_hp_bar()
		if _shield_thorns > 0.0 and _from != null and is_instance_valid(_from) and _from.is_in_group("enemies"):
			_from.take_damage(a * _shield_thorns, self)
		if amount <= 0.0:
			_number("blocked", Color(0.55, 0.8, 1.0))
			return
	hp = maxf(hp - amount, minf(hp, max_hp() * Config.gate_guard_floor) if fight.behind_gate() \
			else float(get_tree().get_first_node_in_group("siege").barricaded()))   # Einbruch: ab raid_deaths stirbt keiner mehr
	if hp <= 0.0 and Unmaking.spare(self):
		hp = max_hp() * 0.4
		_guard_until = now + 4.0
	if now < _guard_until and hp < max_hp() * 0.2:   # Letzter Wall: unverwundbar statt sterben
		hp = max_hp() if _guard_full else maxf(hp, 1.0)
		_guard_until = 0.0
		_invuln_until = now + Config.laststand_guard
		Lights.cold_flash(global_position, 2.5, Color(0.55, 0.75, 1.0), 2.0)
	_flash = 0.12
	Sfx.play_at("hurt", global_position, -8.0)
	_number(str(roundi(amount)), Color(1, 0.35, 0.3))
	var seen: bool = hero == null or Lights.hero_can_see(global_position, hero)
	var away := global_position - _from.global_position if is_instance_valid(_from) else Vector3.ZERO
	if hp <= 0.0:
		Blood.burst(get_parent(), global_position + Vector3(0, 1.0, 0), away, 0.9, seen)
	else:
		Blood.hit(get_parent(), global_position + Vector3(0, 1.0, 0), away, clampf(amount / max_hp(), 0.1, 0.8), seen)
	_update_hp_bar()
	mind.attacked_by(_from, clampf(amount / max_hp(), 0.0, 1.0))
	_fort().hearth.fire("dorn", global_position)
	if hp <= 0.0:
		var fort := get_tree().get_first_node_in_group("fortress")
		if fort:
			fort.kill_resident("%s was killed outside." if is_exposed() else "%s was killed in the camp.", self)
		return
	# Hilfe (zehnter Chat): Bewohner in der Nähe kommen dazu
	if _from != null and is_instance_valid(_from) and _from.is_in_group("enemies"):
		fight._call_help(_from)
	if (state == State.HELP or fight.iron) and hp > max_hp() * Config.help_flee_hp * mind.nerve():
		return   # wer hilft oder in Eisen steht, kämpft weiter, bis er selbst schwer verletzt ist
	if fight.behind_gate():
		return   # hält seinen Platz, solange das Tor steht
	# Angegriffen (Wunsch Max, achter Chat): jeder flieht ins Dorf – weg vom Angreifer, nach hinten ins Lager
	# (draußen erst durchs Tor). Wachen und Schützen auf dem Turm halten ihren Platz.
	if _from != null and is_instance_valid(_from) and not fight.is_guard() and state != State.DEFEND:
		_flee_from(_from)
		return
	# verletzt: Ladung bleibt, aber sofort zurück in die Festung
		_fleeing = true
	elif state != State.HOME and not _fleeing:
		_fleeing = true
		_go_home()


## --- Pause (Wunsch Max): Energie unter 15 % -> er setzt sich hin, bis sie wieder bei 60 % ist. ---
## Was er gerade tat (Auftrag, Ladung, Arbeit), bleibt erhalten – nach der Pause macht er dort weiter.
func _can_break() -> bool:
	if routine._seat_b != null:
		return false   # 55. Chat (Max): wer am Tisch sitzt, isst zu Ende (und erholt sich dabei)
	if _lying or _fleeing or routine._overtime or is_exposed() or state == State.DEFEND or satiety < Config.hungry_below:
		return false   # Nachtarbeit: keine Pause – wer müde ist, geht schlafen
	if state == State.LIFE and _act in ["sleep", "eat"]:
		return false
	var f := _fort()
	if f and _ph() == "night":
		return false
	return true


func _start_break() -> void:
	on_break = true
	rotation.z = 0.0
	# 25. Chat (Wunsch Max): nicht mehr irgendwo stehen bleiben – erst ans Lagerfeuer, an eine Feuerstelle
	# oder nach Hause (was am nächsten ist), dort sitzen, danach zurück an die alte Stelle.
	_brk_from = global_position
	_brk_path = _path.duplicate()
	_brk_act = activity
	var spot := _rest_spot()
	_number("Break", Color(0.55, 0.8, 1.0))
	if global_position.distance_to(spot) < 1.0:
		_brk_sit()
	else:
		_path_to(spot)
		_brk_phase = 1
		activity = "goes on break " + _brk_where


## Nächster Ruheplatz: Lagerfeuer, brennende Feuerstelle im Lager oder das eigene Haus.
func _rest_spot() -> Vector3:
	var best := _around(_fort().FIRE_POS, 2.2, 3.2)   # Lagerfeuer
	_brk_where = "to the campfire"
	var bd := global_position.distance_to(best)
	if house != null and is_instance_valid(house) and house.has_method("bed_pos"):
		var hp_: Vector3 = house.bed_pos()
		if global_position.distance_to(hp_) < bd:
			best = hp_
			_brk_where = "home"
	return best


func _brk_sit() -> void:
	_brk_phase = 2
	position.y = -0.35   # sitzt
	activity = "takes a break " + {"to the campfire": "at the campfire", "to the fire pit": "at the fire pit", "home": "at home"}.get(_brk_where, "")


## true = Pause läuft weiter (diesen Frame nichts anderes tun).
func _break_step(delta: float) -> bool:
	var f := _fort()
	var stop: bool = state == State.DEFEND or _fleeing or (f != null and _ph() == "night") \
			or satiety < Config.hungry_below
	if stop:
		_end_break()
		return false
	match _brk_phase:
		1:   # unterwegs zum Ruheplatz
			energy = minf(energy + Config.energy_break_rate * 0.3 * delta, 100.0)
			if _follow_path(delta, _speed() * 0.8):
				_brk_sit()
		3:   # zurück an die alte Stelle
			if _follow_path(delta, _speed()):
				_end_break()
				return false
		_:   # sitzt
			energy = minf(energy + Config.energy_break_rate * delta, 100.0)
			if energy >= Config.energy_break_until:
				if not _lying:
					position.y = 0.0
				if _brk_from.distance_to(global_position) > 0.6:
					_path_to(_brk_from)
					_brk_phase = 3
					activity = "goes back to work"
				else:
					_end_break()
					return false
	return true


## restore = den alten Weg wiederherstellen (false, wenn gleich ein neuer Auftrag kommt: Flucht, Hilfe).
func _end_break(restore := true) -> void:
	on_break = false
	if not _lying:
		position.y = 0.0
	if restore and _brk_phase != 0:
		_path = _brk_path.duplicate()
		if _path.is_empty() and _brk_from.distance_to(global_position) > 0.6:
			_path.append(_brk_from)   # z. B. mitten in der Nacht abgebrochen: der alte Platz bleibt Ziel
		_exp_n = 0
		_exp_goal = Vector3.INF
		activity = _brk_act
	_brk_phase = 0


## Eindringlinge im Lager: weg vom Angreifer, nach hinten ans Ende des Lagers (Verlorene sind langsamer).
func _flee_from(enemy: Node3D) -> void:
	if fight.is_guard():
		return   # Wachen (Etappe 10) halten ihren Platz am Tor und wehren sich mit dem Speer
	if state == State.DEFEND:
		fight.stop_defend()
	if state == State.LIFE:
		routine._end_life()
	if state == State.BUILD:
		haul._stop_build()
	var outside := is_exposed()
	haul.drop_carry()
	if on_break:
		_end_break(false)
	_stand_up()
	var away := global_position - enemy.global_position
	away.y = 0.0
	var x := clampf(global_position.x + signf(away.x) * 6.0, -62.0, 62.0)   # Lagerrand (Construction.BUILD_MIN/MAX − 2 m)
	state = State.BACK
	_fleeing = true
	_scared_t = Config.resident_flee_time
	rotation.z = 0.0
	_path.clear()
	if outside or global_position.z < -11.0:
		_path.append(GATE_OUT)            # draußen: erst durchs Tor (Ladung bleibt dabei)
		_path.append(GATE_IN)
		x = clampf(x, -12.0, 12.0)
	_path.append(Vector3(x, 0, 23.0))
	activity = "flees into the village" if outside else "flees from the intruders"
	if randf() < 0.5:
		Sfx.play_at("scream", global_position, 0.0, 0.1)   # 22. Chat


func _process(delta: float) -> void:
	_ally_step(delta)
	if fight._on_watch and state != State.WATCH:
		fight._leave_watch()   # anderswohin gerufen (Hilfe, Verteidigung …): erst herunter
	_flash -= delta
	_scared_t -= delta
	body._fig_step(delta)
	if sick > 0.0:
		_sick_step(delta)
		return
	var loaded: bool = cargo > 0 or (state == State.CARRY and _carry.get("got", 0) > 0)
	var driving := body._has_cart() and (state == State.CARRY or (state == State.BACK and cargo > 0))
	var sheaf: bool = loaded and not driving and state == State.CARRY and _carry["good"] == "getreide"
	body.show_sheaf(sheaf)
	_load_mesh.visible = loaded and not driving and not sheaf
	if body._cart.visible != driving:
		body._cart.visible = driving
	body._cart_load_mesh.visible = driving and loaded
	if not _load_bm and _load_mesh.visible:
		_swap_load_mesh()
	_bow_mesh.visible = has_bow
	_update_name_label()
	_hunger_bar.set_fraction(maxf(satiety / 100.0, 0.002))
	if satiety < Config.hungry_below:
		_hunger_bar._fill.material_override.albedo_color = Color(1, 0.55, 0.45) if fmod(Time.get_ticks_msec() / 400.0, 2.0) < 1.0 else Color(0.95, 0.95, 0.95)
	else:
		_hunger_bar._fill.material_override.albedo_color = Color(0.95, 0.95, 0.95)
	_energy_bar.set_fraction(maxf(energy / 100.0, 0.002))
	if on_break:
		_energy_bar._fill.material_override.albedo_color = Color(0.55, 0.8, 1.0)   # erholt sich: hellblau
	elif energy < Config.energy_break_at + 10.0:
		_energy_bar._fill.material_override.albedo_color = Color(1, 0.5, 0.2) if fmod(Time.get_ticks_msec() / 400.0, 2.0) < 1.0 else Color(1.0, 0.82, 0.25)
	else:
		_energy_bar._fill.material_override.albedo_color = Color(1.0, 0.82, 0.25)
	if routine._seat_b and _path.is_empty() and state == State.LIFE:
		energy = minf(energy + Config.energy_break_rate * delta, 100.0)   # 55. Chat (Max): Sitzen erholt wie eine Pause
	if on_break:
		if _break_step(delta):
			return
	elif energy < Config.energy_break_at and _can_break():
		_start_break()
		return
	_life_tick -= delta
	if _life_tick <= 0.0:
		_life_tick = 0.5
		routine._life_decide()
	if has_bow and is_exposed():
		fight._defend(delta)
	match state:
		State.HOME:
			_home(delta)
		State.OUT:
			if not can_work():
				_go_home()
			elif _follow_path(delta, _speed()):
				state = State.WORK
				_node = null
		State.WORK:
			_work(delta)
		State.BACK:
			if _follow_path(delta, _speed() * (1.6 if _fleeing else 1.0)):
				_arrive_home()
		State.DEFEND:
			fight._defend_step(delta)
		State.LIFE:
			routine._life_step(delta)
		State.CARRY:
			haul._carry_step(delta)
		State.BUILD:
			haul._build_step(delta)
		State.HELP:
			fight._help_step(delta)
		State.WATCH:
			fight._watch_step(delta)
		State.HEAL:
			fight._heal_step(delta)
		State.FOLLOW:
			haul._follow_step(delta)


## Drinnen: heilen, ums Feuer bummeln bzw. am Gebäude arbeiten; mit Zonen-Arbeit wieder losgehen.
func _home(delta: float) -> void:
	if hp < max_hp():
		var rate := Config.resident_heal_per_second * (0.5 if has_trait("kraenklich") else 1.0)
		hp = minf(hp + rate * delta, max_hp())
		_update_hp_bar()
	_wait -= delta
	if haul.porter and _ph() != "night" and cargo == 0 and _scared_t <= 0.0 and satiety >= Config.hungry_below:
		haul.start_follow()
		return
	if _wait <= 0.0 and _wants_arrow_trip() and not is_exposed():
		_path_to(_fort().store_near(global_position).drop_spot(_rng))
		state = State.BACK   # bringt die Pfeile zum Lagerplatz, dann zurück
		activity = "brings %d arrows to storage" % pocket_arrows
		return
	if fight.is_healer() and _wait <= 0.0 and fight._healer_ready():
		fight._start_heal()
		return
	if fight.is_watch() and _wait <= 0.0 and fight._watch_ready():
		fight._start_watch()
		return
	if can_work() and _wait <= 0.0 and hp >= max_hp() * 0.6:
		# erst schauen, ob dort überhaupt eine freie Stelle ist (sonst läuft er umsonst hin und her)
		var fz := _fort()
		if fz and wk() != "wood" and not fz.labor.zone_has(wz(), wk(), self):
			var alt: Array = fz.labor.fallback_for(self)
			if alt.is_empty():
				_wait = 8.0
				return
			_find_other_work()
			return
		_go_out()
		return
	var to := _target - global_position
	to.y = 0
	if to.length() > 0.2:
		_step_towards(_target, 1.6, delta)
	else:
		if body._at_work_place():
			rotation.y = lerp_angle(rotation.y, _work_face, minf(delta * 6.0, 1.0))
			global_position = global_position.move_toward(Vector3(_target.x, global_position.y, _target.z), delta * 0.2)   # rückt beim Mähen nach
		if _wait <= 0.0:
			_pick_home_target()


## In der Zone: Baum bzw. Pilzstelle suchen, hinlaufen, hacken/sammeln, mit voller Ladung heim.
func _work(delta: float) -> void:
	if not can_work():
		_go_home()
		return
	var forest := get_tree().get_first_node_in_group("forest")
	var spot := Vector3.INF
	if wk() == "wood":
		if forest == null or not Zones.tree_in_zone(get_tree(), wz(), _tree) \
				or cargo == 0 and not forest.marked.has(_tree) and forest.nearest_marked(self) >= 0:   # Baum muss in SEINER Zone stehen; Bauplatz geht vor
			# nur Bäume, die sicher im Licht der Zone (bzw. im Hain) stehen
			_tree = Zones.nearest_tree(get_tree(), wz(), 0.0, self)
		if _tree >= 0:
			spot = forest.tree_pos(_tree)
	else:
		if _node == null or not is_instance_valid(_node) or not _node.is_available() or _taken_by_other(_node):
			_node = _find_node()
			_gather_t = 0.0
		if _node:
			spot = _node.global_position
	if spot == Vector3.INF:
		# nichts mehr zu holen: mit dem, was er hat, abladen – dann überlegen, was sonst gebraucht wird
		if cargo > 0:
			_go_home()
		else:
			_find_other_work()
		return
	# Ausweich-Arbeit: ab und zu schauen, ob es in der eigentlichen Zone wieder etwas gibt
	if _alt_kind != "":
		_alt_check -= delta
		if _alt_check <= 0.0:
			_alt_check = 10.0
			var f := get_tree().get_first_node_in_group("fortress")
			if f and f.labor.zone_has(zone_id, zone_kind, self) and cargo == 0:
				_alt_zone = ""
				_alt_kind = ""
				_number("back to own work", Color(0.8, 0.9, 1.0))
				_node = null
				_tree = -1
				_go_out()
				return
	var to := spot - global_position
	to.y = 0
	var reach: float = _node.reach() if wk() == "stone" and _node else 0.95
	var fort := get_tree().get_first_node_in_group("fortress")
	var tools: float = fort.crafting.tool_factor(wk()) / fort.crafting.tool_speed() if fort else 1.0
	if wk() == "wood":
		var got := chop(_tree, tools, carry_cap() - cargo, delta)
		if got > 0:
			if fort:
				fort.crafting.wear_tools(got)
			cargo += got
			cargo_kind = "wood"
			_load_mat.albedo_color = Color(0.5, 0.32, 0.18)
		if cargo >= carry_cap():
			_go_home()
		return
	if to.length() > reach:
		_step_towards(spot, _speed(), delta)
		return
	_gather_t += delta
	if wk() == "food":
		face(spot, delta)
	var need: float = Config.worker_gather_seconds / (efficiency() * skill_factor("sammeln")) * tools
	if _gather_t >= need if wk() != "food" else body.picked(_gather_t, need):
		_gather_t = 0.0
		train("sammeln", Config.worker_gather_seconds)
		var ok: bool = _node.take_one(false) if wk() == "stone" else _node.take_one()   # Stein: Klang im Takt der Hacke (_fig_step)
		if ok and wk() == "stone" and _node.get("ore") == true and _rng.randf() < Config.ore_chance:
			pocket_ore += 1   # 22. Chat: Erzader in den Grauen Klippen
			_number("+1 iron ore", Color(0.85, 0.55, 0.4))
		if ok:
			if fort:
				fort.crafting.wear_tools(1.0)
			cargo += 1
			cargo_kind = wk()
			_load_mat.albedo_color = {"food": Color(0.45, 0.85, 0.75), "stone": Color(0.6, 0.6, 0.65)}[wk()]
		if cargo >= carry_cap():
			_go_home()


## Holz machen: zu der Stelle gehen, an der der Baum gerade ist (forest.work_at), und zuhauen; gearbeitet wird mit jedem
## Hieb, der trifft. tools = Faktor der Werkzeuge auf die Zeit, most = so viel kann er noch tragen. Gibt das Holz zurück.
func chop(tree: int, tools: float, most: int, delta: float) -> int:
	var forest := get_tree().get_first_node_in_group("forest")
	var w: Array = forest.work_at(tree, self)
	var to: Vector3 = w[0] - global_position
	to.y = 0
	_chop = "geht"
	if to.length() > (0.4 if _chop_was.begins_with("Hieb") else 0.25):
		_step_towards(w[0], _speed(), delta)
		return 0
	face(w[1], delta)
	if w[2] == "":
		return 0                      # der Baum fällt gerade
	_chop = w[2]
	_chop_t += delta / (Config.worker_gather_seconds / (efficiency() * skill_factor("holz")) * tools)
	if not _struck:
		return 0
	_struck = false
	var got: int = forest.hit(tree, self, _chop_t, most)
	_chop_t = 0.0
	if got > 0:
		train("holz", Config.worker_gather_seconds * got)
	return got


## Nächste volle Pilzstelle bzw. Fels (Steinbrecher) in seiner Zone.
func _find_node() -> Node3D:
	var best: Node3D = null
	var best_d := INF
	var group := "rocks" if wk() == "stone" else "resources"
	for r in get_tree().get_nodes_in_group(group):
		if (wk() == "stone" or r.kind == wk()) and r.is_available() and Zones.node_in_zone(get_tree(), wz(), r) \
				and not _taken_by_other(r):
			var d := global_position.distance_to(r.global_position)
			if d < best_d:
				best_d = d
				best = r
	if best:
		best.set_meta("claim", self)
	return best


## Ist diese Fundstelle schon von einem anderen Bewohner belegt? (Wunsch Max: auf eine Stelle reicht einer –
## vorher stürmten alle auf eine Pilzstelle, sobald sie nachgewachsen war.)
func _taken_by_other(node: Node3D) -> bool:
	var f := _fort()
	return f != null and Labor.claimed_by_other(node, self)


func _go_out() -> void:
	state = State.OUT
	_fleeing = false
	_path.clear()
	var forest := get_tree().get_first_node_in_group("forest")
	var m: int = forest.nearest_marked(self) if wk() == "wood" and not is_exposed() else -1
	if m >= 0:   # Bauplatz des Dorfrats: gleich hin, nicht erst zum Hain
		_tree = m
		_path.append(forest.tree_pos(m).move_toward(global_position, 2.0))
		return
	if wz() == "hain":
		if is_exposed():   # von draußen erst durchs Tor herein
			_path.append(GATE_OUT)
			_path.append(GATE_IN)
	elif not is_exposed():
		_path.append(GATE_IN)
		_path.append(GATE_OUT)
	_path.append(Zones.center(get_tree(), wz()) + Vector3(_rng.randf_range(-1.5, 1.5), 0, _rng.randf_range(1.0, 2.0)))


func _go_home() -> void:
	_stand_up()
	state = State.BACK
	rotation.z = 0.0
	_path.clear()
	if global_position.z < -11.0:
		_path.append(GATE_OUT)
		_path.append(GATE_IN)
	var fort := _fort()
	if cargo > 0 and fort:
		_path.append(fort.store_near(global_position if _path.is_empty() else GATE_IN).drop_spot(_rng))   # mit Ladung zuerst zum Lager
		return
	var a := _rng.randf_range(-PI * 0.8, -PI * 0.2)   # Seite des Feuers zum Tor hin
	_path.append(fort.FIRE_POS + Vector3(cos(a), 0, sin(a)) * 3.0 if fort else Vector3.ZERO)


## Am Feuer angekommen: Ladung abgeben.
func _arrive_home() -> void:
	_drop_pocket_arrows()
	_drop_pocket_ore()
	state = State.HOME
	_fleeing = false
	_wait = 2.0
	if cargo > 0:
		var fort := get_tree().get_first_node_in_group("fortress")
		if fort:
			var load := {cargo_kind: cargo}
			for k in haul.cargo_more:
				load[k] = load.get(k, 0) + haul.cargo_more[k]
			haul.cargo_more = {}
			var gave: Dictionary = fort.deposit(load)
			var n: int = gave[cargo_kind]
			if n > 0:
				accomplish(Config.pride_work, true)
				_number("+%d %s" % [n, {"wood": "Wood", "food": "Food", "stone": "Stone"}[cargo_kind]],
						{"wood": Color(1, 0.75, 0.45), "food": Color(0.5, 1, 0.85), "stone": Color(0.8, 0.8, 0.9)}[cargo_kind])
		cargo = 0
	_pick_home_target()


## Wird vom Pfeil aufgerufen.
func hit(target: Node3D, amount: float, ctx: Dictionary) -> void:
	if is_instance_valid(target) and target.is_alive():
		target.take_damage(amount, self)
		_fort().defense.kindle(target)
		if not target.is_alive():
			Chronicle.slew(res_name, _fort().day)
		if ctx.has("burn") and target.is_alive():   # Brandpfeile vom Schützensteg
			target.ignite(ctx["burn"], Config.ember_burn_time)


## Läuft die Wegpunkte ab. Gibt true zurück, wenn das Ende erreicht ist.
func _follow_path(delta: float, speed: float) -> bool:
	if _path.is_empty():
		return true
	_detour_t -= delta
	if _detour_t <= 0.0:
		_detour_t = 0.5
		_arrow_detour()
	_expand_path()
	if _step_towards(_path[0], speed, delta):
		_path.pop_front()
		if _exp_n > 0:
			_exp_n -= 1
		else:
			_exp_goal = Vector3.INF
		if _detour_pile != null:
			_take_pocket_arrows()
	return _path.is_empty()


## Wegsuche (17. Chat): Vor dem nächsten Wegpunkt einmal fragen, ob ein besserer Weg über das Raster führt
## (Wege, im Dorf auf den Wabenkanten, um Häuser herum). Die Zwischenpunkte kommen vorne in _path.
func _expand_path() -> void:
	if _exp_n > 0 and _path.size() > _exp_n and _path[_exp_n] == _exp_goal:
		return                        # folgt gerade den eingeschobenen Punkten
	if _exp_n == 0 and _path[0] == _exp_goal:
		return                        # schon gefragt: geradeaus
	_exp_n = 0
	var f := _fort()
	if f == null or f.paths == null:
		return
	var goal: Vector3 = _path[0]
	var grid: Node3D = f.paths_for(goal)   # 30. Chat: auch draußen (um Türme), dort mit dem Raster vor der Mauer
	if grid != f.paths_for(global_position):
		return                        # Mauer dazwischen: der Weg führt ohnehin durchs Tor
	var pts: PackedVector3Array = grid.route(global_position, goal)
	if grid.busy:
		return                        # zu viele Suchen in diesem Bild: im nächsten Bild noch einmal
	_exp_goal = goal
	for k in range(pts.size() - 1, -1, -1):
		_path.push_front(pts[k])
	_exp_n = pts.size()


## Beiläufig Pfeile einsammeln (Wunsch Max, zehnter Chat): Liegt ein Pfeilhaufen nur einen kleinen Schlenker vom Weg
## entfernt (höchstens Config.arrow_detour m Umweg bis zum nächsten Wegpunkt), geht er kurz hin und nimmt sie mit.
## Drinnen im Lager kommen sie dann ins Lager. Nicht bei Belagerung, auf der Flucht, beim Tragen von Pfeilen oder als Kind.
func _arrow_detour() -> void:
	_drop_pocket_arrows()
	if _detour_pile != null or _fleeing or is_child() or _path.is_empty() or pocket_arrows >= Config.arrow_carry \
			or Config.arrow_detour <= 0.0 or state == State.DEFEND or _carry.get("good", "") == "pfeile":
		return
	var sg := get_tree().get_first_node_in_group("siege")
	if sg and sg.get("active"):
		return
	var next: Vector3 = _path[0]
	var direct := _flat(global_position, next)
	for p in get_tree().get_nodes_in_group("arrow_piles"):
		if p.is_queued_for_deletion() or p.output_free("pfeile") < 1.0:
			continue
		var pp: Vector3 = p.global_position
		if (pp.z > -12.0) != (global_position.z > -12.0) or (pp.z > -12.0) != (next.z > -12.0):
			continue   # nicht durch die Mauer hindurch
		if _flat(global_position, pp) + _flat(pp, next) - direct <= Config.arrow_detour:
			_detour_pile = p
			_path.push_front(pp)
			return


## Eingesammelte Pfeile (Wunsch Max, elfter Chat): kommen erst ins Lager, wenn er ohnehin am Lagerplatz vorbeikommt.
## Ab Config.arrow_return_at Pfeilen geht er extra hin (_home bzw. Freizeit „arrows“).
func _drop_pocket_arrows() -> void:
	if pocket_arrows <= 0:
		return
	var f0 := _fort()
	if f0 and _flat(global_position, f0.store_near(global_position).global_position) < 4.0:
		f0.add_good("pfeile", float(pocket_arrows))
		_number("%d arrows handed in" % pocket_arrows, Color(1, 0.9, 0.7))
		pocket_arrows = 0


## Volle Tasche: extra zum Lagerplatz.
func _wants_arrow_trip() -> bool:
	var f0 := _fort()
	return pocket_arrows >= Config.arrow_return_at and f0 != null and not is_child()


func _take_pocket_arrows() -> void:
	var p := _detour_pile
	_detour_pile = null
	if not is_instance_valid(p) or p.is_queued_for_deletion() or _flat(global_position, p.global_position) > 1.5:
		return
	var n := int(minf(floorf(p.output_free("pfeile")), Config.arrow_carry - pocket_arrows))
	if n <= 0:
		return
	p.output["pfeile"] = p.output.get("pfeile", 0.0) - n
	p.update_label()
	pocket_arrows += n
	_number("+%d arrows" % n, Color(1, 0.9, 0.7))


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Ein Schritt Richtung Ziel. true = angekommen.
## Gebäude sind fest (Wunsch Max): Steht eins im Weg, geht er außen herum (fortress.construction.avoid).
func _step_towards(target: Vector3, speed: float, delta: float) -> bool:
	var to := target - global_position
	to.y = 0
	if to.length() <= 0.25:
		return true
	var f := _fort()
	if f and f.paths:
		speed *= f.road_speed_at(global_position)   # Wege (17. Chat; 23. Chat: auch draußen)
	var step := to.normalized() * minf(speed * delta, to.length())
	# hängt er an einer Hausecke fest (kommt seit 2 s kaum voran), geht er kurz einfach durch
	_ghost_t -= delta
	_prog_t += delta
	if _prog_t >= 2.0:
		if global_position.distance_to(_prog_pos) < speed * 0.5:
			_ghost_t = 2.5
		_prog_pos = global_position
		_prog_t = 0.0
	if f and _ghost_t <= 0.0:
		step = f.construction.avoid(global_position, target, step)
	if f and f.paths:
		f.paths_for(global_position).walked(global_position, step.length())   # 34./39. Chat: so entstehen die Wege
	global_position += step
	if step.length_squared() > 0.000001:
		rotation.y = atan2(step.x, step.z)
	return false


func face(p: Vector3, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, atan2(p.x - global_position.x, p.z - global_position.z), minf(delta * 6.0, 1.0))


func _pick_home_target() -> void:
	if job and is_instance_valid(job) and BuildingData.is_outwork(job.kind):
		_target = _around(_fort().FIRE_POS, 2.2, 3.2)   # 22. Chat: Arbeit draußen – drinnen bummelt er am Feuer, nicht an der Mauer
	elif job and job.staff.inside_work(self):   # 52. Chat: nur einer arbeitet draußen, die anderen gehen durch die Tür hinein
		var wp: Array = job.staff.work_place(0)
		_target = wp[0] - wp[2] * 1.1 + Vector3(wp[2].z, 0, wp[2].x) * 0.7
		_work_face = wp[1]
	elif job:   # 50. Chat: fester Platz vor dem Gebäude, wo man ihn arbeiten sieht (Farm: am Beet)
		var wp: Array = job.staff.work_place(maxi(job.workers.find(self), 0))
		_target = wp[0]
		_work_face = wp[1]
	else:
		_target = _around(_fort().FIRE_POS, 2.2, 3.2)
	_wait = maxf(_wait, _rng.randf_range(2.0, 5.0))


func _number(text: String, col: Color) -> void:
	var num := Label3D.new()
	num.set_script(DamageNumber)
	num.setup(0, col, true)   # Meldungen über den Köpfen klein (Wunsch Max)
	num.text = text
	get_parent().add_child(num)
	num.global_position = global_position + Vector3(0, 2.2, 0)


## Name über dem Kopf: sichtbar, wenn der Hüter in der Nähe ist (Farbe = Stimmung).
## 27. Chat: Last auf dem Rücken als Blender-Kiste „verkohlt“ (Bretter in der Farbe des Guts).
func _swap_load_mesh() -> void:
	_load_bm = true
	_load_mesh.material_override = null
	_load_mesh.mesh = BlenderModel.crate_mesh()
	_load_mat.vertex_color_use_as_albedo = true
	_load_mesh.set_surface_override_material(BlenderModel.crate_wood(), _load_mat)
	_load_mesh.scale = Vector3(0.45 / 0.74, 0.3 / 0.55, 0.3 / 0.52)
	_load_mesh.position = Vector3(0, 0.85, -0.3)


## 30.12. (Max: Dorf übersichtlicher): Namen nur noch bei denen, die etwas haben (Trauer, Wahn, Angst), nah am Helden.
func _update_name_label() -> void:
	var player := get_tree().get_first_node_in_group("player")
	var near: bool = player != null and global_position.distance_to(player.global_position) < 6.5
	var state: String = "grieving" if grief > 0.0 else MAD[mad_stage()] if mad_stage() > 0 else "afraid" if refuses() else ""
	var word := get_tree().get_first_node_in_group("sprueche")
	var show := near and state != "" or _flash > 0.0 or (word != null and word.get_parent() == self)   # wer spricht, zeigt seinen Namen
	if _name_label.visible != show:
		_name_label.visible = show
	if show:
		_name_label.text = res_name + (" (%s)" % state if state != "" else "")
		_name_label.modulate = ResidentData.mood_color(mood)


## Sagt etwas: Worte über dem Kopf, ploppen auf und verwehen nach ein paar s. Es spricht höchstens einer.
func shout(text: String) -> void:
	speak(self, text)


static func speak(who: Node3D, text: String) -> void:
	who.get_tree().call_group("sprueche", "queue_free")
	var l := Label3D.new()
	l.add_to_group("sprueche")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.no_depth_test = true
	l.render_priority = 20
	l.outline_render_priority = 19
	l.pixel_size = 0.0009
	l.font_size = 40
	l.outline_size = 14
	l.line_spacing = -4.0
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	l.offset.y = 30.0   # über dem Namensschild
	l.position.y = 2.5
	l.modulate = Color(0.93, 0.88, 0.79)
	l.outline_modulate = Color(0.02, 0.015, 0.01, 0.9)
	l.text = text
	l.width = 560.0                # so passt ein langer Satz auch hochkant ganz ins Bild
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	who.add_child(l)
	var tw := l.create_tween()
	l.scale = Vector3.ONE * 0.6
	tw.tween_property(l, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(clampf(1.6 + text.length() * 0.04, 2.6, 4.2))
	tw.tween_property(l, "modulate:a", 0.0, 0.7)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.7)
	tw.parallel().tween_property(l, "position:y", 2.75, 0.7)
	tw.tween_callback(l.queue_free)


## 22. Chat: Eisenerz aus den Grauen Klippen kommt mit ins Lager.
func _drop_pocket_ore() -> void:
	if pocket_ore <= 0:
		return
	var f := _fort()
	if f:
		f.add_good("eisenerz", float(pocket_ore))
	pocket_ore = 0


# --- Ausweich-Arbeit --------------------------------------------------------------

## Zone und Art, in der er gerade wirklich arbeitet (eigene Zuteilung oder Ausweich-Arbeit).
func wz() -> String:
	return _alt_zone if _alt_zone != "" else zone_id


func wk() -> String:
	return _alt_kind if _alt_kind != "" else zone_kind


## In der Zone ist nichts mehr zu holen: das Lager fragen, was sonst gebraucht wird, und dort helfen.
## Gibt es nirgends etwas Sinnvolles, geht er heim ans Feuer und ruht etwas, statt draußen herumzustehen.
func _find_other_work() -> void:
	var fort := get_tree().get_first_node_in_group("fortress")
	var alt: Array = fort.labor.fallback_for(self) if fort else []
	if alt.is_empty():
		_alt_zone = ""
		_alt_kind = ""
		_go_home()
		_wait = 25.0   # erst später wieder hinaus
		_number("nothing to do – resting by the fire", Color(0.8, 0.8, 0.8))
		return
	var z: String = alt[0]
	var k: String = alt[1]
	if z == zone_id and k == zone_kind:
		_alt_zone = ""
		_alt_kind = ""
	else:
		_alt_zone = z
		_alt_kind = k
		_alt_check = 10.0
		_number("helping with: %s" % {"wood": "Wood", "food": "Food", "stone": "Stone"}[k], Color(0.8, 0.9, 1.0))
	_node = null
	_tree = -1
	_go_out()


# --- Eigenes Leben (v0.4) -----------------------------------------------------------
# Tagesablauf (fortress.phase()): Arbeitszeit – Freizeit – Nachtruhe.
# In der Freizeit sorgt jeder für sich: essen, Holz fürs eigene Haus hacken und bauen, Nahrung für den eigenen
# Vorrat sammeln, am Übungsplatz trainieren, am Feuer zusammensitzen (daraus werden Paare). Nachts wird geschlafen.
# Kinder spielen am Feuer, bis sie erwachsen sind. Bei Belagerung (und schon beim Vorzeichen) gilt: alle heim.

var _act := ""                      # aktuelle Freizeit-Tätigkeit
var _act_t := 0.0
var _life_tick := 0.0
var wits := 3                      # 19.12.: Klugheit 1–5 (unsichtbar, Max) – wie gut er wählt und wie weit er vorausschaut
var loyalty: float:                # 19.12.: Treue zum Hüter 0–100 = seine Meinung aus Erinnerungen: flieht seltener, kämpft besser
	get: return mind.opinion()
var thought := ""                  # was er gerade denkt (Bewohner-Menü), aus dem echten Grund seiner Wahl
var _lying := false
var _hunger_bar: Node3D
var _energy_bar: Node3D            # Energie (Wunsch Max): gelb, unter der Hungerleiste
var on_break := false              # macht gerade Pause (Energie unter Config.energy_break_at)
var _brk_phase := 0                # 25. Chat: 1 = geht zum Ruheplatz, 2 = sitzt, 3 = geht zurück
var _brk_from := Vector3.ZERO      # … hier war er vor der Pause
var _brk_path: Array[Vector3] = [] # … diesen Weg hatte er vor
var _brk_act := ""
var _brk_where := ""


## Abwechslung (neunter Chat): verschiedene Sorten in den letzten Mahlzeiten …
func diet_sorts() -> int:
	var seen := {}
	for m in meals:
		seen[m] = true
	return seen.size()


## … und wie viele Stufen Bonus das gibt (3 Sorten = 1, 5 Sorten = 3): je Stufe Config.diet_energy Energie pro Mahlzeit.
func diet_bonus() -> int:
	return maxi(diet_sorts() - Config.diet_free, 0)


func is_child() -> bool:
	return age < Config.child_grow


func combat_factor() -> float:
	return (1.0 + 0.2 * floorf(combat)) * (Config.forged_damage if forged else 1.0) * (1.0 + _rally_dmg if _rally_t > 0.0 else 1.0) * (0.9 + loyalty / 500.0)   # Treue ±10 %


## Angriffstempo (Wunsch Max): ungeübt langsam (× attack_slow_start auf die Pause zwischen zwei Angriffen),
## mit jeder Kampf-Übung schneller, bei Stufe 5 normal. Gleitend, nicht nur ganze Stufen.
func attack_interval_factor() -> float:
	var f := lerpf(Config.attack_slow_start, 1.0, clampf(combat / maxf(Config.combat_max, 1.0), 0.0, 1.0))
	if _rally_t > 0.0:
		f /= 1.0 + _rally_haste   # Weckruf
	return f


# --- Segen des Helden (zwölfter Chat): Weckruf, Handauflegen, Schutzwall ---
var _rally_t := 0.0
var _rally_dmg := 0.0
var _rally_haste := 0.0
var _rally_spd := 0.0
var _shield := 0.0
var _shield_t := 0.0
var _shield_thorns := 0.0


func ally_rally(dmg: float, haste: float, spd: float, t: float, word := "Rally!") -> void:
	_rally_t = t
	_rally_dmg = dmg
	_rally_haste = haste
	_rally_spd = spd
	_number(word, Color(1, 0.8, 0.35))


var _guard_until := 0.0              # Letzter Wall (20. Chat)
var _guard_full := false
var _invuln_until := 0.0


func ally_guard(t: float, full: bool) -> void:
	_guard_until = Time.get_ticks_msec() / 1000.0 + t
	_guard_full = full


func ally_missing() -> float:
	return max_hp() - hp


func ally_heal(amount: float) -> void:
	if not is_alive():
		return
	var h := minf(amount, max_hp() - hp)
	if h <= 0.0:
		return
	hp += h
	Run.count("saved", 0.25)   # 19.12. Ahnengruft: vom Helden geheilt (4× = ein Geretteter)
	_update_hp_bar()
	_number("+%d" % roundi(h), Color(0.4, 1, 0.5))


## Das Dorffeuer heilt ihn (hearth_runes.gd) und kürzt sein Krankenlager.
func mend(share: float) -> void:
	sick = maxf(sick - 120.0 * share, 0.01) if sick > 0.0 else 0.0
	hp = minf(hp + max_hp() * share, max_hp())
	_update_hp_bar()
	_number("mended", Color(0.4, 1, 0.5))


func ally_shield(amount: float, t: float, thorns: float) -> void:
	_shield = maxf(_shield, amount)
	Run.count("saved", 0.25)   # 19.12. Ahnengruft: vom Helden geschützt
	_shield_t = t
	_shield_thorns = thorns
	_update_hp_bar()
	_number("Shield", Color(0.55, 0.8, 1.0))


func _ally_step(delta: float) -> void:
	_rally_t -= delta
	_shield_t -= delta
	if _shield_t <= 0.0 and _shield > 0.0:
		_shield = 0.0
		_update_hp_bar()


## Lebensbalken mit weißem Schild (25. Chat): Schild zählt wie zusätzliches Leben;
## übersteigen Leben + Schild das Maximum, wird der Balken auf die Summe gestaucht.
func _update_hp_bar() -> void:
	if _hp_bar == null:
		return
	var total := maxf(max_hp(), hp + _shield)
	_hp_bar.set_fraction(hp / total, _shield / total)


func _fort() -> Node3D:
	return get_tree().get_first_node_in_group("fortress")


## 52. Chat (Max): Jeder fängt etwas früher oder später an und hört entsprechend früher/später auf (shift_off).
## Bäcker fangen immer früh an. Die Nachtschicht ist um Config.night_shift_offset verschoben: arbeitet nachts,
## hat morgens frei und schläft mittags. Gibt die Verschiebung seines Tagesablaufs in s an (für fortress.phase()).
var shift_off := 0.0
func shift() -> float:
	if night_shift():
		return Config.night_shift_offset + shift_off
	if job != null and is_instance_valid(job) and job.kind == "bakery":
		return -Config.baker_early
	return shift_off


## Nachtschicht: In Wirtshaus, Wachstube und Köhlerei arbeitet ab 2 Leuten der zuletzt eingeteilte nachts.
func night_shift() -> bool:
	return job != null and is_instance_valid(job) and job.needs_night_shift() and job.workers.size() >= 2 \
			and job.workers.back() == self


## Für das Menü: „Frühaufsteher“, „Langschläfer“, „Nachtschicht“ (sonst leer).
func shift_text() -> String:
	if routine._overtime:
		return "Overtime"
	if night_shift():
		return "Night shift"
	var s := shift()
	return "Early riser" if s < -Config.shift_spread / 2.0 else ("Late sleeper" if s > Config.shift_spread / 2.0 else "")


## Hat er gerade Arbeitszeit (nach seinem eigenen Tagesablauf)?
func on_shift() -> bool:
	if sick > 0.0:
		return false
	var f := _fort()
	return f == null or _ph() == "work"


## Weg zu einem Ziel – durch das Tor, wenn die Mauer dazwischen liegt.
func _path_to(target: Vector3) -> void:
	_path.clear()
	var inside := not is_exposed() and global_position.z > -12.0
	var t_inside := target.z > -12.0
	if inside and not t_inside:
		_path.append(GATE_IN)
		_path.append(GATE_OUT)
	elif not inside and t_inside:
		_path.append(GATE_OUT)
		_path.append(GATE_IN)
	_path.append(target)


func _around(center: Vector3, r0: float, r1: float) -> Vector3:
	var a := _rng.randf() * TAU
	return center + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(r0, r1)


## Mercy Ward (26.12.): überlebt schwer verletzt und liegt dort so viele Sekunden im Bett.
var sick := 0.0
var _sickbed: Array = []           # [Fußende, Kopfende]

func fall_sick(secs: float) -> void:
	haul.drop_carry()
	if on_break:
		_end_break(false)
	if state == State.LIFE:
		routine._end_life()
	if state == State.BUILD:
		haul._stop_build()
	fight.stop_defend()
	_stand_up()
	_path.clear()
	state = State.HOME
	_fleeing = false
	hp = 1.0
	sick = secs


func _sick_step(delta: float) -> void:
	var ward: Building = _fort().way("infirmary_a")
	sick -= delta
	if sick <= 0.0 or ward == null:
		sick = 0.0
		_stand_up()
		if not _sickbed.is_empty():
			global_position = ward.work_spot() if ward else _sickbed[0]
		_sickbed = []
		hp = maxf(hp, max_hp() * 0.6)
		_update_hp_bar()
		_go_home()
		return
	if _sickbed.is_empty():   # auch nach dem Laden
		_sickbed = ward.staff.free_bed()
		_lie_down()
	activity = "lies in the Mercy Ward"
	var d: Vector3 = _sickbed[0] - _sickbed[1]
	global_position = _sickbed[0]
	rotation.y = atan2(d.x, d.z)


func _lie_down() -> void:
	_lying = true
	rotation.x = -PI / 2.0
	position.y = 0.3


func _stand_up() -> void:
	if routine._seat_b:
		if is_instance_valid(routine._seat_b):
			routine._seat_b.staff.free_seat(self)
		routine._seat_b = null
	if _lying:
		_lying = false
		rotation.x = 0.0
		position.y = 0.0
	rotation.z = 0.0

