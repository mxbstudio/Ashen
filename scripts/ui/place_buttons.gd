## Zwei Knöpfe rechts über dem Dash-Knopf, nur draußen sichtbar:
##  - "Kleine Fackel" (1 Holz): steckt eine kurz brennende Fackel vor dem Hüter in den Boden
##  - "Feuerstelle" (5 Stein + 1 Holz): baut eine nachfüllbare Feuerstelle vor dem Hüter
## Bezahlt wird zuerst aus der Trage, der Rest aus dem Lager (das letzte Holz bleibt fürs Feuer).
## Dazu (31./32. Chat, Wunsch Max) „Palisade“ (Taste P): auf einer Sechseck-Seite einer Feuerstelle setzt er Palisaden-
## Bauplätze auf die ganze Seite unter dem Helden bzw. nimmt sie wieder weg (Bezahlung wie bei allen Baustellen: Träger).
## Feuerstellen rasten in ein festes Wabenraster ein (fortress.hex_center); die Wabe davor zeigt eine schwache Vorschau.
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
var _pal_side: Array = []          # Sechseck-Seite unter dem Helden (fortress.pal_side_at)
var _pal_ks: Array = []            # diese Stücke der Seite würden gebaut (Wege bleiben frei)
var _pal_there: Array = []         # Stücke, die dort schon stehen (bzw. Baustellen) -> Knopf nimmt sie weg
var _pal_why := ""                 # warum hier keine Palisade geht ("" = geht)
var _pal_t := 0.0
var _pit_ghost: MeshInstance3D    # Vorschau: in diese Wabe käme die Feuerstelle
var _pit_why := ""                 # warum dort keine Feuerstelle geht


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
	_pit_ghost = MeshInstance3D.new()
	_pit_ghost.mesh = FirePit.hex_mesh()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.85, 0.9, 1.0, 0.12)
	_pit_ghost.material_override = m
	_pit_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pit_ghost.visible = false
	fortress.add_child.call_deferred(_pit_ghost)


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
	if show:
		_pal_update(delta)
	var pal_show := show and not _pal_side.is_empty()   # nur auf einer Sechseck-Seite einer Feuerstelle
	if _pal_btn.visible != pal_show:
		_pal_btn.visible = pal_show
	if not show:
		_pit_ghost.visible = false
		return
	var n_t := get_tree().get_nodes_in_group("small_torches").size()
	_torch_btn.text = "Kl. Fackel\n%d Holz  (%d/%d)" % [Config.small_torch_cost, n_t, Config.small_torch_max]
	_torch_btn.disabled = _available("wood") < Config.small_torch_cost or n_t >= Config.small_torch_max
	var n_p := get_tree().get_nodes_in_group("fire_pits").size()
	_pit_btn.text = "Feuerstelle\n%d Stein  (%d/%d)" % [Config.firepit_stone_cost, n_p, Config.firepit_max]
	_pit_btn.disabled = _available("stone") < Config.firepit_stone_cost or _available("wood") < 1 \
			or n_p >= Config.firepit_max
	_pit_ghost.visible = not _pit_btn.disabled and _pit_why == ""
	_torch_btn.size = _torch_btn.custom_minimum_size
	_pit_btn.size = _pit_btn.custom_minimum_size
	_pal_btn.size = _pal_btn.custom_minimum_size
	_pal_btn.position = Vector2(right - 130, vp.y - 709)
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


# --- Palisade (31./32. Chat, Wunsch Max: nur ganze Sechseck-Seiten der Feuerstellen-Waben) --------------------

## Steht der Held auf einer Sechseck-Seite einer Feuerstelle draußen, gilt die ganze Seite. Dazu die Wabe vor ihm
## für die nächste Feuerstelle (Vorschau).
func _pal_update(delta: float) -> void:
	_pal_t -= delta
	if _pal_t > 0.0:
		return
	_pal_t = 0.15
	var c: Vector3 = fortress.hex_center(_spot())
	_pit_why = fortress.pit_blocker(c)
	_pit_ghost.global_position = c + Vector3(0, 0.03, 0)
	_pal_side = fortress.pal_side_at(player.global_position)
	_pal_there = fortress.palisade_side(_pal_side)
	_pal_why = ""
	_pal_ks = []
	if _pal_side.is_empty():
		_pal_why = "nur auf den Seiten der Feuerstellen-Waben"
	elif _pal_there.is_empty():
		var plan: Array = fortress.palisade_plan(_pal_side)
		_pal_ks = plan[0]
		_pal_why = plan[1]
	var key := UiStyle.key_hint("P").replace("  ", " ")
	if not _pal_there.is_empty():
		_pal_btn.text = ("Palisade\nabreißen" if _pal_there.all(func(b): return b.built) else "Bauplatz\nwegnehmen") + key
	elif _pal_why == "":
		_pal_btn.text = "Palisade\n%d Holz%s" % [Config.cost_palisade * _pal_ks.size(), key]
	else:
		_pal_btn.text = "Palisade\n(nicht hier)" + key
	_pal_btn.modulate.a = 1.0 if not _pal_there.is_empty() or _pal_why == "" else 0.55


func _palisade() -> void:
	_pal_t = 0.0
	_pal_update(0.0)
	if not _pal_there.is_empty():
		var wood := 0
		for b in _pal_there:
			wood += 1 if b.built else 0
			fortress.remove_palisade(b)
		get_tree().call_group("hud", "toast", "Palisade abgerissen (+%d Holz)" % wood if wood > 0
				else "Bauplatz weggenommen – das Material kommt zurück")
	elif _pal_why != "":
		get_tree().call_group("hud", "toast", "Keine Palisade hier: " + _pal_why)
		return
	else:
		var clear := false
		for b in fortress.add_palisade(_pal_side, _pal_ks):
			b.update_label()
			clear = clear or fortress.palisade_obstacle(b.global_position) != null
		get_tree().call_group("hud", "toast", "Palisaden-Bauplatz gesetzt – Träger bringen %d Holz%s%s" % [
				Config.cost_palisade * _pal_ks.size(), ", die Bauleute roden zuerst" if clear else "",
				" (der Weg bleibt frei)" if _pal_ks.size() < _pal_side[2] else ""])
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
	var at: Vector3 = fortress.hex_center(_spot())   # 32. Chat: rastet in die Wabe ein
	var why: String = fortress.pit_blocker(at)
	if why != "":
		get_tree().call_group("hud", "toast", "Keine Feuerstelle hier: " + why)
		return
	if _available("stone") < Config.firepit_stone_cost or _available("wood") < 1:
		return
	_pay("stone", Config.firepit_stone_cost)
	_pay("wood", 1)
	var pit := Node3D.new()
	pit.set_script(FirePit)
	_world().add_child(pit)
	pit.global_position = at
	pit.build()
	pit.fuel = pit.seconds_per_wood()   # erste Füllung: 1 Holz
	pit._update_visuals()
	get_tree().call_group("hud", "toast", "Feuerstelle gebaut – Bewohner bringen Holz, wenn sie ausgeht")


## Hierhin kommen die gebauten Lichter (gespeichert werden sie über save_game.gd).
func _world() -> Node:
	return get_tree().get_first_node_in_group("world")
