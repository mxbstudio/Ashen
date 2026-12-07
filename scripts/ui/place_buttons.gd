## Zwei Knöpfe rechts über dem Dash-Knopf, nur draußen sichtbar:
##  - "Kleine Fackel" (1 Holz): steckt eine kurz brennende Fackel vor dem Hüter in den Boden
##  - "Feuerstelle" (5 Stein + 1 Holz): baut eine nachfüllbare Feuerstelle vor dem Hüter
## Bezahlt wird zuerst aus der Trage, der Rest aus dem Lager (das letzte Holz bleibt fürs Feuer).
## Dazu (31. Chat, Wunsch Max) überall – drinnen und draußen – „Palisade“ (Taste P): setzt einen Palisaden-Bauplatz auf
## das Rasterfeld, auf dem der Held steht, bzw. nimmt ihn wieder weg (Bezahlung wie bei allen Baustellen: Träger).
extends Control

const SmallTorch := preload("res://scripts/zones/small_torch.gd")
const FirePit := preload("res://scripts/zones/fire_pit.gd")

@export var player: Node3D
@export var fortress: Node3D

var _torch_btn: Button
var _pit_btn: Button
var _drop_btn: Button              # „Abladen“: Trage als Haufen an einem Lagerplatz draußen (Taste G)
var _pal_btn: Button               # „Palisade“ (31. Chat)
var _depot: Node3D = null
var _pal_cell := Vector3.INF       # Rasterfeld für den Palisaden-Knopf
var _pal_there: Node3D = null      # dort steht schon eine Palisade (bzw. Baustelle) -> Knopf nimmt sie weg
var _pal_why := ""                 # warum hier keine Palisade geht ("" = geht)
var _pal_t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_torch_btn = UiStyle.button("", Color(1, 0.7, 0.3), 18, Vector2(125, 72))
	_torch_btn.pressed.connect(_place_torch)
	_pit_btn = UiStyle.button("", Color(0.85, 0.5, 0.3), 18, Vector2(125, 72))
	_pit_btn.pressed.connect(_place_pit)
	_drop_btn = UiStyle.button("", Color(0.85, 0.75, 0.5), 18, Vector2(125, 72))
	_drop_btn.pressed.connect(_drop)
	_pal_btn = UiStyle.button("", Color(0.75, 0.6, 0.4), 18, Vector2(125, 72))
	_pal_btn.pressed.connect(_palisade)
	for b in [_torch_btn, _pit_btn, _drop_btn, _pal_btn]:
		b.add_to_group("touch_blockers")
		b.visible = false
		add_child(b)


## Wie viel hat man von einer Sache (Trage + Lager; beim Holz bleibt die Reserve fürs Feuer)?
func _available(kind: String) -> int:
	return player.carry[kind] + fortress.spendable(kind)


func _pay(kind: String, n: int) -> void:
	var from_carry := mini(player.carry[kind], n)
	player.carry[kind] -= from_carry
	if kind == "wood":
		fortress.wood -= n - from_carry
	else:
		fortress.stone -= n - from_carry


## Wichtig: Sichtbarkeit nur ändern, wenn nötig – sonst geht ein Fingertipp verloren.
func _process(delta: float) -> void:
	var show: bool = player.is_alive() and not get_tree().paused and player.on_tower == null \
			and player.global_position.z < -12.5
	if _torch_btn.visible != show:
		_torch_btn.visible = show
		_pit_btn.visible = show
	_depot = _near_depot() if show and player.carry_total() > 0 else null
	if _drop_btn.visible != (_depot != null):
		_drop_btn.visible = _depot != null
	var vp := get_viewport_rect().size
	var right := UiStyle.column(vp).end.x
	var pal_show: bool = player.is_alive() and not get_tree().paused and player.on_tower == null
	if _pal_btn.visible != pal_show:
		_pal_btn.visible = pal_show
	if pal_show:
		_pal_update(delta)
		_pal_btn.size = _pal_btn.custom_minimum_size
		_pal_btn.position = Vector2(right - 130, vp.y - (709 if show else 545))
	if not show:
		return
	var n_t := get_tree().get_nodes_in_group("small_torches").size()
	_torch_btn.text = "Kl. Fackel\n%d Holz  (%d/%d)" % [Config.small_torch_cost, n_t, Config.small_torch_max]
	_torch_btn.disabled = _available("wood") < Config.small_torch_cost or n_t >= Config.small_torch_max
	var n_p := get_tree().get_nodes_in_group("fire_pits").size()
	_pit_btn.text = "Feuerstelle\n%d Stein  (%d/%d)" % [Config.firepit_stone_cost, n_p, Config.firepit_max]
	_pit_btn.disabled = _available("stone") < Config.firepit_stone_cost or _available("wood") < 1 \
			or n_p >= Config.firepit_max
	_torch_btn.size = _torch_btn.custom_minimum_size
	_pit_btn.size = _pit_btn.custom_minimum_size
	_torch_btn.position = Vector2(right - 130, vp.y - 545)   # über der Skill-Leiste, rechts
	_pit_btn.position = Vector2(right - 130, vp.y - 627)
	if _depot:
		_drop_btn.text = "Abladen\n(Haufen)" + UiStyle.key_hint("G").replace("  ", " ")
		_drop_btn.size = _drop_btn.custom_minimum_size
		_drop_btn.position = Vector2(right - 130, vp.y - 791)


