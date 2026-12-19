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
extends Node3D

const HpBar := preload("res://scripts/hp_bar.gd")
const DamageNumber := preload("res://scripts/damage_number.gd")
const ArrowScript := preload("res://scripts/arrow.gd")
const BuildingDefs := preload("res://scripts/fortress/building.gd")   # 22. Chat: is_outwork/is_outside_kind

enum State { HOME, OUT, WORK, BACK, DELIVER, TEND, _GONE1, _GONE2, DEFEND, LIFE, CARRY, BUILD, HELP, PATROL, WATCH, HEAL, FOLLOW }

const GATE_IN := Vector3(0, 0, -9.5)     # innen vor dem Tor
const GATE_OUT := Vector3(0, 0, -15.0)   # draußen vor dem Tor

var job: Node3D = null             # Gebäude, in dem er arbeitet (oder null)
var sleep_q := -1.0                # Schlafqualität der letzten Nacht (0–1,15; −1 = noch nicht geschlafen), elfter Chat
var mourns := ""                   # um wen er trauert (Grabbesuch auf dem Friedhof)
var patrol_spear := false          # Patrouille: eigener Speer aus dem Lager (elfter Chat)
var wgear := {}                    # 15. Chat: getragene Ausrüstung (Wachhelm, Schild, Lederwams) für Patrouille/Wache
var _wgear_meshes := {}
var _patrol_target: Node3D = null
var _patrol_scan := 0.0
var _patrol_wait := 0.0
var _patrol_i := 0
var _patrol_hit_ms := -100000      # wann die Patrouille zuletzt angegriffen wurde (dann wehrt sie sich weiter)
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
var mood := 60.0                    # Stimmung 0–100
var bond_name := ""                 # mit wem verbunden ("" = niemand)
var bond_kind := ""                 # "Geschwister" oder "Paar"
var grief := 0.0                    # s Trauer übrig
var pride := 0.0                    # 24. Chat: Stolz (Stimmung +, klingt ab) – siehe accomplish()
var pride_cd := 0.0                 # s bis Arbeit wieder Stolz bringt
# --- eigenes Leben (v0.4) ---
var satiety := 80.0                 # Sättigung 0–100 (sinkt, Essen füllt auf)
var energy := 100.0                 # Kraft 0–100 (sinkt im Wachsein, Schlaf füllt auf)
var combat := 0.0                   # Kampf-Stufe 0–5 (Training am Übungsplatz, Schießen von Turm und Mauer)
var meals: Array = []               # letzte Mahlzeiten (Sorten) – für die Abwechslung (neunter Chat)
var skills := {}                    # Können (Wunsch Max): Art -> Übungszeit in s, siehe SKILLS / skill_level()
var age := 99999.0                  # s seit der Geburt (Kinder: < Config.child_grow)
var house: Node3D = null            # eigenes Haus (oder null)
var pantry := 0.0                   # Nahrung im eigenen Haus
var courtship := 0.0                # gemeinsame Zeit am Feuer mit einem möglichen Partner
var pocket_ore := 0                # 22. Chat: Eisenerz aus den Grauen Klippen (wird mit der Ladung abgegeben)
var activity := ""                  # was er gerade tut (für das Menü)
var _name_label: Label3D
var _cart: Node3D                   # Karren seines Gebäudes (nur beim Tragen sichtbar, 15.12.)
var _cart_load_mesh: MeshInstance3D
var state := State.HOME

var _path: Array[Vector3] = []
var _target := Vector3.ZERO
var _wait := 0.0
var _gather_t := 0.0
var _node: Node3D = null           # Pilzstelle, an der er gerade sammelt (Sammler)
var _tree := -1                    # Baum, an dem er gerade hackt (Holzfäller)
var _fleeing := false
var has_dagger := false             # selbst geschnitzter Steindolch (Freizeit-Projekt, zehnter Chat)
var dagger_wood := 0                # dafür selbst geschlagenes Holz (0/1)
var dagger_stone := 0               # dafür selbst gebrochener Stein (0/1)
var _no_dagger := 0.0
var _help_target: Node3D = null     # Gegner, gegen den er einem anderen Bewohner hilft
var _help_t := 0.0
var _hit_cd := 0.0
var pocket_arrows := 0             # beiläufig eingesammelte Pfeile (zehnter Chat), kommen im Lager an, sobald er drinnen ist
var _detour_pile: Node3D = null    # Pfeilhaufen, zu dem er gerade einen kleinen Schlenker macht
var _detour_t := 0.0
var _exp_goal := Vector3.INF       # Wegsuche (17. Chat): für diesen Wegpunkt wurden Zwischenpunkte gesucht …
var _exp_n := 0                    # … und so viele davon stehen noch vor ihm in _path
var _scared_t := 0.0               # s: nach einem Angriff bleibt er so lange im Dorf (Wunsch Max, achter Chat)
var _flash := 0.0
var _rng := RandomNumberGenerator.new()
var _work_face := 0.0               # 50. Chat: Blickrichtung am Arbeitsplatz (building.work_place)
var fig: Figur                       # 42. Chat: Bauer mit Skelett (Quaternius-Kleidung), beim ersten Bild gebaut
var _last_pos := Vector3.ZERO
var _hp_bar: Node3D
var _load_mesh: MeshInstance3D
var _load_mat := StandardMaterial3D.new()
var _load_bm := false
var _bow_mesh: MeshInstance3D
var _shoot_cd := 0.0
var _delivery: Node3D = null        # Feuerstelle, zu der er Holz bringt
var _delivery_wood := 0
var _delivery_good := "holz"        # was er bringt: Holz, Holzkohle (Laterne) oder eine Laterne (elfter Chat)
var _work_after_delivery := false  # Holzfäller: nach dem Abliefern weiterarbeiten
var _tend: Node3D = null            # Fackel/Feuerstelle, an der er gerade nebenbei nachlegt
var _tend_prev := 0                 # was er vorher gemacht hat
var _tend_t := 0.0
var _tend_cd := 0.0
var _site: Node3D = null            # Baustelle, an der er gerade baut (Etappe 4)
var _ghost_t := 0.0                 # s, in denen er Häuser nicht umgeht (war festgehangen)
var _prog_t := 0.0
var _prog_pos := Vector3.ZERO
var _carry := {}                    # Träger-Auftrag (Etappe 3): {from, to, good, n, phase 0 = hin / 1 = zurück, got}


func _ready() -> void:
	add_to_group("residents")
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
	_build_wgear_meshes()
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
	_build_cart()
	_pick_home_target()


## Name, Eigenschaften usw. setzen (von der Festung, gleich nach dem Erschaffen).
func setup_identity(d: Dictionary) -> void:
	res_name = d.get("name", "Nameless")
	wits = int(d.get("wits", ResidentData.roll_wits(_rng)))
	loyalty = float(d.get("loyalty", 50.0))
	traits = Array(d.get("traits", []))
	mood = float(d.get("mood", Config.mood_start))
	bond_name = d.get("bond", "")
	bond_kind = d.get("bond_kind", "")
	grief = float(d.get("grief", 0.0))
	pride = float(d.get("pride", 0.0))
	satiety = float(d.get("satiety", _rng.randf_range(45.0, 95.0)))   # verschieden satt -> essen nicht alle gleichzeitig
	energy = float(d.get("energy", 100.0))
	overwork = float(d.get("overwork", 0.0))
	shift_off = float(d.get("shift", _rng.randf_range(-Config.shift_spread, Config.shift_spread)))
	sleep_q = float(d.get("sleep_q", -1.0))
	mourns = str(d.get("mourns", ""))
	patrol_spear = bool(d.get("patrol_spear", false))
	wgear.clear()
	for g in d.get("wgear", []):
		if GearData.WATCH.has(str(g)):
			wgear[str(g)] = true
	_show_wgear()
	sleep_place = str(d.get("sleep_place", ""))
	pocket_arrows = int(d.get("pocket_arrows", 0))
	var dg: Array = d.get("dagger", [false, 0, 0])
	has_dagger = bool(dg[0])
	dagger_wood = int(dg[1])
	dagger_stone = int(dg[2])
	meals = Array(d.get("meals", [])).map(func(x): return str(x))
	combat = float(d.get("combat", 0.0))
	skills = {}
	var sk: Dictionary = d.get("skills", {})
	for k in sk:
		skills[str(k)] = float(sk[k])
	age = float(d.get("age", 99999.0))
	pantry = float(d.get("pantry", 0.0))
	hp = float(d.get("hp", max_hp()))
	_update_hp_bar()
	_update_size()


func identity() -> Dictionary:
	var fort := get_tree().get_first_node_in_group("fortress") if is_inside_tree() else null
	return {"name": res_name, "wits": wits, "loyalty": loyalty, "traits": traits, "mood": mood, "bond": bond_name, "bond_kind": bond_kind,
			"grief": grief, "pride": pride, "hp": hp, "shift": shift_off, "satiety": satiety, "energy": energy, "overwork": overwork, "meals": meals.duplicate(), "combat": combat, "age": age,
			"pantry": pantry, "skills": skills.duplicate(), "pocket_arrows": pocket_arrows,
			"sleep_q": sleep_q, "sleep_place": sleep_place, "mourns": mourns, "patrol_spear": patrol_spear, "wgear": wgear.keys(),
			"dagger": [has_dagger, dagger_wood, dagger_stone],
			"house": fort.huts.find(house) if fort and house else -1}


func has_trait(t: String) -> bool:
	return traits.has(t)


func max_hp() -> float:
	var m := Config.resident_hp
	if has_trait("zaeh"):
		m *= 1.5
	if has_trait("kraenklich"):
		m *= 0.75
	m *= 1.0 + 0.1 * floorf(combat)   # Kampftraining macht zäher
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
	elif mood < 25.0:
		e = 0.5
	if grief > 0.0:
		e *= 0.6
	if has_trait("fleissig"):
		e *= 1.25
	if energy < 25.0:
		e *= 0.6   # übermüdet
	if is_exposed() and escorted():
		e *= 1.0 + Config.escort_speed   # 22. Chat: Begleitschutz
	if _overtime:
		e *= Config.overtime_speed   # 18.12.: Nachtarbeit im Dunkeln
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
		combat = minf(combat + sec / Config.train_seconds_per_level, combat_cap())
	else:
		skills[cat] = skills.get(cat, 0.0) + sec
	var now := skill_level(cat)
	if now > before:
		_number("%s %d" % [SKILLS[cat], now], Color(1, 0.85, 0.45))
		var f := _fort()
		if f and Sfx.audible(global_position):
			f.message.emit("%s has improved: %s level %d" % [res_name, SKILLS[cat], now])
		accomplish(Config.pride_skill)   # 24. Chat: besser werden macht ein klein wenig stolz


## 24. Chat (Wunsch Max): etwas geschafft (Arbeit oder Freizeit) bzw. besser geworden -> Stolz, die eigene
## Stimmung steigt ein klein wenig (höchstens Config.pride_max, klingt langsam ab). work = gewöhnliche Arbeit,
## die oft vorkommt: zählt höchstens alle Config.pride_work_cooldown s.
func accomplish(amount: float, work := false) -> void:
	if is_child() or amount <= 0.0:
		return
	if work:
		if pride_cd > 0.0:
			return
		pride_cd = Config.pride_work_cooldown
	pride = minf(pride + amount, Config.pride_max)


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


## Tagesabschnitt dieses Bewohners; bei Sturmglocke (fortress.bell_on) Nachtruhe – alle gehen heim.
func _ph() -> String:
	var f := _fort()
	return "night" if f.bell_on else ("work" if _overtime else f.phase(shift()))


## Schubkarre (Technik): schneller unterwegs.
func _walk() -> float:
	var f := _fort()
	return f.walk_factor() if f else 1.0


func carry_cap() -> int:
	var f := _fort()
	return roundi(Config.worker_carry * (f.carry_load(job if _has_cart() else null) / float(Config.carrier_load) if f else 1.0)) \
			+ (2 if has_trait("kraeftig") else 0)


## Hat sein Gebäude einen Karren? (Wunsch Max, 15.12.)
func _has_cart() -> bool:
	return job != null and is_instance_valid(job) and job.get("cart") == true


## Einfacher Handkarren vor dem Bewohner (Kasten, zwei Räder, Ladung).
func _build_cart() -> void:
	_cart = Node3D.new()
	_cart.position = Vector3(0, 0, 1.0)
	add_child(_cart)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.4, 0.28, 0.16)
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.35, 1.1)
	box.mesh = bm
	box.material_override = wood
	box.position.y = 0.45
	_cart.add_child(box)
	for side in [-1, 1]:
		var w := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.28
		cm.bottom_radius = 0.28
		cm.height = 0.08
		cm.radial_segments = 10
		w.mesh = cm
		w.material_override = wood
		w.rotation.z = PI / 2.0
		w.position = Vector3(side * 0.5, 0.28, 0)
		_cart.add_child(w)
	_cart_load_mesh = MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.75, 0.3, 0.95)
	_cart_load_mesh.mesh = lm
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.55, 0.45, 0.3)
	_cart_load_mesh.material_override = lmat
	_cart_load_mesh.position.y = 0.75
	_cart.add_child(_cart_load_mesh)
	_cart.visible = false


## Weigert er sich gerade hinauszugehen? (Ängstlich bei schlechter Stimmung)
func refuses() -> bool:
	return has_trait("aengstlich") and mood < 40.0 and loyalty < 70.0   # 19.12.: wer dem Hüter treu ist, geht trotzdem


## Kurzbeschreibung für Menüs: "Hanna (Flink, Zäh)"
func title() -> String:
	var names := traits.map(func(t): return ResidentData.trait_name(t))
	return "%s (%s)" % [res_name, ", ".join(names)] if not names.is_empty() else res_name


func has_zone_job() -> bool:
	return zone_id != ""


## Frei = von Max in kein Gebäude eingeteilt (selbstständige Helfer zählen als frei).
func is_free() -> bool:
	return job == null and not porter and (not has_zone_job() or auto_job) and not is_child()


