## Zwei Knöpfe rechts über dem Dash-Knopf, nur draußen sichtbar:
##  - "Kleine Fackel" (1 Holz): steckt eine kurz brennende Fackel vor dem Hüter in den Boden
##  - "Feuerstelle" (5 Stein + 1 Holz): baut eine nachfüllbare Feuerstelle vor dem Hüter
## Bezahlt wird zuerst aus der Trage, der Rest aus dem Lager (das letzte Holz bleibt fürs Feuer).
## Feuerstellen rasten in die kleinen Waben ein (Hex.center, 55. Chat); ihr Umriss davor zeigt eine schwache Vorschau.
extends Control

const SmallTorch := preload("res://scripts/zones/small_torch.gd")
const FirePit := preload("res://scripts/zones/fire_pit.gd")

@export var player: Node3D
@export var fortress: Node3D

var _torch_btn: Button
var _pit_btn: Button
var _drop_btn: Button              # „Abladen“: Trage als Haufen an einem Lagerplatz draußen (Taste G)
var _depot: Node3D = null
var _pit_t := 0.0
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
	for b in [_torch_btn, _pit_btn, _drop_btn]:
		b.add_to_group("touch_blockers")
		b.visible = false
		add_child(b)
	_pit_ghost = MeshInstance3D.new()
	var torus := TorusMesh.new()   # Lichtkreis der neuen Feuerstelle
	torus.outer_radius = Config.firepit_light_radius
	torus.inner_radius = torus.outer_radius - 0.14
	torus.rings = 40
	torus.ring_segments = 3
	_pit_ghost.mesh = torus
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
		_pit_update(delta)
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


## Vorschau der Feuerstelle (alle 0,15 s): in welche Wabe sie käme und ob es dort geht.
func _pit_update(delta: float) -> void:
	_pit_t -= delta
	if _pit_t > 0.0:
		return
	_pit_t = 0.15
	var c: Vector3 = Hex.center(_spot())
	_pit_why = fortress.pit_blocker(c)
	_pit_ghost.global_position = c + Vector3(0, 0.03, 0)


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
	var at: Vector3 = Hex.center(_spot())   # rastet in die Wabe ein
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