## Lagerplatz draußen in Reichweite (an Fackel, Leuchtfeuer oder Feuerstelle)?
func _near_depot() -> Node3D:
	for d in get_tree().get_nodes_in_group("depots"):
		if d.global_position.distance_to(player.global_position) < 4.0:
			return d
	return null


## Trage als Haufen ablegen – die Karren holen ihn irgendwann ab.
func _drop() -> void:
	if _depot == null:
		return
	var parts := []
	for k in [["wood", "Holz"], ["food", "Nahrung"], ["stone", "Stein"]]:
		var n: int = _depot.put(k[0], player.carry[k[0]])
		player.carry[k[0]] -= n
		if n > 0:
			parts.append("%d %s" % [n, k[1]])
	if parts.is_empty():
		get_tree().call_group("hud", "toast", "Der Haufen ist voll")
	else:
		get_tree().call_group("hud", "toast", "Abgeladen: " + ", ".join(parts) + " – die Karren holen es ab")
		Sfx.play("pickup", -4.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("drop_pile") and _drop_btn.visible and not get_tree().paused:
		_drop()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("palisade") and _pal_btn.visible:
		_palisade()
		get_viewport().set_input_as_handled()


# --- Palisade (31. Chat, Wunsch Max: „dort, wo der Held steht, per Knopf setzen oder wegnehmen“) -----------

## Rasterfeld unter dem Helden. Steht dort nichts, aber direkt vor ihm (er drückt gegen ein fertiges Stück),
## gilt das Stück vor ihm – so lassen sich auch fertige Palisaden abreißen.
func _pal_update(delta: float) -> void:
	_pal_t -= delta
	if _pal_t > 0.0:
		return
	_pal_t = 0.15
	_pal_cell = fortress.pal_cell(player.global_position)
	_pal_there = fortress.palisade_at(_pal_cell) if _pal_cell != Vector3.INF else null
	if _pal_there == null:
		var ahead: Vector3 = fortress.pal_cell(player.global_position + player.facing * 1.0)
		if ahead != Vector3.INF and ahead != _pal_cell and fortress.palisade_at(ahead) != null:
			_pal_cell = ahead
			_pal_there = fortress.palisade_at(ahead)
	_pal_why = "" if _pal_there else ("hier geht es nicht" if _pal_cell == Vector3.INF else fortress.palisade_blocker(_pal_cell))
	var key := UiStyle.key_hint("P").replace("  ", " ")
	if _pal_there:
		_pal_btn.text = ("Palisade\nabreißen" if _pal_there.built else "Bauplatz\nwegnehmen") + key
	elif _pal_why == "":
		_pal_btn.text = "Palisade\n%d Holz%s" % [Config.cost_palisade, key]
	else:
		_pal_btn.text = "Palisade\n(nicht hier)" + key
	_pal_btn.modulate.a = 1.0 if _pal_there or _pal_why == "" else 0.55


func _palisade() -> void:
	_pal_t = 0.0
	_pal_update(0.0)
	if _pal_there:
		var site: bool = not _pal_there.built
		fortress.remove_palisade(_pal_there)
		get_tree().call_group("hud", "toast", "Bauplatz weggenommen – das Material kommt zurück" if site
				else "Palisade abgerissen (+1 Holz)")
	elif _pal_why != "":
		get_tree().call_group("hud", "toast", "Keine Palisade hier: " + _pal_why)
		return
	else:
		var b: Node3D = fortress.add_site("palisade", _pal_cell - fortress.global_position)
		var ob = fortress.palisade_obstacle(_pal_cell)
		get_tree().call_group("hud", "toast", "Palisaden-Bauplatz gesetzt – Träger bringen %d Holz%s" % [Config.cost_palisade,
				"" if ob == null else ", die Bauleute roden zuerst den %s" % ("Fels" if ob is Node else "Baum")])
		b.update_label()
	Sfx.play("pickup", -4.0)
	_pal_t = 0.0
	_pal_update(0.0)


## Stelle vor dem Hüter.
func _spot() -> Vector3:
	var p: Vector3 = player.global_position + player.facing * 1.3
	p.y = 0
	return p


func _place_torch() -> void:
	if _available("wood") < Config.small_torch_cost:
		return
	_pay("wood", Config.small_torch_cost)
	var t := Node3D.new()
	t.set_script(SmallTorch)
	_world().add_child(t)
	t.global_position = _spot()
	t.built = true
	t.fuel = t.max_fuel()
	t._update_visuals()
	Sfx.play("ignite", -4.0)


func _place_pit() -> void:
	var at := _spot()
	for other in get_tree().get_nodes_in_group("fire_pits") + get_tree().get_nodes_in_group("torches"):
		if Vector2(other.global_position.x - at.x, other.global_position.z - at.z).length() < 4.0:
			get_tree().call_group("hud", "toast", "Zu nah an einem anderen Feuer")
			return
	if _available("stone") < Config.firepit_stone_cost or _available("wood") < 1:
		return
	_pay("stone", Config.firepit_stone_cost)
	_pay("wood", 1)
	var pit := Node3D.new()
	pit.set_script(FirePit)
	_world().add_child(pit)
	pit.global_position = _spot()
	pit.build()
	pit.fuel = pit.seconds_per_wood()   # erste Füllung: 1 Holz
	pit._update_visuals()
	get_tree().call_group("hud", "toast", "Feuerstelle gebaut – Bewohner bringen Holz, wenn sie ausgeht")


## Hierhin kommen die gebauten Lichter (gespeichert werden sie über save_game.gd).
func _world() -> Node:
	return get_tree().get_first_node_in_group("world")