## Tut er gerade etwas Anstrengendes? (Wunsch Max, 1.12.: Energie sinkt nur dann.)
## Holz fällen, Stein brechen, sammeln, tragen, bauen, kämpfen/verteidigen, üben, im Gebäude arbeiten,
## Fackeln versorgen, am eigenen Haus/Garten arbeiten. Herumstehen, Reden, Essen, Spielen nicht.
func is_working() -> bool:
	if on_break or _lying:
		return false
	match state:
		State.WORK, State.BACK, State.CARRY, State.BUILD, State.DEFEND, State.TEND, State.DELIVER, State.HELP, State.PATROL, State.WATCH, State.HEAL, State.FOLLOW:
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


## Schläft er sicher hinter Türen (im Haus)? Dann kommen Eindringlinge nicht an ihn heran.
func is_sheltered() -> bool:
	return _act == "sleep" and _lying and house != null


func is_alive() -> bool:
	return hp > 0.0


## Darf er gerade in seiner Zone arbeiten?
func can_work() -> bool:
	if _alt_zone != "" and not Zones.is_lit(get_tree(), _alt_zone):
		_alt_zone = ""   # Ausweich-Zone ist dunkel geworden: wieder die eigene Arbeit
		_alt_kind = ""
	return has_zone_job() and Zones.is_lit(get_tree(), wz()) and not Zones.recalled(get_tree()) and not refuses() \
			and on_shift() and not is_child() and _scared_t <= 0.0 \
			and not (job and is_instance_valid(job) and job.hut_kind() != "" and job.role_index(self) >= 2)   # 56. Chat: Helfer bleiben an der Hütte


## Gebäude-Arbeit zuteilen (von der Festung).
func assign(building: Node3D) -> void:
	if building == job:
		return
	if not wgear.is_empty() and (building == null or building.kind != "guardhouse") and not is_guard():
		wgear_return()   # keine Patrouille mehr: Ausrüstung zurück ins Lager
	if patrol_spear and (building == null or building.kind != "guardhouse"):
		patrol_spear = false   # keine Patrouille mehr: der Speer kommt zurück ins Lager
		var fo := _fort()
		if fo:
			fo.add_good("speere", 1.0)
		if state == State.PATROL:
			_go_home()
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
	_work_after_delivery = false
	if state != State.HOME and state != State.DELIVER and state != State.DEFEND and state != State.CARRY \
			and state != State.BUILD:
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
	if _on_watch and not is_outworker():
		amount *= Config.outpost_cover   # oben auf dem kleinen Wachturm geschützt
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
	hp -= amount
	if now < _guard_until and hp < max_hp() * 0.2:   # Letzter Wall: unverwundbar statt sterben
		hp = max_hp() if _guard_full else maxf(hp, 1.0)
		_guard_until = 0.0
		_invuln_until = now + Config.laststand_guard
		Lights.cold_flash(global_position, 2.5, Color(0.55, 0.75, 1.0), 2.0)
	_flash = 0.12
	Sfx.play_at("hurt", global_position, -8.0)
	_number(str(roundi(amount)), Color(1, 0.35, 0.3))
	_update_hp_bar()
	mood = maxf(mood - (4.0 if has_trait("aengstlich") else 2.0), 0.0)
	if hp <= 0.0:
		var fort := get_tree().get_first_node_in_group("fortress")
		if fort:
			fort.kill_resident("%s was killed outside." if is_exposed() else "%s was killed in the camp.", self)
		return
	# Hilfe (zehnter Chat): Bewohner in der Nähe kommen dazu
	if _from != null and is_instance_valid(_from) and _from.is_in_group("enemies"):
		_call_help(_from)
	if state == State.HELP and hp > max_hp() * Config.help_flee_hp:
		return   # wer hilft, kämpft weiter, bis er selbst schwer verletzt ist
	if state == State.WATCH and not is_outworker() and hp > max_hp() * Config.patrol_flee_hp:
		return   # die Turmwache bleibt oben, bis sie schwer verletzt ist
	if is_exposed() and escorted() and hp > max_hp() * Config.escort_flee_hp:
		return   # 22. Chat: Begleitschutz – die Patrouille kümmert sich, er arbeitet weiter
	if state == State.PATROL and hp > max_hp() * Config.patrol_flee_hp:
		if _from != null and is_instance_valid(_from) and _from.is_in_group("enemies"):
			_patrol_target = _from   # Patrouille wehrt sich
			_patrol_hit_ms = Time.get_ticks_msec()
		return
	# Angegriffen (Wunsch Max, achter Chat): jeder flieht ins Dorf – weg vom Angreifer, nach hinten ins Lager
	# (draußen erst durchs Tor). Wachen und Schützen auf dem Turm halten ihren Platz.
	if _from != null and is_instance_valid(_from) and not is_guard() and state != State.DEFEND:
		_flee_from(_from)
		return
	# verletzt: Ladung bleibt, aber sofort zurück in die Festung
	if state == State.TEND:
		_end_tend(false)
	if state == State.DELIVER:
		_work_after_delivery = false
		_abort_delivery()
		_fleeing = true
	elif state != State.HOME and not _fleeing:
		_fleeing = true
		_go_home()


## --- Pause (Wunsch Max): Energie unter 15 % -> er setzt sich hin, bis sie wieder bei 60 % ist. ---
## Was er gerade tat (Auftrag, Ladung, Arbeit), bleibt erhalten – nach der Pause macht er dort weiter.
func _can_break() -> bool:
	if _seat_b != null:
		return false   # 55. Chat (Max): wer am Tisch sitzt, isst zu Ende (und erholt sich dabei)
	if _lying or _fleeing or _overtime or is_exposed() or state == State.DEFEND or satiety < Config.hungry_below:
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
	for pit in get_tree().get_nodes_in_group("fire_pits"):
		if not is_instance_valid(pit) or pit.global_position.z < -12.0:
			continue
		if pit.has_method("get_light_radius") and pit.get_light_radius() <= 0.0:
			continue
		var d := global_position.distance_to(pit.global_position)
		if d < bd:
			bd = d
			best = _around(pit.global_position, 1.4, 2.2)
			_brk_where = "to the fire pit"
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
	if is_guard():
		return   # Wachen (Etappe 10) halten ihren Platz am Tor und wehren sich mit dem Speer
	if state == State.DEFEND:
		stop_defend()
	if state == State.TEND:
		_end_tend(false)
	if state == State.DELIVER:
		_work_after_delivery = false
		_abort_delivery()
	if state == State.LIFE:
		_end_life()
	if state == State.BUILD:
		_stop_build()
	var outside := is_exposed()
	drop_carry()
	if on_break:
		_end_break(false)
	_stand_up()
	var away := global_position - enemy.global_position
	away.y = 0.0
	var x := clampf(global_position.x + signf(away.x) * 6.0, -62.0, 62.0)   # Lagerrand (fortress.BUILD_MIN/MAX − 2 m)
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
	if _on_watch and state != State.WATCH:
		_leave_watch()   # anderswohin gerufen (Hilfe, Verteidigung …): erst herunter
	_flash -= delta
	_scared_t -= delta
	_fig_step(delta)
	var loaded: bool = cargo > 0 or state == State.DELIVER or (state == State.CARRY and _carry.get("got", 0) > 0)
	var driving := _has_cart() and (state == State.CARRY or (state == State.BACK and cargo > 0))
	_load_mesh.visible = loaded and not driving
	if _cart.visible != driving:
		_cart.visible = driving
	_cart_load_mesh.visible = driving and loaded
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
	if _seat_b and _path.is_empty() and state == State.LIFE:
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
		_life_decide()
	if has_bow and is_exposed():
		_defend(delta)
	_tend_cd -= delta
	if _tend_cd <= 0.0 and not _fleeing and state in [State.OUT, State.WORK, State.BACK]:
		_tend_cd = 1.0
		_start_tend(_torch_to_tend())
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
		State.TEND:
			_tend_step(delta)
		State.DELIVER:
			if Zones.recalled(get_tree()) or not is_instance_valid(_delivery) or _delivery.wood_space() <= 0:
				_abort_delivery()
			elif _follow_path(delta, _speed()):
				_finish_delivery()
		State.DEFEND:
			_defend_step(delta)
		State.LIFE:
			_life_step(delta)
		State.CARRY:
			_carry_step(delta)
		State.BUILD:
			_build_step(delta)
		State.HELP:
			_help_step(delta)
		State.PATROL:
			_patrol_step(delta)
		State.WATCH:
			_watch_step(delta)
		State.HEAL:
			_heal_step(delta)
		State.FOLLOW:
			_follow_step(delta)


## Drinnen: heilen, ums Feuer bummeln bzw. am Gebäude arbeiten; mit Zonen-Arbeit wieder losgehen.
func _home(delta: float) -> void:
	if hp < max_hp():
		var rate := Config.resident_heal_per_second * (0.5 if has_trait("kraenklich") else 1.0)
		hp = minf(hp + rate * delta, max_hp())
		_update_hp_bar()
	_wait -= delta
	if porter and on_shift() and cargo == 0 and _scared_t <= 0.0 and satiety >= Config.hungry_below:
		start_follow()
		return
	if _wait <= 0.0 and _wants_arrow_trip() and not is_exposed():
		_path_to(_fort().stockpile.drop_spot(_rng))
		state = State.BACK   # bringt die Pfeile zum Lagerplatz, dann zurück
		activity = "brings %d arrows to storage" % pocket_arrows
		return
	if is_patrol() and not night_shift() and _wait <= 0.0:   # 52. Chat: die Nachtwache steht innen am Tor
		if _patrol_ready():
			_start_patrol()
			return
	if is_healer() and _wait <= 0.0 and _healer_ready():
		_start_heal()
		return
	if is_watch() and _wait <= 0.0 and _watch_ready():
		_start_watch()
		return
	if can_work() and _wait <= 0.0 and hp >= max_hp() * 0.6:
		# erst schauen, ob dort überhaupt eine freie Stelle ist (sonst läuft er umsonst hin und her)
		var fz := _fort()
		if fz and wk() != "wood" and not fz.zone_has(wz(), wk(), self):
			var alt: Array = fz.fallback_for(self)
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
		if _at_work_place():
			rotation.y = lerp_angle(rotation.y, _work_face, minf(delta * 6.0, 1.0))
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
		if forest == null or not Zones.tree_in_zone(get_tree(), wz(), _tree):   # Baum muss in SEINER Zone stehen
			# nur Bäume, die sicher im Licht der Zone (bzw. im Hain) stehen
			_tree = Zones.nearest_tree(get_tree(), wz())
			_gather_t = 0.0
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
			if f and f.zone_has(zone_id, zone_kind, self) and cargo == 0:
				_alt_zone = ""
				_alt_kind = ""
				_number("back to own work", Color(0.8, 0.9, 1.0))
				_node = null
				_tree = -1
				_go_out()
				return
	var to := spot - global_position
	to.y = 0
	var reach: float = _node.reach() if wk() == "stone" and _node else 1.1
	if to.length() > reach:
		_step_towards(spot, _speed(), delta)
		return
	_gather_t += delta
	var fort := get_tree().get_first_node_in_group("fortress")
	var cat := "holz" if wk() == "wood" else "sammeln"
	if _gather_t >= Config.worker_gather_seconds / (efficiency() * skill_factor(cat)) \
			* (fort.tool_factor(wk()) / fort.tool_speed() if fort else 1.0):
		_gather_t = 0.0
		train(cat, Config.worker_gather_seconds)
		var ok: bool = forest.take_one(_tree) if wk() == "wood" else _node.take_one()
		if ok and wk() == "stone" and _node.get("ore") == true and _rng.randf() < Config.ore_chance:
			pocket_ore += 1   # 22. Chat: Erzader in den Grauen Klippen
			_number("+1 iron ore", Color(0.85, 0.55, 0.4))
		if ok:
			if fort:
				fort.wear_tools(1.0)
			cargo += 1
			cargo_kind = wk()
			_load_mat.albedo_color = {"wood": Color(0.5, 0.32, 0.18), "food": Color(0.45, 0.85, 0.75),
					"stone": Color(0.6, 0.6, 0.65)}[wk()]
		if cargo >= carry_cap():
			# Holzfäller sieht eine Feuerstelle in der Nähe, die bald ausgeht? Dann bringt er das Holz dorthin.
			var pit := _low_fire_pit_near() if wk() == "wood" else null
			if pit:
				_delivery_wood = cargo
				cargo = 0
				_work_after_delivery = true
				_head_to_pit(pit)
			else:
				_go_home()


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
	return f != null and f.claimed_by_other(node, self)


func _go_out() -> void:
	state = State.OUT
	_fleeing = false
	_path.clear()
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
	if cargo > 0 and fort and fort.stockpile:
		_path.append(fort.stockpile.drop_spot(_rng))   # mit Ladung zuerst zum Lagerplatz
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
			var gave: Dictionary = fort.deposit({cargo_kind: cargo})
			var n: int = gave[cargo_kind]
			if n > 0:
				accomplish(Config.pride_work, true)
				_number("+%d %s" % [n, {"wood": "Wood", "food": "Food", "stone": "Stone"}[cargo_kind]],
						{"wood": Color(1, 0.75, 0.45), "food": Color(0.5, 1, 0.85), "stone": Color(0.8, 0.8, 0.9)}[cargo_kind])
		cargo = 0
	_pick_home_target()


# --- Feuerstellen mit Holz versorgen ------------------------------------------------

## Von der Festung losgeschickt: n Holz (schon aus dem Lager genommen) zur Feuerstelle bringen.
func start_delivery(pit: Node3D, n: int, good := "holz") -> void:
	_delivery_wood = n
	_delivery_good = good
	_work_after_delivery = false
	_head_to_pit(pit)
	_number("brings " + {"holz": "Wood", "holzkohle": "Charcoal", "laterne": "a lantern"}.get(good, good), Color(1, 0.8, 0.5))
	if good != "holz":
		_load_mat.albedo_color = Goods.color_of(good)


func _head_to_pit(pit: Node3D) -> void:
	_delivery = pit
	pit.courier = self
	state = State.DELIVER
	_fleeing = false
	_load_mat.albedo_color = Color(0.5, 0.32, 0.18)
	_path.clear()
	if not is_exposed() and pit.global_position.z < -12.0:
		_path.append(GATE_IN)
		_path.append(GATE_OUT)
	_path.append(pit.global_position + (global_position - pit.global_position).normalized() * 1.3)


func _finish_delivery() -> void:
	if _delivery_good == "laterne":
		if not _delivery.lantern:
			_delivery.make_lantern()
			_number("Lantern installed", Color(1, 0.9, 0.6))
			_delivery_wood = 0
	else:
		var n := mini(_delivery_wood, _delivery.wood_space())
		if n > 0:
			_delivery.add_wood(n)
			_number("+%d %s" % [n, "Charcoal into the lantern" if _delivery_good == "holzkohle" else "Wood onto the fire"], Color(1, 0.75, 0.45))
		_delivery_wood -= n
	_delivery.courier = null
	_delivery = null
	_after_delivery()


## Abbruch (Belagerung, Feuerstelle weg oder voll): Holz geht zurück ins Lager.
func _abort_delivery() -> void:
	if is_instance_valid(_delivery):
		_delivery.courier = null
	_delivery = null
	_after_delivery()


func _after_delivery() -> void:
	if _delivery_wood > 0:
		if _delivery_good == "holz":
			cargo = _delivery_wood
			cargo_kind = "wood"
		else:
			var fo := _fort()
			if fo:
				fo.add_good(_delivery_good, float(_delivery_wood))   # Holzkohle/Laterne zurück ins Lager
	_delivery_wood = 0
	_delivery_good = "holz"
	if _work_after_delivery and can_work() and cargo == 0:
		_work_after_delivery = false
		state = State.WORK
		_tree = -1
	else:
		_work_after_delivery = false
		_go_home()


## Feuerstelle im Umkreis von 15 m, die bald ausgeht und zu der noch keiner unterwegs ist.
func _low_fire_pit_near() -> Node3D:
	for pit in get_tree().get_nodes_in_group("fire_pits"):
		if pit.needs_wood() and (pit.courier == null or not is_instance_valid(pit.courier)) \
				and global_position.distance_to(pit.global_position) < 15.0:
			return pit
	return null


# --- Nebenbei nachlegen --------------------------------------------------------------

## Fackel/Feuerstelle in Reichweite (im eigenen Lichtkreis), die unter 50 % ist und um die sich keiner kümmert.
func _torch_to_tend() -> Node3D:
	if Zones.recalled(get_tree()):
		return null
	var fort := get_tree().get_first_node_in_group("fortress")
	var has_wood: bool = (cargo_kind == "wood" and cargo > 0) or (fort and fort.spendable("wood") >= 1)
	var has_coal: bool = fort != null and fort.amount("holzkohle") >= 1.0
	if not has_wood and not has_coal:
		return null
	for t in get_tree().get_nodes_in_group("torches") + get_tree().get_nodes_in_group("fire_pits"):
		if not t.built or t.wood_space() < 1 or t.fuel >= t.max_fuel() * Config.tend_below:
			continue
		if (t.lantern and not has_coal) or (not t.lantern and not has_wood):
			continue
		if t.courier and is_instance_valid(t.courier):
			continue
		if t.tender and is_instance_valid(t.tender):
			continue
		var d := Vector2(t.global_position.x - global_position.x, t.global_position.z - global_position.z).length()
		if d < t.light_radius_full():
			return t
	return null


func _start_tend(t: Node3D) -> void:
	if t == null:
		return
	_tend = t
	t.tender = self
	_tend_prev = state
	_tend_t = 0.0
	state = State.TEND


func _tend_step(delta: float) -> void:
	if not is_instance_valid(_tend) or _tend.wood_space() < 1:
		_end_tend(true)
		return
	var spot: Vector3 = _tend.global_position + (global_position - _tend.global_position).normalized() * 1.2
	if not _step_towards(spot, _speed(), delta):
		return
	_tend_t += delta
	if _tend_t < 1.2:
		return   # kurz nachlegen
	var fort := get_tree().get_first_node_in_group("fortress")
	if _tend.lantern:
		if fort and fort.amount("holzkohle") >= 1.0:
			fort.add_good("holzkohle", -1.0)   # die Laterne brennt Holzkohle
			_tend.add_wood(1)
			_number("+1 charcoal added", Color(1, 0.75, 0.45))
		_end_tend(true)
		return
	if cargo_kind == "wood" and cargo > 0:
		cargo -= 1
	elif fort and fort.spendable("wood") >= 1:
		fort.wood -= 1.0
	else:
		_end_tend(true)
		return
	_tend.add_wood(1)
	_number("+1 wood added", Color(1, 0.75, 0.45))
	_end_tend(true)


## Nachlegen beenden und weitermachen, wo er war.
func _end_tend(resume: bool) -> void:
	if is_instance_valid(_tend):
		_tend.tender = null
	_tend = null
	_tend_cd = Config.tend_cooldown
	if resume and state == State.TEND:
		state = _tend_prev


# --- Bogen ------------------------------------------------------------------------

## Mit Bogen: auf den nächsten Gegner in Reichweite schießen.
func _defend(delta: float) -> void:
	_shoot_cd -= delta
	if _shoot_cd > 0.0:
		return
	var best: Node3D = null
	var best_d: float = Config.resident_bow_range if _fort() == null else _fort().shot_range(Config.resident_bow_range)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.is_alive() and Lights.can_see(e.global_position, global_position) and e.threatens(global_position):   # nur, was man sieht und was etwas vorhat
			var d := global_position.distance_to(e.global_position)
			if d < best_d:
				best_d = d
				best = e
	if best == null:
		return
	_shoot_cd = Config.resident_bow_interval * attack_interval_factor()
	var fo := _fort()
	if fo == null:
		return
	fo.shoot(self, global_position + Vector3(0, 1.2, 0), best,
			Config.resident_bow_damage * (2.0 if has_trait("schuetze") else 1.0) * combat_factor())   # 1 Pfeil (sonst Stein)
	train("kampf", Config.combat_xp_per_shot)
	Sfx.play_at("shoot", global_position, -10.0)


## Wird vom Pfeil aufgerufen.
func hit(target: Node3D, amount: float, ctx: Dictionary) -> void:
	if is_instance_valid(target) and target.is_alive():
		target.take_damage(amount, self)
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
	if f0 and f0.stockpile and _flat(global_position, f0.stockpile.global_position) < 4.0:
		f0.add_good("pfeile", float(pocket_arrows))
		_number("%d arrows handed in" % pocket_arrows, Color(1, 0.9, 0.7))
		pocket_arrows = 0


## Volle Tasche: extra zum Lagerplatz.
func _wants_arrow_trip() -> bool:
	var f0 := _fort()
	return pocket_arrows >= Config.arrow_return_at and f0 != null and f0.stockpile != null and not is_child()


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
## Gebäude sind fest (Wunsch Max): Steht eins im Weg, geht er außen herum (fortress.avoid).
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
		step = f.avoid(global_position, target, step)
	if f and f.paths:
		f.paths_for(global_position).walked(global_position, step.length())   # 34./39. Chat: so entstehen die Wege
	global_position += step
	if step.length_squared() > 0.000001:
		rotation.y = atan2(step.x, step.z)
	return false


func _pick_home_target() -> void:
	if job and is_instance_valid(job) and BuildingDefs.is_outside_kind(job.kind):
		_target = _around(_fort().FIRE_POS, 2.2, 3.2)   # 22. Chat: Arbeit draußen – drinnen bummelt er am Feuer, nicht an der Mauer
	elif job and job.kind == "guardhouse" and night_shift():   # 52. Chat: Nachtwache mit Fackel innen am Tor
		_target = _fort().NIGHTWATCH_POS
		_work_face = PI * 0.8
	elif job and job.inside_work(self):   # 52. Chat: nur einer arbeitet draußen, die anderen gehen durch die Tür hinein
		var wp: Array = job.work_place(0)
		_target = wp[0] - wp[2] * 1.1 + Vector3(wp[2].z, 0, wp[2].x) * 0.7
		_work_face = wp[1]
	elif job:   # 50. Chat: fester Platz vor dem Gebäude, wo man ihn arbeiten sieht (Farm: am Beet)
		var wp: Array = job.work_place(maxi(job.workers.find(self), 0))
		_target = wp[0] + (Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.6, 0.6)) if job.is_field() else Vector3.ZERO)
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


func _update_name_label() -> void:
	var player := get_tree().get_first_node_in_group("player")
	var near: bool = player != null and global_position.distance_to(player.global_position) < 6.5
	var show := near or _flash > 0.0
	if _name_label.visible != show:
		_name_label.visible = show
	if show:
		var t := res_name
		if grief > 0.0:
			t += " (grieving)"
		elif refuses():
			t += " (afraid)"
		_name_label.text = t
		_name_label.modulate = ResidentData.mood_color(mood)


## Ruft etwas (Sprechblase über dem Kopf, 3 s, auch von Weitem sichtbar).
func shout(text: String) -> void:
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.no_depth_test = true
	l.pixel_size = 0.001
	l.font_size = 32
	l.outline_size = 10
	l.modulate = Color(1, 0.95, 0.7)
	l.text = "“%s”" % text
	l.position.y = 2.7
	add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", 3.2, 3.0)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.0).set_delay(2.0)
	tw.tween_callback(l.queue_free)



## 22. Chat: Eisenerz aus den Grauen Klippen kommt mit ins Lager.
func _drop_pocket_ore() -> void:
	if pocket_ore <= 0:
		return
	var f := _fort()
	if f:
		f.add_good("eisenerz", float(pocket_ore))
	pocket_ore = 0


# --- Belagerung: vom Wachturm aus verteidigen (v0.3) --------------------------------

var _post := Vector3.ZERO           # Platz oben auf dem Turm
var _post_tower: Node3D = null
var on_post := false                # steht oben und schießt


## Zum Wachturm gehen und hinaufsteigen.
func defend(tower: Node3D, post: Vector3) -> void:
	_post_tower = tower
	_post = post
	on_post = false
	state = State.DEFEND
	_path.clear()
	_path.append(tower.work_spot())


## Steht er auf dem Schützensteg über dem Tor (37. Chat)?
func on_nest() -> bool:
	return state == State.DEFEND and on_post and is_instance_valid(_post_tower) and _post_tower.get("kind") == "gatenest"


## Steht er als Wache am Tor (statt auf dem Wachturm)?
func is_guard() -> bool:
	return state == State.DEFEND and is_instance_valid(_post_tower) and _post_tower.is_in_group("gate")


func stop_defend() -> void:
	if state != State.DEFEND:
		return
	if not is_patrol():
		wgear_return()   # 15. Chat: Wache vorbei – Ausrüstung zurück ins Lager (Patrouillen behalten ihre)
	if on_post and is_instance_valid(_post_tower):
		global_position = _post_tower.work_spot()   # wieder herunter
	on_post = false
	_post_tower = null
	if _spear:
		_spear.visible = false
	state = State.HOME
	_wait = 1.0
	_pick_home_target()


func _defend_step(delta: float) -> void:
	if not is_instance_valid(_post_tower):
		stop_defend()
		return
	if not on_post:
		if _follow_path(delta, _speed() * 1.3):
			global_position = _post
			on_post = true
		return
	global_position = _post
	rotation.y = 0.0 if on_nest() else PI   # nach Norden (Steg: aus der Schlucht hinaus)
	if is_guard():
		_spear_anim(delta)



var _stab_t := 0.0


## Die Wache hat zugestochen (vom Siege-Skript aufgerufen): kurz nach vorn stoßen.
func stab() -> void:
	_stab_t = 0.25


var _spear: MeshInstance3D


func _spear_anim(delta: float, at_post := true) -> void:
	if _spear == null:
		_spear = MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.03
		c.bottom_radius = 0.03
		c.height = 2.2
		c.radial_segments = 5
		_spear.mesh = c
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.55, 0.45, 0.32)
		_spear.material_override = m
		_spear.position = Vector3(0.3, 1.1, 0.3)
		_spear.rotation.x = 0.5
		add_child(_spear)
	_spear.visible = true
	_stab_t = maxf(_stab_t - delta, 0.0)
	if at_post:
		global_position = _post + Vector3(0, 0, -0.5 * sin(_stab_t / 0.25 * PI))
	else:
		_spear.position.z = 0.3 + 0.5 * sin(_stab_t / 0.25 * PI)   # Patrouille: nur der Speer stößt vor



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
	var alt: Array = fort.fallback_for(self) if fort else []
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
var _own := 0                       # für sich selbst getragene Einheiten (Holz fürs Haus / Nahrung für den Vorrat)
var _own_target: Variant = null      # Baum-Index (int) bzw. Pilzstelle (Node3D)
var wits := 3                      # 19.12.: Klugheit 1–5 (unsichtbar, Max) – wie gut er wählt und wie weit er vorausschaut
var loyalty := 50.0                # 19.12.: Treue zum Hüter 0–100 (erfüllte Bitten +, vergessene −): flieht seltener, kämpft besser
var thought := ""                  # was er gerade denkt (Bewohner-Menü), aus dem echten Grund seiner Wahl
var _duty_phase := 0                # Freizeit-Pflicht (19.12.): 0 = holen/sammeln, 1 = kochen, 2 = zum Lagerplatz
var _duty_made := 0                 # … so viel Brei schon gekocht
var _no_forage := 0.0
var _lying := false
var _was_child := false
var _eat_tavern := 0               # Stufe des Wirtshauses, in dem er gerade isst (0 = am Lager)
var _eat_mood := 0.0               # 56. Chat: Schankwirt – so viel Stimmung zusätzlich beim Essen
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
	return (1.0 + 0.2 * floorf(combat)) * (1.0 + _rally_dmg if _rally_t > 0.0 else 1.0) * (0.9 + loyalty / 500.0)   # Treue ±10 %


## Angriffstempo (Wunsch Max): ungeübt langsam (× attack_slow_start auf die Pause zwischen zwei Angriffen),
## mit jeder Kampf-Übung schneller, bei Stufe 5 normal. Gleitend, nicht nur ganze Stufen.
func attack_interval_factor() -> float:
	var f := lerpf(Config.attack_slow_start, 1.0, clampf(combat / maxf(Config.combat_max, 1.0), 0.0, 1.0))
	var pl := get_tree().get_first_node_in_group("player")
	if pl and pl.has_method("rune_stat") and pl.rune_stat("ally") > 0.0 and pl.is_alive() \
			and pl.global_position.distance_to(global_position) < Config.rune_ally_range:
		f /= 1.0 + pl.rune_stat("ally")   # Runen „Hall“, „Hallruf“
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


func ally_rally(dmg: float, haste: float, spd: float, t: float) -> void:
	_rally_t = t
	_rally_dmg = dmg
	_rally_haste = haste
	_rally_spd = spd
	_number("Rally!", Color(1, 0.8, 0.35))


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
	if _overtime:
		return "Overtime"
	if night_shift():
		return "Night shift"
	var s := shift()
	return "Early riser" if s < -Config.shift_spread / 2.0 else ("Late sleeper" if s > Config.shift_spread / 2.0 else "")


## Hat er gerade Arbeitszeit (nach seinem eigenen Tagesablauf)?
func on_shift() -> bool:
	var f := _fort()
	return f == null or _ph() == "work"


# --- Nachtarbeit (18.12., Max) ---------------------------------------------------------------------------------------
## Hat sein Gebäude „Night work“ an und hat er zum Feierabend noch Config.overtime_min_energy, arbeitet er weiter
## (_ph() bleibt "work"), bis die Energie unter Config.energy_break_at fällt – dann geht er schlafen (keine Pause).
## Preis: overwork senkt die Stimmung (fortress.personal_mood), Fleißige halb, Ängstliche doppelt so stark.
var _overtime := false
var _ot_ready := false             # Feierabend noch nicht geprüft (wird jeden Arbeitstag wieder scharf)
var overwork := 0.0                # Stimmung − so viel (klingt ab)


func _overtime_step(f: Node3D) -> void:
	var real: String = "night" if f.bell_on else f.phase(shift())
	var ok: bool = job != null and is_instance_valid(job) and job.built and job.night_work and job.workers.has(self) \
			and not night_shift() and not f.bell_on and satiety >= Config.hungry_below
	if real == "work":
		_overtime = false
		_ot_ready = true
	elif _ot_ready:
		_ot_ready = false
		_overtime = ok and energy >= Config.overtime_min_energy
	elif _overtime and (not ok or energy < Config.energy_break_at + 3.0):   # vor der Pause: lieber schlafen
		_overtime = false
	var gain := 0.0
	if _overtime:
		gain = Config.overtime_mood / (Config.day_length * (1.0 - Config.work_share)) \
				* (0.5 if has_trait("fleissig") else (2.0 if has_trait("aengstlich") else 1.0))
	overwork = maxf(overwork + (gain - Config.overtime_mood * 0.5 / Config.day_length) * 0.5, 0.0)   # alle 0,5 s


# --- Ansporn (18.12.): kommt der Held an einem Arbeitenden vorbei, zeigt er kurz „+20 %“ -----------------------------
var _spurred := false
var _spur_cd := 0.0


func _spur_step() -> void:
	_spur_cd -= 0.5
	var now := is_working() and spurred()
	if now and not _spurred and _spur_cd <= 0.0:
		_spur_cd = 20.0
		_number("+%d %%" % roundi(Config.hero_spur * 100), Color(1, 0.85, 0.4))
	_spurred = now


# --- Träger des Helden (18.12., Max) ----------------------------------------------------------------------------------
## fortress._porter_step macht freie Bewohner zu Trägern (Knopf „Porters“). Sie laufen hinter dem Helden her; trägt er
## Config.porter_take von einer Sorte, nimmt ihm der nächste sie ab und bringt sie zum Lagerplatz (_go_home), dann zurück.
var porter := false
var _follow_t := 0.0


func start_follow() -> void:
	_stand_up()
	state = State.FOLLOW
	activity = "follows the hero as a porter"
	_follow_t = 0.0
	_path.clear()


## Abbestellt: was er trägt, bringt er noch ins Lager.
func release_porter() -> void:
	porter = false
	if state == State.FOLLOW:
		_go_home()


func _follow_step(delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or not p.is_alive():
		_go_home()
		return
	var to := Vector3(p.global_position.x - global_position.x, 0, p.global_position.z - global_position.z)
	_follow_t -= delta
	if _follow_t <= 0.0:
		_follow_t = 0.5
		var kind: String = p.porter_load()
		if kind != "" and to.length() < 3.0:
			cargo = p.hand_over(kind)
			cargo_kind = kind
			_number("takes %d %s" % [cargo, {"wood": "wood", "food": "food", "stone": "stone"}[kind]], Color(0.85, 0.95, 0.7))
			_go_home()
			activity = "brings the hero's %s to storage" % kind
			return
		if to.length() > 2.6:
			var back := to.normalized()
			_path_to(p.global_position - back * 1.8 + back.cross(Vector3.UP) * _rng.randf_range(-1.2, 1.2))
		else:
			_path.clear()
	if not _path.is_empty():
		_follow_path(delta, _speed() * 1.2)


## Kinder sind kleiner; werden sie erwachsen, wachsen sie.
func _update_size() -> void:
	var c := is_child()
	scale = Vector3.ONE * (0.65 if c else 1.0)
	if _was_child and not c:
		var f := _fort()
		if f:
			f.message.emit("%s has grown up." % res_name)
			f._assign_jobs()
	_was_child = c


## Zweimal pro Sekunde: Soll er gerade Freizeit haben, arbeiten oder heim?
func _life_decide() -> void:
	var f := _fort()
	if f == null:
		return
	if is_child() != _was_child:
		_update_size()
	_overtime_step(f)
	_spur_step()
	var recalled: bool = Zones.recalled(get_tree())
	var phase: String = _ph()
	if state == State.LIFE:
		if recalled and is_exposed():
			_end_life()
			_go_home()
		elif phase == "work" and not is_child() and not _act in ["eat", "plea"] and not recalled and not _duty_busy() \
				and not (_act.begins_with("duty") and _jobless()):
			_end_life()
		elif phase == "night" and not _act in ["sleep", "eat", "duty_wood", "plea"] and not _duty_busy():
			_start_act(_choose_act())
		return
	if state == State.HOME:
		if is_child() or phase != "work" or satiety < Config.starving_below:
			_start_life()
		elif _jobless() and _wait <= 0.0:
			# 19.12.: wer keine feste Arbeit hat, hilft auch tagsüber, wenn Feuer oder Essen knapp werden
			var d: Array = f.duty_for(self)
			if not d.is_empty():
				state = State.LIFE
				_start_act(d[0])
				thought = d[2]
	elif state == State.FOLLOW and (phase != "work" or satiety < Config.hungry_below or not porter):
		_go_home()   # Träger: Feierabend, Hunger oder abbestellt – mit der Ladung zum Lager
	elif state == State.CARRY and satiety < Config.hungry_below:
		# Hunger geht vor: die Ladung kommt ins Lager, dann essen (vorher konnte ein Träger verhungern)
		drop_carry()
		_after_carry()
		_start_life()
	elif state in [State.OUT, State.WORK] and not _fleeing:
		# Feierabend (oder großer Hunger): mit der Ladung heim
		if phase != "work" or satiety < Config.hungry_below:
			_go_home()


func _start_life() -> void:
	state = State.LIFE
	_start_act(_choose_act())


func _end_life() -> void:
	_stand_up()
	if _own > 0 and _act == "forage" and house:
		pantry = minf(pantry + _own, Config.pantry_max)
	elif _act.begins_with("duty"):
		_duty_drop()   # abgebrochen: was er trägt, kommt ins Lager
	_own = 0
	_act = ""
	activity = ""
	state = State.HOME
	_wait = 0.5
	_pick_home_target()


## Was tut er jetzt in seiner freien Zeit? 19.12. Nutzen-Rechnung (Utility-AI): jede mögliche Tätigkeit bekommt Punkte
## nach Dringlichkeit und Charakter, dazu ein Zufall, der mit der Klugheit kleiner wird (Klugheit 5: immer das Beste).
## Was er dabei denkt, steht im Bewohner-Menü (thought).
func _choose_act() -> String:
	var f := _fort()
	var o := []   # [Punkte, Tätigkeit, Gedanke]
	var night := _ph() == "night"
	if satiety < Config.hungry_below:
		o.append([0.95, "eat", "Hunger gnaws at me."])
	elif house and pantry >= 1.0 and satiety < Config.snack_below and not is_child():
		o.append([0.85, "snack", "A bite from my own stores."])
	if night and satiety >= 30.0:
		o.append([0.8, "sleep", "Night has come. Sleep, while the fire holds."])
	var duty: Array = f.duty_for(self)   # Feuer und Essen knapp – erst das Dorf, dann das Vergnügen
	if not duty.is_empty():
		o.append([0.5 + 0.45 * duty[1] + (0.08 if has_trait("fleissig") else 0.0), duty[0], duty[2]])
	if night:
		return _best(o, "sleep", "Night has come. Sleep, while the fire holds.")
	if f.feast_active():
		o.append([0.75, "feast", "The whole village is at the feast. Tonight we forget the dark."])   # Stufe 8
	if is_child():
		return _best(o + [[0.5, "play", "Playing by the fire."]], "play", "")
	if Zones.recalled(get_tree()):
		return _best(o + [[0.9, "social", "The bell called us in. Better stay close to the fire."]], "social", "")
	if _wants_arrow_trip():
		o.append([0.7, "arrows", "These arrows belong in the stores."])
	if energy < Config.drive_tired and satiety >= 30.0:
		o.append([0.65 + (Config.drive_tired - energy) / 100.0, "sleep", "My bones ache. A short rest."])
	if mood < Config.drive_mood_low + (15.0 if has_trait("aengstlich") else 0.0) or grief > 0.0:
		var c := _cheer_act(f)   # Stimmung heben: Gesellschaft, Kirche, Wirtshaus
		o.append([0.6, c, ("I still see %s's face." % mourns) if grief > 0.0 and mourns != "" else "My heart is heavy."])
	if bond_kind != "Partner":
		o.append([0.2 if has_trait("fleissig") else 0.35, "social", "Some company by the fire."])
	# eigener Garten am Haus (Wunsch Max): irgendwann anlegen, dann ab und zu Gemüse für den eigenen Vorrat ernten
	if house != null and not house.garden and f.garden_allowed(house):
		o.append([0.4, "garden_build", "A patch of earth by the house could feed us."])
	if house != null and house.garden and house.veg >= 1.0 and pantry < Config.pantry_max - 0.5:
		o.append([0.45, "garden", "The vegetables are ready."])
	if house != null and pantry < Config.pantry_max - 1 and _no_forage <= 0.0 \
			and f.nearest_zone_with("food", global_position) != "":
		o.append([0.4, "forage", "Our own shelf is nearly bare."])
	if not has_dagger and _no_dagger <= 0.0 and _rng.randf() < Config.dagger_chance:
		o.append([0.45, "dagger", "I want a blade of my own before the next siege."])   # Freizeit-Projekt
	# sonst üben (nur lernen, nichts herstellen – Max: Variante A): Kampf auf dem Übungsplatz oder an der Arbeitsstelle
	var p := Config.drive_practice + (0.25 if has_trait("fleissig") else 0.0) - (0.2 if has_trait("aengstlich") else 0.0)
	var cat := practice_cat()
	if combat < combat_cap():
		o.append([0.3 * p + 0.2 * f.focus_eff("wehr"), "train", "The dead will come again. My arm must be ready."])
	if cat != "":
		o.append([0.35 * p, "practice", "Practice makes the work lighter."])
	return _best(o, "social", "Some company by the fire.")


## Höchste Punkte gewinnen; je einfältiger, desto mehr Zufall (Config.wits_noise je Stufe unter 5).
func _best(o: Array, fallback: String, why: String) -> String:
	var best := fallback
	var top := -1.0
	thought = why
	var noise := Config.wits_noise * (5 - wits)
	for x in o:
		var v: float = x[0] + _rng.randf() * noise
		if v > top:
			top = v
			best = x[1]
			thought = x[2]
	if wits <= 1 and not best.begins_with("duty") and _fort().wood_seconds_left() < _fort().phase_left() + 60.0:
		thought = "The fire looks low. Someone will see to it."   # Einfältige merken es, tun aber nichts
	return best


## Was kann er an seiner Arbeitsstelle üben? "" = nichts (keine Arbeitsstelle im Dorf oder schon ausgelernt).
func practice_cat() -> String:
	if job == null or not is_instance_valid(job) or not job.built:
		return ""
	var cat: String = job.skill_cat()
	if cat == "" or cat == "kampf" or skill_level(cat) >= Config.skill_max:
		return ""
	return cat


## Schlechte Stimmung oder Trauer: Kirche (Trost), Wirtshaus oder Gesellschaft am Feuer.
func _cheer_act(f: Node3D) -> String:
	var opts := ["social"]
	if has_trait("aengstlich"):
		opts.append("social")   # Ängstliche suchen vor allem Gesellschaft
	if f.altar_level() >= 3:   # 18.12.: am großen Holzaltar beten auch Bewohner
		opts.append("altar")
	if f.church_mood() > 0.0:
		opts.append("church")
		if grief > 0.0:
			opts.append_array(["church", "church"])
	if f.eat_place()["tavern"] > 0:
		opts.append("tavern")
	if grief > 0.0 and mourns != "" and f._cemetery() != null and f.grave_of(mourns) != Vector3.INF:
		return "grave"   # Friedhof: Trauernde besuchen das Grab
	return opts[_rng.randi() % opts.size()]


## Schlafqualität jetzt (Werte von Max): Ort + satt/hungrig, Kleidung, Paar im eigenen Haus, Belagerung.
func sleep_quality() -> float:
	var f := _fort()
	var q := Config.sleep_q_fire
	if house:
		q = Config.sleep_q_home
	if satiety >= 60.0:
		q += Config.sleep_fed_bonus
	elif satiety < 40.0:
		q -= Config.sleep_hungry_malus
	if f:
		for g in f.clothed:
			if f.clothed[g]:
				q += Config.sleep_clothes_bonus / 2.0
		var sg := get_tree().get_first_node_in_group("siege")
		if sg and sg.last_night == f.day and f.phase() != "work":
			q -= Config.sleep_siege_malus
	if house and bond_kind == "Partner" and house.residents.any(func(x): return is_instance_valid(x) and x.res_name == bond_name):
		q += Config.sleep_couple_bonus
	return clampf(q, 0.1, 1.15)


## Für das Menü „Bewohner“: „hat gut geschlafen (Haus)“.
func sleep_text() -> String:
	if sleep_q < 0.0:
		return ""
	var w := "well" if sleep_q >= 0.85 else ("poorly" if sleep_q >= 0.65 else "badly")
	return "slept %s (%s, %d %%)" % [w, sleep_place, roundi(minf(sleep_q, 1.0) * 100)]


func _start_act(a: String) -> void:
	if _act.begins_with("duty") and a != _act:
		_duty_drop()
	_stand_up()
	_act = a
	_act_t = 0.0
	_own_target = null
	var f := _fort()
	var fire: Vector3 = f.FIRE_POS
	match a:
		"eat":
			var place: Dictionary = f.eat_place(self)
			_eat_tavern = place["tavern"]
			_eat_mood = place.get("mood", 0.0)
			_take_seat(place)
			activity = "eats at the Tavern" if _eat_tavern > 0 else "gets something from storage"
			_path_to(place["pos"])
		"snack":
			activity = "eats at home from own stock"
			_path_to(house.bed_pos())
		"sleep":
			sleep_place = "house" if house else "by the fire"
			activity = ("sleeping" if _ph() == "night" else ("takes a nap" if energy >= 25.0 else "goes to bed early")) \
					+ ("" if house else " by the fire")
			_path_to(house.bed_pos() if house else _around(fire, 2.5, 3.5))
		"forage", "duty_food":
			activity = "gathers food for home" if a == "forage" else "Food is running short – gathering for the stores"
			var z2: String = f.nearest_zone_with("food", global_position) if a == "forage" else f.duty_zone("food", self)
			var best: Node3D = null
			for r in get_tree().get_nodes_in_group("resources"):
				if r.zone_id == z2 and r.is_available() and not _taken_by_other(r):
					best = r
					break
			if best:
				best.set_meta("claim", self)
			if best == null:
				_no_forage = 30.0
				_start_act("sleep" if a == "duty_food" and _ph() == "night" else _choose_act())
				return
			_own_target = best
			_path_to(best.global_position)
		"duty_wood":
			var zw: String = f.duty_zone("wood", self)
			var forest := get_tree().get_first_node_in_group("forest")
			var tw: int = Zones.nearest_tree(get_tree(), zw) if forest and zw != "" else -1
			if tw < 0:
				if _own > 0:
					_duty_to_stock()
				else:
					_start_act("sleep" if _ph() == "night" else "social")
				return
			activity = "The fire won't last the night – fetching wood"
			_own_target = tw
			_path_to(forest.tree_pos(tw))
		"duty_cook":
			activity = "Food is running short – cooking porridge"
			_duty_phase = 0
			_duty_made = 0
			_path_to(f.stockpile.drop_spot(_rng))
		"dagger":
			_own = 0
			if dagger_wood < 1:
				var zw: String = f.nearest_zone_with("wood", global_position)
				var forest2 := get_tree().get_first_node_in_group("forest")
				var t2: int = Zones.nearest_tree(get_tree(), zw) if forest2 and zw != "" else -1
				if t2 < 0:
					_no_dagger = 60.0
					_start_act(_choose_act())
					return
				activity = "gets wood for a dagger"
				_own_target = t2
				_path_to(forest2.tree_pos(t2))
			elif dagger_stone < 1:
				var zs: String = f.nearest_zone_with("stone", global_position)
				var rock: Node3D = null
				var rd := INF
				for r in get_tree().get_nodes_in_group("rocks"):
					# in einer beleuchteten Steinzone – oder (ohne Steinzone) ein Felsen nah vor dem Tor
					if r.is_available() and not _taken_by_other(r) and (Zones.node_in_zone(get_tree(), zs, r) if zs != "" \
							else r.global_position.distance_to(GATE_OUT) < Config.dagger_rock_range):
						var dd := global_position.distance_to(r.global_position)
						if dd < rd:
							rd = dd
							rock = r
				if rock == null:
					_no_dagger = 60.0
					_start_act(_choose_act())
					return
				activity = "breaks stone for a dagger"
				rock.set_meta("claim", self)
				_own_target = rock
				_path_to(rock.global_position + (global_position - rock.global_position).normalized() * (rock.reach() * 0.8))
			else:
				activity = "carves a stone dagger"
				_path_to(house.bed_pos() if house else _around(fire, 2.5, 3.5))
		"garden_build":
			activity = "plants a garden by the house"
			_path_to(house.garden_pos())
		"garden":
			activity = "harvests vegetables from own garden"
			_path_to(house.garden_pos())
		"practice":
			activity = "practices voluntarily: %s (level %d)" % [SKILLS[practice_cat()], skill_level(practice_cat())]
			_path_to(job.work_spot() + Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.8, 0.8)))
		"arrows":
			activity = "brings %d arrows to storage" % pocket_arrows
			_path_to(f.stockpile.drop_spot(_rng))
		"grave":
			activity = "visits the grave of %s" % mourns
			var gp: Vector3 = f.grave_of(mourns)
			_path_to(gp if gp != Vector3.INF else f.kind_spot("cemetery"))
		"altar":
			activity = "prays at the Wooden Altar"
			_path_to(f.kind_spot("altar") + Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.3, 0.3)))
		"church":
			activity = "prays at the Monastery" if grief <= 0.0 else "seeks comfort at the Monastery"
			_path_to(f.kind_spot("church") + Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.6, 0.6)))
		"tavern":
			activity = "sits in the Tavern"
			var place: Dictionary = f.eat_place(self)
			_take_seat(place)
			_path_to(place["pos"])
		"train":
			activity = "trains for combat (level %d)" % int(combat)
			_path_to(f.training_spot() + Vector3(_rng.randf_range(-1.2, 1.2), 0, _rng.randf_range(0.8, 1.4)))
		"social":
			activity = "sits by the fire"
			_path_to(_around(fire, 2.2, 3.2))
		"play":
			activity = "playing"
			_path_to(_around(fire, 2.0, 4.5))
		"feast":
			activity = "celebrates the village feast"
			_path_to(_around(f.festground_pos(), 1.0, 3.2))


func _life_step(delta: float) -> void:
	_no_forage -= delta
	_no_dagger -= delta
	if not is_exposed() and hp < max_hp():
		var rate := Config.resident_heal_per_second * (0.5 if has_trait("kraenklich") else 1.0)
		hp = minf(hp + rate * delta, max_hp())
		_update_hp_bar()
	var f := _fort()
	match _act:
		"eat":
			if not _follow_path(delta, _speed()):
				return
			_face_seat(delta)
			_act_t += delta
			if _act_t < (8.0 if _seat_b else (4.0 if _eat_tavern > 0 else 2.0)):
				return
			_eat(f)
			_after_act()
		"snack":
			if not _follow_path(delta, _speed()):
				return
			_act_t += delta
			if _act_t < 2.0:
				return
			var n := minf(pantry, (95.0 - satiety) / Config.meal_satiety)
			if n > 0.0:
				pantry -= n
				satiety = minf(satiety + n * Config.meal_satiety, 100.0)
			_after_act()
		"sleep":
			if not _lying:
				if not _follow_path(delta, _speed()):
					return
				_lie_down()
			# Schlafqualität (elfter Chat): bestimmt, wie schnell die Energie zurückkommt (1 = in einer Nacht ganz voll)
			sleep_q = sleep_quality()
			if _ph() == "night" and not activity.begins_with("sleeping"):
				activity = "sleeping" + ("" if house else " by the fire")
			var k := minf(sleep_q, 1.0)
			energy = minf(energy + delta * 100.0 / (Config.day_length * (1.0 - Config.work_share - Config.free_share)) * k, 100.0)
			var ph: String = _ph()
			if ph == "work" or (ph == "free" and energy >= 95.0):
				_after_act()   # Morgen – oder nach dem Nickerchen ausgeschlafen
		"forage", "duty_food":
			if _duty_phase == 2:
				_duty_deliver(delta)
			else:
				_forage_step(delta, f)
		"duty_wood":
			_duty_wood_step(delta)
		"plea":
			_plea_step(delta, f)
		"duty_cook":
			_duty_cook_step(delta, f)
		"garden_build":
			if house == null or house.garden:
				_after_act()
				return
			if not _follow_path(delta, _speed()):
				return
			_act_t += delta * skill_factor("feld")
			train("feld", delta)
			rotation.z = sin(_act_t * 9.0) * 0.08
			if _act_t >= Config.home_garden_build_time:
				rotation.z = 0.0
				if f.garden_allowed(house):
					house.make_garden()
					f.message.emit("%s has planted a garden by the house." % res_name)
					accomplish(Config.pride_free)
				_after_act()
		"garden":
			if house == null or not house.garden:
				_after_act()
				return
			if not _follow_path(delta, _speed()):
				return
			_act_t += delta * skill_factor("feld")
			train("feld", delta)
			if _act_t >= 3.0:
				var got: float = house.harvest(floorf(Config.pantry_max - pantry))
				if got > 0.0:
					pantry += got
					_number("+%d vegetables for home" % int(got), Color(0.6, 1, 0.5))
				_after_act()
		"practice":
			var cat := practice_cat()
			if cat == "":
				_after_act()
				return
			if not _follow_path(delta, _speed()):
				return
			_act_t += delta
			rotation.z = sin(_act_t * 9.0) * 0.08   # übt die Handgriffe – stellt aber nichts her
			train(cat, delta)
			if _act_t > Config.drive_practice_time:
				rotation.z = 0.0
				_after_act()
		"arrows":
			if _follow_path(delta, _speed()):
				_drop_pocket_arrows()
				_after_act()
		"grave":
			if not _follow_path(delta, _speed() * 0.8):
				return
			_act_t += delta
			if _act_t > 12.0:
				grief = maxf(grief - Config.grave_visit_grief, 0.0)
				mood = minf(mood + Config.grave_visit_mood, 100.0)
				if grief <= 0.0:
					mourns = ""
				_after_act()
		"church", "tavern", "altar":
			if not _follow_path(delta, _speed()):
				return
			_face_seat(delta)
			_act_t += delta
			if _act_t > (12.0 if _act == "tavern" else 15.0):
				if _act != "tavern":
					mood = minf(mood + Config.drive_church_mood, 100.0)
					grief = maxf(grief - 30.0, 0.0)
				else:
					mood = minf(mood + Config.drive_social_mood, 100.0)
					if f.amount("bier") >= 1.0:   # ein Krug Bier (wie zum Essen)
						f.add_good("bier", -1.0)
						mood = minf(mood + Config.beer_mood, 100.0)
				_after_act()
		"train":
			if not _follow_path(delta, _speed()):
				return
			_act_t += delta
			rotation.z = sin(_act_t * 12.0) * 0.12   # Schwertübungen
			var before := int(combat)
			combat = minf(combat + delta / Config.train_seconds_per_level, combat_cap())
			if int(combat) > before:
				_number("Combat level %d" % int(combat), Color(1, 0.8, 0.5))
				f.message.emit("%s has trained: combat level %d" % [res_name, int(combat)])
			if _act_t > 25.0:
				rotation.z = 0.0
				_after_act()
		"feast":
			if not _follow_path(delta, _speed()):
				return
			_act_t += delta
			rotation.y += delta * 2.5            # tanzt um den Maibaum
			position.y = absf(sin(_act_t * 6.0)) * 0.12
			f.courtship_tick(self, delta)
			if _act_t > 15.0 or not f.feast_active():
				position.y = 0.0
				_after_act()
		"social", "play":
			if not _follow_path(delta, _speed() * (1.2 if _act == "play" else 1.0)):
				return
			_act_t += delta
			if _act == "social":
				f.courtship_tick(self, delta)
			if _act_t > (20.0 if _act == "social" else 8.0):
				if _act == "social":
					mood = minf(mood + Config.drive_social_mood, 100.0)   # Gesellschaft tut gut
				_after_act()
		_:
			_after_act()


func _after_act() -> void:
	var f := _fort()
	if _ph() == "work" and not is_child() and satiety >= Config.starving_below:
		_end_life()
	else:
		_start_act(_choose_act())


## 52. Chat (Max): Im Wirtshaus setzt er sich an einen freien Platz am Tisch (sonst isst er im Stehen).
var _seat_b: Node3D = null
var _seat_face := 0.0
func _take_seat(place: Dictionary) -> void:
	_seat_b = place.get("seat")
	_seat_face = place.get("face", 0.0)


func _face_seat(delta: float) -> void:
	if _seat_b:
		rotation.y = lerp_angle(rotation.y, _seat_face, minf(delta * 8.0, 1.0))


## Essen: im Wirtshaus (sättigt besser, hebt die Stimmung) oder am Lager (nicht so befriedigend).
## Neunter Chat (Wunsch Max): Jede Sorte sättigt anders und gibt Energie; er wählt, was er zuletzt nicht hatte.
func _eat(f: Node3D) -> void:
	var per_food := Config.meal_satiety * (1.0 + Config.tavern_satiety_per_level * _eat_tavern)
	if satiety >= 95.0:
		return
	var cost := 0.5 if f.ration_t > 0.0 else 1.0       # gekürzte Rationen: halb so viel
	var got := 0.0
	var ate := []
	for _i in 6:
		if satiety >= 95.0:
			break
		var id: String = f.pick_meal(meals)
		if id == "":
			break
		var sat: float = per_food * Goods.satiety_of(id)
		var units := minf(minf((95.0 - satiety) / sat, 1.0), f.amount(id) / cost)
		if units <= 0.0:
			break
		f.add_good(id, -units * cost)
		got += units
		satiety = minf(satiety + units * sat, 100.0)
		meals.append(id)
		# 28. Chat (Wunsch Max): alle Speisen gleich – Abwechslung gibt einen kleinen Energie-Bonus
		energy = minf(energy + (Goods.energy_of(id) + diet_bonus() * Config.diet_energy) * units, 100.0)
		ate.append(Goods.name_of(id))
	while meals.size() > Config.diet_meals:
		meals.pop_front()
	if not ate.is_empty():
		activity = "eats " + ", ".join(ate)
	if got > 0.0 and not is_child() and f.amount("bier") >= 1.0:
		# Etappe 8: ein Krug Bier zum Essen hebt die Stimmung (zählt auch als Nahrung)
		f.add_good("bier", -1.0)
		satiety = minf(satiety + per_food * 0.5, 100.0)
		mood = minf(mood + Config.beer_mood, 100.0)
	if got <= 0.0:
		_number("nothing to eat …", Color(1, 0.5, 0.4))
	elif _eat_tavern > 0:
		mood = minf(mood + Config.tavern_mood * _eat_tavern + _eat_mood, 100.0)
	else:
		mood = maxf(mood - 3.0, 0.0)   # am Lager schnell etwas hinunterschlingen – nicht befriedigend


## Freizeit-Projekt Dolch (Wunsch Max, zehnter Chat): Holz und Stein besorgt er sich selbst (nicht aus dem Lager),
## dann schnitzt er ihn zu Hause bzw. am Feuer. Mit Dolch hilft er anderen Bewohnern kräftiger.
func _dagger_step(delta: float, f: Node3D) -> void:
	if has_dagger:
		_after_act()
		return
	if not _follow_path(delta, _speed()):
		return
	_act_t += delta
	rotation.z = sin(_act_t * 9.0) * 0.08
	if dagger_wood < 1:
		var forest := get_tree().get_first_node_in_group("forest")
		if forest == null or typeof(_own_target) != TYPE_INT or not forest.has_wood(_own_target):
			_after_act()
			return
		if _act_t >= Config.worker_gather_seconds / (efficiency() * skill_factor("holz")):
			if forest.take_one(_own_target):
				dagger_wood = 1
				train("holz", Config.worker_gather_seconds)
				_number("Wood for the dagger", Color(1, 0.75, 0.45))
			_start_act("dagger")
	elif dagger_stone < 1:
		var rock = _own_target
		if rock == null or typeof(rock) != TYPE_OBJECT or not is_instance_valid(rock) or not rock.is_available():
			_after_act()
			return
		if _act_t >= Config.worker_gather_seconds / (efficiency() * skill_factor("sammeln")):
			if rock.take_one():
				dagger_stone = 1
				_number("Stone for the dagger", Color(0.75, 0.75, 0.8))
			_start_act("dagger")
	elif _act_t >= Config.dagger_carve_time / skill_factor("handwerk"):
		rotation.z = 0.0
		train("handwerk", Config.dagger_carve_time)
		has_dagger = true
		dagger_wood = 0
		dagger_stone = 0
		_number("Stone dagger!", Color(1, 0.9, 0.5))
		accomplish(Config.pride_free)
		f.message.emit("%s has carved a stone dagger." % res_name)
		_after_act()


## ---------------------------------------------------------------- Hilfe (zehnter Chat)
## Wird ein Bewohner von einem Gegner getroffen, kommen andere in der Nähe ihm zu Hilfe (höchstens Config.help_max):
## mit Bogen schießen sie, mit Dolch stechen sie, sonst schlagen sie mit den Fäusten (schwach).
## Nicht: Kinder, Wachen, Schützen auf Turm/Mauer, Fliehende, Ängstliche bei schlechter Stimmung, Verletzte, Schlafende im Haus.
func _call_help(enemy: Node3D) -> void:
	var f := _fort()
	if f == null:
		return
	var n := 0
	for r in f.residents:
		if r.state == State.HELP and r._help_target == enemy:
			n += 1
	for r in f.residents:
		if n >= Config.help_max:
			return
		if r == self or not r.is_alive() or r.is_child() or r.is_guard() or r._fleeing or r.is_sheltered() \
				or r.state in [State.DEFEND, State.HELP, State.PATROL] or r.hp < r.max_hp() * 0.6 or r.refuses():
			continue
		if (r.global_position.z > -12.0) != (global_position.z > -12.0):
			continue
		if r.global_position.distance_to(global_position) > Config.help_range:
			continue
		r.start_help(enemy)
		n += 1


func start_help(enemy: Node3D) -> void:
	if state == State.TEND:
		_end_tend(false)
	if state == State.DELIVER:
		_work_after_delivery = false
		_abort_delivery()
	if state == State.LIFE:
		_end_life()
	if state == State.BUILD:
		_stop_build()
	drop_carry()
	if on_break:
		_end_break(false)
	_stand_up()
	rotation.z = 0.0
	_path.clear()
	state = State.HELP
	_help_target = enemy
	_help_t = Config.help_time
	_hit_cd = 0.3
	_number("helping!", Color(1, 0.8, 0.4))


func _help_step(delta: float) -> void:
	_help_t -= delta
	var e := _help_target
	if e == null or not is_instance_valid(e) or not e.is_alive() or not e.is_in_group("enemies") or _help_t <= 0.0:
		_help_target = null
		state = State.HOME
		_wait = 1.0
		_go_home()
		return
	var d := global_position.distance_to(e.global_position)
	if has_bow:
		var rng: float = _fort().shot_range(Config.resident_bow_range) * 0.8
		if d > rng:
			_step_towards(e.global_position, _speed() * 1.3, delta)
		else:
			_defend(delta)
		return
	var reach: float = 1.2 + (e.hit_radius if "hit_radius" in e else 0.5)
	if d > reach:
		_step_towards(e.global_position, _speed() * 1.3, delta)
		return
	_hit_cd -= delta
	if _hit_cd > 0.0:
		return
	_hit_cd = Config.help_melee_interval * attack_interval_factor()
	var dmg: float = (Config.dagger_damage if has_dagger else Config.fist_damage) * combat_factor()
	e.take_damage(dmg, self)
	train("kampf", Config.combat_xp_per_shot)
	rotation.z = 0.25
	get_tree().create_timer(0.15).timeout.connect(func(): if is_instance_valid(self): rotation.z = 0.0)
	Sfx.play_at("swing", global_position, -12.0)


func _forage_step(delta: float, f: Node3D) -> void:
	var node = _own_target
	if node == null or not is_instance_valid(node):
		_after_act()
		return
	var duty := _act == "duty_food"
	if _own >= (Config.duty_load if duty else 2) or not node.is_available():
		if _own == 0:
			_after_act()
			return
		if duty:
			_duty_to_stock()
			return
		if _path.is_empty() and global_position.distance_to(house.bed_pos()) > 1.0:
			_path_to(house.bed_pos())
		if _follow_path(delta, _speed()):
			pantry = minf(pantry + _own, Config.pantry_max)
			_number("+%d food for home" % _own, Color(0.5, 1, 0.85))
			_own = 0
			_after_act()
		return
	if not _follow_path(delta, _speed()):
		return
	_act_t += delta
	if _act_t >= Config.worker_gather_seconds / (efficiency() * skill_factor("sammeln")) * f.tool_factor("food"):
		_act_t = 0.0
		train("sammeln", Config.worker_gather_seconds)
		if node.take_one():
			_own += 1


# --- Freizeit-Pflicht (19.12.): Holz fürs Feuer, Brei kochen, Essen für das Lager sammeln (fortress.duty_for) ----

## 19.12.: Was er gerade denkt (Bewohner-Menü). In der Freizeit der Grund seiner Wahl, sonst nach seiner Lage.
func thought_text() -> String:
	if is_child():
		return "Playing by the fire." if thought == "" or state != State.LIFE else thought
	if satiety < Config.hungry_below:
		return "Hunger gnaws at me."
	match state:
		State.LIFE:
			return thought
		State.CARRY:
			return "The others are waiting for this load."
		State.BUILD:
			return "Every wall we raise is a night we survive."
		State.DEFEND, State.PATROL, State.WATCH, State.HELP:
			return "Hold. Don't look into the dark."
		State.FOLLOW:
			return "Following the Keeper. Someone has to carry it all."
		State.HEAL:
			return "Not everyone can be saved. I can try."
	if on_break:
		return "A breath, then back to it."
	if _overtime:
		return "One more hour. The village needs it."
	if job != null or has_zone_job():
		return "Work keeps the dark at bay."
	return "Idle hands. Something must need doing." if wits >= 4 else "Nothing to do. Good."


# --- Bitten an den Hüter (19.12., fortress/pleas.gd) ----------------------------------------------------------------

func start_plea(why: String) -> void:
	if state == State.LIFE:
		_stand_up()
	elif state in [State.WORK, State.HOME]:
		rotation.z = 0.0
	state = State.LIFE
	_act = "plea"
	_act_t = 0.0
	activity = "wants to speak with the Keeper"
	thought = why
	_path.clear()


func end_plea() -> void:
	if _act == "plea" and state == State.LIFE:
		_after_act()


## Geht zum Held und wartet dort, bis er antwortet (die Karte öffnet sich, sobald er vor ihm steht).
func _plea_step(delta: float, f: Node3D) -> void:
	var h := get_tree().get_first_node_in_group("player")
	if h == null:
		return
	var to: Vector3 = h.global_position - global_position
	to.y = 0.0
	if to.length() > 2.4:
		_act_t -= delta
		if _act_t <= 0.0 or _path.is_empty():
			_act_t = 0.6
			_path_to(h.global_position - to.normalized() * 1.8)
		_follow_path(delta, _speed() * 1.15)
		return
	rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), minf(delta * 6.0, 1.0))
	f.pleas.on_arrived()


## Stimmung und Treue nach einer Bitte (Max: der Held bekommt nichts).
func keeper_bond(mood_d: float, loyal_d: float) -> void:
	mood = clampf(mood + mood_d, 0.0, 100.0)
	loyalty = clampf(loyalty + loyal_d, 0.0, 100.0)


## Ohne feste Arbeit (kein Gebäude, keine eingeteilte Zone, kein Träger)?
func _jobless() -> bool:
	return job == null and (zone_id == "" or auto_job) and not porter


## Trägt er gerade etwas für das Dorf? Dann bringt er es erst weg (auch wenn die Arbeit oder die Nacht beginnt).
func _duty_busy() -> bool:
	return _act.begins_with("duty") and (_own > 0 or _duty_made > 0)


func _duty_wood_step(delta: float) -> void:
	if _duty_phase == 2:
		_duty_deliver(delta)
		return
	var forest := get_tree().get_first_node_in_group("forest")
	if forest == null or typeof(_own_target) != TYPE_INT or not forest.has_wood(_own_target):
		_start_act("duty_wood")   # Baum leer: nächster (oder mit dem, was er hat, zum Lager)
		return
	if not _follow_path(delta, _speed()):
		return
	_act_t += delta
	rotation.z = sin(_act_t * 9.0) * 0.08
	if _act_t >= Config.worker_gather_seconds / (efficiency() * skill_factor("holz")):
		_act_t = 0.0
		train("holz", Config.worker_gather_seconds)
		if forest.take_one(_own_target):
			_own += 1
		if _own >= Config.duty_load:
			_duty_to_stock()


## Holt Getreide am Lagerplatz, kocht es an der Kochstelle (sonst am Lagerfeuer) und bringt den Brei zurück.
func _duty_cook_step(delta: float, f: Node3D) -> void:
	if _duty_phase == 2:
		_duty_deliver(delta)
		return
	if not _follow_path(delta, _speed()):
		return
	if _duty_phase == 0:
		_own = int(minf(Config.duty_load, f.amount("getreide")))
		if _own < 1:
			_after_act()
			return
		f.add_good("getreide", -_own)
		_duty_phase = 1
		var k: Node3D = null
		for b in f.buildings:
			if b.kind == "kitchen" and b.built and (k == null or b.global_position.distance_to(global_position) \
					< k.global_position.distance_to(global_position)):
				k = b
		activity = "Food is running short – cooking porridge" + ("" if k else " over the campfire")
		_path_to(k.work_spot() if k else _around(f.FIRE_POS, 1.6, 2.2))
		return
	_act_t += delta
	rotation.z = sin(_act_t * 6.0) * 0.05
	if _act_t >= Config.kitchen_seconds / (efficiency() * skill_factor("handwerk")):
		_act_t = 0.0
		train("handwerk", Config.kitchen_seconds)
		_own -= 1
		_duty_made += 1
		if _own <= 0:
			_duty_to_stock()


func _duty_to_stock() -> void:
	rotation.z = 0.0
	_duty_phase = 2
	_path_to(_fort().stockpile.drop_spot(_rng))


func _duty_deliver(delta: float) -> void:
	if not _follow_path(delta, _speed()):
		return
	var f := _fort()
	var what: String = {"duty_wood": "wood for the fire", "duty_cook": "porridge", "duty_food": "food for the stores"}[_act]
	var n := _duty_made if _act == "duty_cook" else _own
	_duty_drop()
	_number("+%d %s" % [n, what], Color(1, 0.75, 0.45) if _act == "duty_wood" else Color(0.5, 1, 0.85))
	mood = maxf(mood - Config.duty_mood, 0.0)
	accomplish(Config.pride_free)
	_after_act()


## Was er für das Dorf trägt, kommt ins Lager (Holz, Gesammeltes, gekochter Brei und ungekochtes Getreide).
func _duty_drop() -> void:
	var f := _fort()
	match _act:
		"duty_wood": f.add_good("holz", _own)
		"duty_food": f.add_good("pilze", _own)
		"duty_cook":
			f.add_good("brei", _duty_made)
			f.add_good("getreide", _own)
	_own = 0
	_duty_made = 0
	_duty_phase = 0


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


func _lie_down() -> void:
	_lying = true
	rotation.x = -PI / 2.0
	position.y = 0.3


func _stand_up() -> void:
	if _seat_b:
		if is_instance_valid(_seat_b):
			_seat_b.free_seat(self)
		_seat_b = null
	if _lying:
		_lying = false
		rotation.x = 0.0
		position.y = 0.0
	rotation.z = 0.0


# --- Träger (Etappe 3 der Mauer) ------------------------------------------------------

## Trägt er gerade (Auftrag läuft)?
func is_carrying() -> bool:
	return state == State.CARRY


## Hat er einen Auftrag angenommen (auch wenn er gerade unterbrochen wurde)?
func has_carry_job() -> bool:
	return not _carry.is_empty()


## Kann er jetzt einen Trageauftrag übernehmen? (drinnen, gesund genug, Arbeitszeit, nicht schon beschäftigt)
func can_carry() -> bool:
	return state == State.HOME and _carry.is_empty() and not is_child() and not _fleeing and not porter \
			and satiety >= Config.hungry_below + 8.0 \
			and hp >= max_hp() * 0.6 and not is_exposed() and on_shift() and cargo == 0


## Was er gerade in Händen trägt ({} = nichts) – für Lager-Anzeige und Speicherstand.
func carried() -> Dictionary:
	if _carry.is_empty() or _carry.get("got", 0) <= 0:
		return {}
	return {"good": _carry["good"], "n": _carry["got"]}


## Auftrag annehmen: zur Abholstelle laufen.
func start_carry(q: Dictionary) -> void:
	_carry = q.duplicate()
	_carry["phase"] = 0
	_carry["got"] = 0
	var src = q["from"]
	if src.has_method("output_free"):
		src.reserved[q["good"]] = src.reserved.get(q["good"], 0.0) + q["n"]
	var dst = q["to"]
	if "incoming" in dst:
		dst.incoming[q["good"]] = dst.incoming.get(q["good"], 0.0) + q["n"]
	state = State.CARRY
	_stand_up()
	activity = "fetching %d %s" % [q["n"], Goods.name_of(q["good"])]
	_route(_spot_of(src))


## Weg zu einem Ziel – liegt es auf der anderen Seite der Mauer (Pfeilhaufen draußen), geht es durchs Tor.
func _route(to: Vector3) -> void:
	_path.clear()
	var outside := to.z < -12.3
	if is_exposed() and not outside:
		_path.append(GATE_OUT)
		_path.append(GATE_IN)
	elif not is_exposed() and outside:
		_path.append(GATE_IN)
		_path.append(GATE_OUT)
	_path.append(to)


func _spot_of(n: Node3D) -> Vector3:
	if n.has_method("drop_spot"):
		return n.drop_spot(_rng)
	if n.has_method("work_spot"):
		return n.work_spot() + Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.6, 0.6))
	return n.global_position


func _carry_step(delta: float) -> void:
	var src = _carry.get("from")
	var dst = _carry.get("to")
	if not is_instance_valid(src) or not is_instance_valid(dst):
		drop_carry()
		_after_carry()
		return
	train("tragen", delta)
	var spd := Config.carrier_speed * _walk() * (Config.trait_fast if has_trait("flink") else 1.0)
	if not _follow_path(delta, spd * (1.0 + Config.carry_skill_speed * skill_level("tragen"))):
		return
	var g: String = _carry["good"]
	var fort := _fort()
	if _carry["phase"] == 0:
		# abholen
		var got := 0
		if src.has_method("output_free"):
			src.reserved[g] = maxf(src.reserved.get(g, 0.0) - _carry["n"], 0.0)
			got = int(minf(_carry["n"], src.output.get(g, 0.0)))
			src.output[g] = src.output.get(g, 0.0) - got
			src.update_label()
		elif fort:
			got = int(minf(_carry["n"], fort.amount(g)))
			if g == "holz":
				got = mini(got, fort.spendable("wood"))   # 37. Chat (Max): die Reserve fürs Feuer bleibt liegen
			fort.add_good(g, -got)
		if got <= 0:
			drop_carry()
			_after_carry()
			return
		_carry["got"] = got
		_load_mat.albedo_color = Goods.color_of(g)
		_carry["phase"] = 1
		activity = "bringing %d %s" % [got, Goods.name_of(g)]
		_route(_spot_of(dst))
		return
	# abliefern
	var n: int = _carry["got"]
	if dst.has_method("input_wanted"):
		dst.incoming[g] = maxf(dst.incoming.get(g, 0.0) - _carry["n"], 0.0)
		dst.input[g] = dst.input.get(g, 0.0) + n
		dst.update_label()
	elif fort:
		fort.add_good(g, n)
	_number("+%d %s" % [n, Goods.name_of(g)], Goods.color_of(g).lightened(0.3))
	_carry = {}
	_after_carry()


## Auftrag abbrechen: Reservierungen freigeben; was er schon trägt, kommt ins Lager (lost = es ist verloren).
func drop_carry(lost := false) -> void:
	if _carry.is_empty():
		return
	var src = _carry.get("from")
	var dst = _carry.get("to")
	var g: String = _carry["good"]
	if _carry["phase"] == 0 and is_instance_valid(src) and src.has_method("output_free"):
		src.reserved[g] = maxf(src.reserved.get(g, 0.0) - _carry["n"], 0.0)
	if is_instance_valid(dst) and "incoming" in dst:
		dst.incoming[g] = maxf(dst.incoming.get(g, 0.0) - _carry["n"], 0.0)
	if _carry.get("got", 0) > 0 and not lost:
		var fort := _fort()
		if fort:
			fort.add_good(g, _carry["got"])
	_carry = {}


func _after_carry() -> void:
	if state == State.CARRY:
		state = State.HOME
	activity = ""
	_wait = 0.5
	_pick_home_target()


# --- Bauen (Etappe 4 der Mauer) ---------------------------------------------------------

## An dieser Baustelle bauen (von der Festung zugeteilt, wenn das Material da ist).
func start_build(site: Node3D) -> void:
	_site = site
	state = State.BUILD
	_stand_up()
	activity = "building: %s" % site.display_name()
	_path.clear()
	var h: Vector2 = site.footprint()
	# eine Stelle am Rand der Baustelle, zur Kamera hin (50. Chat: man sieht ihn hämmern)
	var side := Vector3(1, 0, 1).normalized().rotated(Vector3.UP, _rng.randf_range(-0.9, 0.9))
	var r := absf(side.x) * h.x / 2.0 + absf(side.z) * h.y / 2.0 + 0.45
	_path.append(site.global_position + side * r)


## Baustelle, an der er gerade baut (oder null).
func building_site() -> Node3D:
	return _site if state == State.BUILD and is_instance_valid(_site) else null


## Baustelle ist fertig oder wurde aufgegeben: aufhören.
func leave_site(site: Node3D) -> void:
	if _site == site:
		_stop_build()


func _stop_build() -> void:
	if is_instance_valid(_site):
		_site.builders.erase(self)
		_site.update_label()
	_site = null
	rotation.z = 0.0
	if state == State.BUILD:
		state = State.HOME
		activity = ""
		_wait = 0.5
		_pick_home_target()


func _build_step(delta: float) -> void:
	var f := _fort()
	if not is_instance_valid(_site) or _site.built or f == null or not on_shift() \
			or Zones.recalled(get_tree()) or satiety < Config.hungry_below or not _site.has_site_work():
		_stop_build()   # (kein Material für weitere Arbeit da: er hilft lieber tragen)
		return
	if not _follow_path(delta, _speed()):
		return
	var to := _site.global_position - global_position
	rotation.y = atan2(to.x, to.z)
	_gather_t += delta
	f.site_work(_site, delta * efficiency() * skill_factor("bauen") * f.tool_speed())
	train("bauen", delta)


## ---------------------------------------------------------------- Patrouillen (elfter Chat, Wunsch Max)
## Arbeitet er in der Wachstube? Dann geht er in der Arbeitszeit mit Speer und Bogen draußen vor der Mauer auf Runde
## (zu den Zonen, in denen gesammelt wird), greift Gegner in Config.patrol_sight an und kommt abends heim.
func is_patrol() -> bool:
	return job != null and is_instance_valid(job) and job.kind == "guardhouse" and job.built


## Höchste Kampf-Stufe: Patrouillen lernen weiter.
func combat_cap() -> float:
	return float(Config.patrol_combat_max) if is_patrol() else float(Config.combat_max)


## Ausgerüstet und bereit? Holt sich den Speer aus dem Lager (den Bogen verteilt die Festung, Patrouillen zuerst).
func _patrol_ready() -> bool:
	if combat < Config.patrol_min_combat and _fort() and _ph() == "work" and hp >= max_hp() * 0.6 \
			and satiety >= Config.hungry_below:
		return true   # Ausbildung auf dem Übungsplatz geht auch ohne Ausrüstung
	var f := _fort()
	if f == null or _ph() != "work" or Zones.recalled(get_tree()) or hp < max_hp() * Config.patrol_heal_first \
			or satiety < Config.hungry_below or is_child():
		return false
	if not patrol_spear and f.amount("speere") >= 1.0:
		f.add_good("speere", -1.0)
		patrol_spear = true
		_number("takes a spear", Color(0.9, 0.85, 0.6))
	wgear_take()   # 15. Chat: was an Ausrüstung im Lager liegt (fehlt etwas, geht er trotzdem)
	if not patrol_spear or not has_bow:
		_wait = 5.0
		return false
	return true


## ---------------------------------------------------------------- Ausrüstung für Patrouillen und Wachen (15. Chat)
## Nimmt aus dem Lager, was ihm noch fehlt und dort liegt.
func wgear_take() -> void:
	var f := _fort()
	if f == null or is_child():
		return
	var took := []
	for g in GearData.WATCH:
		if not wgear.has(g) and f.amount(g) >= 1.0:
			f.add_good(g, -1.0)
			wgear[g] = true
			took.append(GearData.WATCH[g]["name"])
			if g != "schild":
				hp += Config.watch_helm_hp if g == "wachhelm" else Config.watch_vest_hp   # mehr Leben gleich voll dazu
	if not took.is_empty():
		_number("puts on: " + ", ".join(took), Color(0.75, 0.85, 1.0))
		_show_wgear()


## Alles zurück ins Lager (keine Patrouille/Wache mehr).
func wgear_return() -> void:
	if wgear.is_empty():
		return
	var f := _fort()
	for g in wgear:
		if f:
			f.add_good(g, 1.0)
	wgear.clear()
	hp = minf(hp, max_hp())
	_show_wgear()


## Gestorben: jedes Teil bleibt mit Config.watch_drop_chance liegen (Max: 60 %), sonst ist es kaputt.
func wgear_drop() -> void:
	var f := _fort()
	var i := 0
	for g in wgear:
		if f and _rng.randf() < Config.watch_drop_chance:
			f.add_gear_drop(global_position + Vector3(0.6 * i - 0.6, 0, 0.4), g)
		i += 1
	wgear.clear()


func wgear_text() -> String:
	var n := []
	for g in GearData.WATCH:
		if wgear.has(g):
			n.append(GearData.WATCH[g]["name"])
	return ", ".join(n)


## Figur beim ersten Bild bauen (erst dann steht der Name fest: Frau oder Mann), dann Tempo an die Animation geben.
func _fig_step(delta: float) -> void:
	if fig == null:
		fig = Figur.make(self, "Female_Peasant" if ResidentData.is_woman(res_name) else "Male_Peasant")
		for mi: MeshInstance3D in fig.root.find_children("*", "MeshInstance3D", true, false):
			mi.material_overlay = Lights.rim_material()   # 39. Chat: Randlicht (lesbarer)
		for g in [["wachhelm", "Head", Vector3(0, 0.12, 0)], ["schild", "lowerarm_l", Vector3(0, 0.12, 0)],
				["lederwams", "spine_02", Vector3(0, 0.05, 0)]]:
			var m: Node3D = _wgear_meshes[g[0]]
			remove_child(m)
			m.transform = Transform3D(Basis(), g[2])
			fig.attach(g[1], m)
		_last_pos = global_position
	fig.skin_mat.albedo_color = Color(1, 0.6, 0.55) if _flash > 0.0 else Figur.SKIN
	var w := _work_anim()
	visible = not (w[0] != "" and state == State.HOME and job.inside_work(self))   # 52. Chat: arbeitet drinnen
	fig.work(w[0], w[1])
	fig.update(global_position.distance_to(_last_pos) / maxf(delta, 0.001))
	_last_pos = global_position


## 50. Chat (Max: Arbeiter sieht man am Gebäude arbeiten): welche Arbeits-Animation gerade läuft [Animation, Werkzeug].
func _work_anim() -> Array:
	if on_break or _fleeing:
		return ["", ""]
	match state:
		State.LIFE:
			if _seat_b and _path.is_empty():
				return ["Sitting_Idle", ""]   # 52. Chat: Gäste sitzen am Tisch im Wirtshaus
		State.HOME:
			if _at_work_place() and on_shift() and job.built and not job.resting \
					and (job.kind != "guardhouse" or night_shift()):
				return job.work_anim(self)   # 56. Chat: Helfer mit eigener Bewegung
		State.WORK:
			if _gather_t > 0.0:
				return {"wood": ["TreeChopping", "axt"], "stone": ["TreeChopping", "hacke"]}.get(wk(), ["Farm_Harvest", ""])
		State.BUILD:
			if _gather_t > 0.0 and _path.is_empty():
				return ["Fixing_Kneeling", "hammer"]
	return ["", ""]


## Steht er an seinem Arbeitsplatz am Gebäude?
func _at_work_place() -> bool:
	return job != null and is_instance_valid(job) and BuildingDefs.WORK_ANIM.has(job.kind) \
			and not BuildingDefs.is_outside_kind(job.kind) and Vector2(_target.x - global_position.x, _target.z - global_position.z).length() < 0.3


func _build_wgear_meshes() -> void:
	var helm := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.2
	hs.height = 0.2
	hs.is_hemisphere = true
	helm.mesh = hs
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(0.6, 0.62, 0.66)
	hm.metallic = 0.6
	helm.material_override = hm
	helm.position.y = 1.4
	add_child(helm)
	_wgear_meshes["wachhelm"] = helm
	var sh := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.26
	sc.bottom_radius = 0.26
	sc.height = 0.05
	sc.radial_segments = 10
	sh.mesh = sc
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.6, 0.45, 0.28)
	sh.material_override = sm
	sh.position = Vector3(-0.33, 0.85, 0.05)
	sh.rotation.z = PI / 2.0
	add_child(sh)
	_wgear_meshes["schild"] = sh
	var vest := MeshInstance3D.new()
	var vc := CylinderMesh.new()
	vc.top_radius = 0.3
	vc.bottom_radius = 0.31
	vc.height = 0.45
	vc.radial_segments = 8
	vest.mesh = vc
	var vm := StandardMaterial3D.new()
	vm.albedo_color = Color(0.45, 0.3, 0.2)
	vest.material_override = vm
	vest.position.y = 0.85
	add_child(vest)
	_wgear_meshes["lederwams"] = vest
	_show_wgear()


func _show_wgear() -> void:
	for g in _wgear_meshes:
		_wgear_meshes[g].visible = wgear.has(g)


## Was fehlt der Patrouille? (für das Menü) "" = alles da.
func patrol_missing() -> String:
	var m := []
	if not patrol_spear:
		m.append("Spear")
	if not has_bow:
		m.append("Bow")
	return " and ".join(m)


func _start_patrol() -> void:
	_stand_up()
	state = State.PATROL
	_patrol_target = null
	_patrol_wait = 0.0
	_path.clear()
	activity = "on patrol"


func _patrol_step(delta: float) -> void:
	var f := _fort()
	if f == null or _ph() != "work" or Zones.recalled(get_tree()) or satiety < Config.hungry_below \
			or hp < max_hp() * Config.patrol_flee_hp:
		_patrol_target = null
		if _spear:
			_spear.visible = false
		activity = ""
		_go_home()
		return
	if combat < Config.patrol_min_combat:
		# Ausbildung: erst auf dem Übungsplatz üben, dann hinaus
		activity = "in training (combat %.1f / %d)" % [combat, int(Config.patrol_min_combat)]
		if _path.is_empty() and global_position.distance_to(f.training_spot()) > 2.5:
			_path_to(f.training_spot() + Vector3(_rng.randf_range(-1.2, 1.2), 0, _rng.randf_range(0.8, 1.4)))
		if not _follow_path(delta, _speed()):
			return
		train("kampf", delta)
		rotation.z = sin(Time.get_ticks_msec() / 80.0) * 0.12
		if combat >= Config.patrol_min_combat:
			rotation.z = 0.0
			_number("trained!", Color(1, 0.85, 0.45))
		return
	train("kampf", delta * Config.patrol_train)
	_patrol_scan -= delta
	if _patrol_scan <= 0.0:
		_patrol_scan = 0.3
		if _patrol_target == null or not is_instance_valid(_patrol_target) or not _patrol_target.is_alive() \
				or not _patrol_target.is_in_group("enemies"):
			_patrol_target = null
		elif not _patrol_target.threatens(global_position) and Time.get_ticks_msec() - _patrol_hit_ms > 5000:
			_patrol_target = null   # defensiv: zieht er sich zurück, lässt die Patrouille ihn ziehen
		if _patrol_target == null:
			var best_d := Config.patrol_sight
			for e in get_tree().get_nodes_in_group("enemies"):
				if e.is_alive() and e.global_position.z < -12.0 and Lights.can_see(e.global_position, global_position) \
						and e.threatens(global_position):   # nur draußen, nur Sichtbares, nur wer etwas vorhat (defensiv)
					var d := global_position.distance_to(e.global_position)
					if d < best_d:
						best_d = d
						_patrol_target = e
	_spear_anim(delta, false)
	var e := _patrol_target
	if e != null and is_instance_valid(e) and e.is_alive() and is_exposed():
		activity = "Patrol: fighting"
		_path.clear()
		var d := global_position.distance_to(e.global_position)
		if float(e.hp) > Config.patrol_engage_hp * _patrol_buddies():
			# zu stark für den Speer: Abstand halten, der Bogen schießt von selbst
			activity = "Patrol: keeps distance and shoots"
			if d < Config.patrol_keep_away:
				var away := global_position - e.global_position
				away.y = 0.0
				var to := global_position + away.normalized() * 3.0
				to.z = minf(to.z, -13.0)   # draußen bleiben
				_step_towards(to, _speed() * 1.1, delta)
			elif d > f.shot_range(Config.resident_bow_range) * 0.8:
				_step_towards(e.global_position, _speed(), delta)
			return
		var reach: float = 1.6 + (e.hit_radius if "hit_radius" in e else 0.5)
		if d > reach:
			_step_towards(e.global_position, _speed() * 1.2, delta)   # der Bogen schießt unterwegs von selbst
			return
		_hit_cd -= delta
		if _hit_cd > 0.0:
			return
		_hit_cd = Config.patrol_stab_interval * attack_interval_factor()
		e.take_damage(Config.patrol_spear_damage * combat_factor(), self)
		train("kampf", Config.combat_xp_per_shot)
		stab()
		Sfx.play_at("swing", global_position, -12.0)
		return
	activity = "on patrol"
	if _path.is_empty():
		_patrol_wait -= delta
		if _patrol_wait > 0.0:
			return
		_patrol_wait = Config.patrol_wait
		var route: Array = f.patrol_route()
		_patrol_i = (_patrol_i + 1) % route.size()
		_path_to(route[_patrol_i] + Vector3(_rng.randf_range(-2.0, 2.0), 0, _rng.randf_range(-2.0, 2.0)))
	_follow_path(delta, _speed())


## Wie viele Patrouillen (mit ihm) sind gerade in der Nähe? Zu zweit trauen sie sich an stärkere Gegner.
func _patrol_buddies() -> int:
	var n := 1
	var f := _fort()
	if f:
		for r in f.residents:
			if r != self and r.state == State.PATROL and r.global_position.distance_to(global_position) < 10.0:
				n += 1
	return n


## ---------------------------------------------------------------- Turmwache (Wunsch Max, 4.12.)
## Arbeitet er am kleinen Wachturm draußen? Dann geht er in der Arbeitszeit hinaus, steigt hinauf und schießt von oben
## (das Schießen macht der Turm, building._outpost_step). Abends, hungrig oder schwer verletzt kommt er herunter und heim.
var _on_watch := false


func is_watch() -> bool:
	return job != null and is_instance_valid(job) and (job.kind == "outpost" or BuildingDefs.is_outwork(job.kind)) and job.built


## 22. Chat: Fischer/Erzhauer draußen (gleicher Ablauf wie die Turmwache, nur unten am Bach statt oben).
func is_outworker() -> bool:
	return job != null and is_instance_valid(job) and BuildingDefs.is_outwork(job.kind)


## Begleitschutz (22. Chat): Ist eine Patrouille in der Nähe (nur draußen)?
func escorted() -> bool:
	if not is_exposed():
		return false
	var f := _fort()
	if f == null:
		return false
	for p in f.patrol_points:
		if Vector2(p.x - global_position.x, p.z - global_position.z).length() < Config.escort_range:
			return true
	return false


func is_on_watch() -> bool:
	return _on_watch and state == State.WATCH


func _watch_ready() -> bool:
	var f := _fort()
	return f != null and _ph() == "work" and not Zones.recalled(get_tree()) and hp >= max_hp() * 0.6 \
			and satiety >= Config.hungry_below and not is_child()


func _start_watch() -> void:
	_stand_up()
	state = State.WATCH
	if is_outworker():
		_path_to(job.global_position + job.outwork_spot(self))
		activity = "goes out to the brook (%s)" % job.display_name()
		return
	_path_to(job.watch_spot())
	activity = "goes to the small watchtower"


func _watch_step(delta: float) -> void:
	var f := _fort()
	if not is_watch() or f == null or _ph() != "work" or Zones.recalled(get_tree()) \
			or satiety < Config.hungry_below or hp < max_hp() * Config.patrol_flee_hp:
		_leave_watch()
		activity = ""
		_go_home()
		return
	if _on_watch and is_outworker():
		activity = "fishing at the brook" + (" (escort)" if escorted() else "")
		rotation.z = sin(Time.get_ticks_msec() / 1000.0 * 5.0) * 0.06
		return
	if _on_watch:
		activity = "keeps watch on the small watchtower"
		var e: Node3D = null
		var best := Config.outpost_range
		for x in get_tree().get_nodes_in_group("enemies"):
			var d := global_position.distance_to(x.global_position)
			if x.is_alive() and d < best and Lights.can_see(x.global_position, global_position) and x.threatens(global_position):
				best = d
				e = x
		if e:
			var to := e.global_position - global_position
			rotation.y = atan2(to.x, to.z)
		return
	if not _follow_path(delta, _speed()):
		return
	_on_watch = true   # oben – mehrere Turmwachen stehen nebeneinander (16. Chat)
	if is_outworker():
		global_position = job.global_position + job.outwork_spot(self)
		rotation.y = PI / 2.0 if job.kind == "fisherhut" else 0.0   # Fischer schaut aufs Wasser (Osten)
		return
	global_position = job.global_position + job.watch_top(self)


func _leave_watch() -> void:
	if not _on_watch:
		return
	_on_watch = false
	if is_instance_valid(job) and job.kind == "outpost":
		global_position = job.watch_spot()
	else:
		global_position.y = 0.0
	position.y = 0.0



## ---------------------------------------------------------------- Heiler (27. Chat, Wunsch Max)
## Arbeitet er in der Heilerstube? Dann lernt er dort erst das Heilen (Stufe Config.healer_train), danach läuft er
## in der Arbeitszeit mit der Patrouille mit (hinterher, mit Abstand) und heilt Verletzte in der Nähe: Bewohner,
## Wachen und Patrouillen. Ohne Patrouille bleibt er im Dorf und kümmert sich dort um Verletzte.
var _heal_cd := 0.0
var _heal_target: Node3D = null
var _heal_repath := 0.0


func is_healer() -> bool:
	return job != null and is_instance_valid(job) and job.kind == "infirmary" and job.built


func _healer_ready() -> bool:
	var f := _fort()
	return f != null and _ph() == "work" and not Zones.recalled(get_tree()) and hp >= max_hp() * 0.6 \
			and satiety >= Config.hungry_below and not is_child()


func _start_heal() -> void:
	_stand_up()
	state = State.HEAL
	_heal_target = null
	_heal_repath = 0.0
	_path.clear()
	activity = "Healer"


func _heal_power() -> float:
	return Config.healer_amount * (1.0 + 0.15 * skill_level("heilen"))


func _heal_step(delta: float) -> void:
	var f := _fort()
	if f == null or not is_healer() or _ph() != "work" or Zones.recalled(get_tree()) \
			or satiety < Config.hungry_below or hp < max_hp() * Config.patrol_flee_hp:
		activity = ""
		_go_home()
		return
	# Ausbildung in der Heilerstube
	if skill_level("heilen") < Config.healer_train:
		activity = "learning to heal"
		if _path.is_empty() and global_position.distance_to(job.work_spot()) > 2.0:
			_path_to(job.work_spot())
		if not _follow_path(delta, _speed()):
			return
		train("heilen", delta)
		if skill_level("heilen") >= Config.healer_train:
			_number("trained!", Color(0.6, 1.0, 0.7))
		return
	train("heilen", delta * 0.2)
	_heal_cd -= delta
	_heal_repath -= delta
	# Verletzte in der Nähe: der schlimmste zuerst
	if _heal_repath <= 0.0:
		_heal_target = null
		var worst := 0.97
		for r in f.residents:
			if not is_instance_valid(r) or r.hp <= 0.0:
				continue
			var k: float = r.hp / maxf(r.max_hp(), 1.0)
			if k < worst and r.global_position.distance_to(global_position) < Config.healer_seek:
				worst = k
				_heal_target = r
		# niemand in der Nähe: schwer Verletzte im Lager (hinter der Mauer) auch weiter weg aufsuchen
		if _heal_target == null and not is_exposed():
			var bd2 := INF
			for r in f.residents:
				if not is_instance_valid(r) or r.hp <= 0.0 or r.is_exposed():
					continue
				var dd2: float = r.global_position.distance_to(global_position)
				if r.hp < r.max_hp() * 0.7 and dd2 < bd2:
					bd2 = dd2
					_heal_target = r
	if _heal_target != null and is_instance_valid(_heal_target) and _heal_target.hp < _heal_target.max_hp():
		var d := global_position.distance_to(_heal_target.global_position)
		activity = "Healer: tending %s" % _heal_target.res_name
		if d > Config.healer_range:
			if _heal_repath <= 0.0:
				_heal_repath = 1.0
				_path_to(_heal_target.global_position)
			_follow_path(delta, _speed() * 1.1)
			return
		_path.clear()
		if _heal_cd <= 0.0:
			_heal_cd = Config.healer_interval
			var h := minf(_heal_power(), _heal_target.max_hp() - _heal_target.hp)
			_heal_target.hp += h
			_heal_target._update_hp_bar()
			_heal_target._number("+%d" % roundi(h), Color(0.4, 1, 0.5))
			Lights.cold_flash(_heal_target.global_position, 1.6, Color(0.55, 1.0, 0.7), 0.8)
			Sfx.play_at("shimmer", global_position, -14.0, 0.1)
			train("heilen", 1.0)
		return
	# niemand verletzt: der nächsten Patrouille folgen – sonst im Dorf an der Heilerstube warten
	if _heal_repath <= 0.0:
		_heal_repath = 1.0
		var lead: Node3D = null
		var bd := INF
		for r in f.residents:
			if is_instance_valid(r) and r.state == State.PATROL:
				var dd: float = r.global_position.distance_to(global_position)
				if dd < bd:
					bd = dd
					lead = r
		if lead != null:
			activity = "Healer: going with the patrol"
			if bd > Config.healer_follow:
				var back := global_position - lead.global_position
				back.y = 0.0
				_path_to(lead.global_position + back.normalized() * Config.healer_follow * 0.8)
			else:
				_path.clear()
		else:
			activity = "Healer: waiting for the wounded"
			if global_position.distance_to(job.work_spot()) > 3.0:
				_path_to(job.work_spot())
	_follow_path(delta, _speed())
