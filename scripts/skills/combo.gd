## Skill-Combo (24.12., Max; Vorbild League of Legends, Entwurf „Ashen: Skill-Combos“): Zwei passende Skills nebeneinander
## in der Leiste (SkillData.COMBOS) → der zweite Schlag wird zur Combo. Ohne Knopf, ohne Dash, ohne Zeitlupe.
## 1 Schlag 1 bleibt liegen (dieser Knoten entsteht, skill_bar.combo), 2 Stille beim Ausholen von Schlag 2 (Rand dunkel, Bild
## rückt heran, drei Töne; folgt dem Fortschritt der Leiste), 3 strike(): Einschlag. Räumt sich selbst ab.
class_name Combo
extends Node3D

const NOTES := [0.12, 0.42, 0.72]    # Anteil des Ausholens, bei dem die drei Töne steigen
const REACH := {"crescent": 6, "silent": 2, "pyre": 3}   # Waben
const PITCH := [1.0, 1.189, 1.498]   # d, f, a
const CUT_HOLD := 0.62               # s zwischen dem Schnitt und dem Fallen (Silent Cut)
const HANG := 1.7                    # m vor dem Helden schwebt die Sichel (Ash Crescent)

var key := ""
var hero: Node3D
var _left := 0.0                     # s, bis das Liegengebliebene verfällt
var _hush := 0.0                     # 0 … 1 Stille
var _zoom := 0.0                     # Bild: 1 herangerückt, < 0 zurückgeworfen
var _note := 0
var _struck := false
var _rim: ShaderMaterial
var _blades := []                    # Ash Crescent: [Netz, Material], vorn die Sichel, dahinter ihre Nachbilder
var _t := 0.0
var _suck := 0.0


static func begin(k: String, player: Node3D) -> Combo:
	var c := Combo.new()
	c.key = k
	c.hero = player
	c._left = Config.combo_hold
	player.get_parent().add_child(c)
	return c


func id() -> String:
	return SkillData.COMBOS[key]["to"]


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0   # unter dem HUD
	add_child(layer)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rim = ShaderMaterial.new()
	_rim.shader = preload("res://shaders/combo_stille.gdshader")
	r.material = _rim
	layer.add_child(r)
	match key:
		"crescent": _hang()
		"silent": _hold(1.5)


## Getroffene Waben (wie combat.form_area): h0 = Wabe des Helden, dir = Richtung.
func area(h0: Vector3, dir: Vector3) -> Dictionary:
	var pat := []
	var n: int = REACH[key]
	for q in range(-n, n + 1):
		for r in range(-n, n + 1):
			var steps := (absi(q) + absi(r) + absi(q + r)) / 2
			if steps == 0 or steps > n:
				continue
			if key != "crescent":
				pat.append([q, r, 3 if key == "silent" or steps == 1 else 2])
			elif absi(q) <= 1 and -r - q * 0.5 > 0.4:   # Bahn, drei Waben breit
				pat.append([q, r, 3 if q == 0 else 2])
	return hero.combat.place(pat, h0, dir)


func _process(delta: float) -> void:
	_t += delta
	var bar: Node = hero.skill_bar
	var casting: bool = not _struck and bar.combo == self and bar.slots[bar.index] == id() and bar.progress > 0.0 and not bar.waiting
	var f: float = bar.fraction() if casting else 0.0
	if casting:
		_left = Config.combo_hold
		while _note < NOTES.size() and f >= NOTES[_note]:
			Sfx.play("chime", 0.0, 0.0, 0.0, PITCH[_note])
			_note += 1
		if key == "silent":
			_hold(0.3)
		elif key == "pyre" and f < 0.6:   # die Flammen der Brennenden strömen in den Stab
			_suck -= delta
			if _suck <= 0.0:
				_suck = 0.16
				for e in hero.combat.nearest_enemies(Hex.height() * 4.0, 8):
					if e.is_burning():
						EmberStream.release(hero, e.global_position + Vector3(0, 0.7, 0), 0)
	elif not _struck:   # Dash oder Pause: der Glutfaden bleibt geladen, die Stille beginnt neu
		_note = 0
		_left -= delta
		if _left <= 0.0 or not hero.is_alive():
			lapse()
	if not _struck:
		_hush = move_toward(_hush, minf(f * 1.25, 1.0), delta * 3.0)
		_zoom = smoothstep(0.0, 1.0, _hush)
	_rim.set_shader_parameter("dark", _hush * 0.8)
	var vp := get_viewport().get_visible_rect().size
	_rim.set_shader_parameter("aspect", vp / minf(vp.x, vp.y))
	_rim.set_shader_parameter("mid", get_viewport().get_camera_3d().unproject_position(hero.global_position) / vp)
	if hero.camera_rig:
		hero.camera_rig.lean = _zoom
	for b in _blades:
		b[1].set_shader_parameter("clock", _t)
	if not _blades.is_empty() and not _struck:   # die Sichel schwebt vor dem Helden mit
		var mi: MeshInstance3D = _blades[0][0]
		var way: Vector3 = hero.combat.form_area(id())["dir"] if casting else hero.facing
		mi.rotation.y = lerp_angle(mi.rotation.y, atan2(way.x, way.z), 1.0 - exp(-9.0 * delta))
		var at: Vector3 = hero.global_position + mi.global_basis.z.normalized() * HANG + Vector3(0, 0.75 + 0.1 * sin(_t * 4.0), 0)
		mi.global_position = mi.global_position.lerp(at, 1.0 - exp(-14.0 * delta))
		_blades[0][1].set_shader_parameter("born", clampf(_t / 0.22, 0.0, 1.0))
		_blades[0][1].set_shader_parameter("hot", f * 0.55)


## Ohne zweiten Schlag verfallen: weich ausblenden.
func lapse() -> void:
	if _struck:
		return
	_struck = true
	if hero.skill_bar.combo == self:
		hero.skill_bar.combo = null
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "_hush", 0.0, 0.3)
	tw.tween_property(self, "_zoom", 0.0, 0.3)
	for b in _blades:
		tw.tween_method(func(v: float) -> void: b[1].set_shader_parameter("eat", v), 0.0, 1.0, 0.3)
	tw.chain().tween_callback(queue_free)


## Der Einschlag. deal(Gegner, Schadensfarbe 1–4) teilt den Schaden aus.
func strike(deal: Callable) -> void:
	_struck = true   # die Leiste gibt die Combo erst danach frei: form_area liefert noch ihre Waben
	var a: Dictionary = hero.combat.form_area(id())
	hero.facing = a["dir"]
	match key:
		"crescent": await _crescent(a, deal)
		"silent": await _silent(a, deal)
		"pyre": await _pyre(a, deal)
	await _wait(1.0)
	queue_free()


## Wucht: Bild wirft zurück, Rand reißt auf, Glocke und Name.
func _boom(trauma: float) -> void:
	_zoom = -0.6
	_hush = 0.55
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "_zoom", 0.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_hush", 0.0, 0.9)
	tw.tween_method(func(v: float) -> void: _rim.set_shader_parameter("flash", v), 1.0, 0.0, 0.32)
	get_tree().call_group("camera", "impact", trauma)
	get_tree().call_group("hud", "combo_shown", SkillData.COMBOS[key]["name"])
	Sfx.play("slam", 4.0, 0.0)
	Sfx.play("toll", 0.0, 0.0)


func _wait(t: float) -> void:
	await get_tree().create_timer(t, false).timeout


## Teilt aus, sobald die Front (clock) bei einem Gegner in den Waben ankommt; tick(s) läuft jedes Bild mit.
func _sweep(a: Dictionary, clock: Dictionary, deal: Callable, tick := Callable()) -> void:
	var hits: Dictionary = hero.combat._in_cells(a["cells"], a["tiers"], true)
	var t := 0.0
	while t < clock["hit"] + clock["sweep"]:
		await get_tree().process_frame
		t += get_process_delta_time()
		if tick.is_valid():
			tick.call(t)
		for e in hits.keys():
			if not is_instance_valid(e):
				hits.erase(e)
			elif t >= HexField.arrive(clock, e.global_position):
				deal.call(e, hits[e])
				hits.erase(e)


# --- Ash Crescent: Reaping Strike → Light Arrow ---------------------------------------------------------------

## Die Aschesichel des Hiebs bleibt in der Luft stehen; dahinter warten unsichtbar ihre Nachbilder.
func _hang() -> void:
	var mesh := AshFx._grid(48, 2, func(u: float, v: float) -> Vector3:
		return Vector3.BACK.rotated(Vector3.UP, lerpf(-1.25, 1.25, u)) * lerpf(1.5, 2.5, v) - Vector3.BACK * HANG + Vector3(0, 0.15 * v, 0))
	for i in Config.eco(5, 3):
		var m := AshFx.material(preload("res://shaders/combo_sichel.gdshader"), 2 - i)
		var mi := AshFx.node(self, mesh, m)
		mi.visible = i == 0
		mi.rotation.y = atan2(hero.facing.x, hero.facing.z)
		mi.global_position = hero.global_position + hero.facing * HANG + Vector3(0, 0.75, 0)
		_blades.append([mi, m])


## Der Pfeil trifft sie von hinten: sie reißt sich los und mäht die Bahn nieder.
func _crescent(a: Dictionary, deal: Callable) -> void:
	var dir: Vector3 = a["dir"]
	var from: Vector3 = hero.global_position
	var clock := HexField.clock("line", a)
	clock["sweep"] = 0.5
	_boom(0.75)
	Sfx.play("shoot", 2.0)
	hero.get_node("CastRing").strike(id(), a, clock)
	AshFx.plumes(get_parent(), a["cells"], a["tiers"], clock, 0.0)
	AshFx.beam(get_parent(), from, from + dir * clock["hi"], 1.0, false, 0.5)
	for i in range(0, a["cells"].size(), 3):
		Lights.cold_flash(a["cells"][i], 3.0, AshFx.EMBER, 0.7)
	for b in _blades:
		b[0].visible = true
		b[0].rotation.y = atan2(dir.x, dir.z)
		b[1].set_shader_parameter("born", 1.0)
	var fly := func(t: float) -> void:
		for i in _blades.size():
			var k := maxf((t - i * 0.03) / clock["sweep"], 0.0)
			_blades[i][0].global_position = from + dir * (HANG + k * (clock["hi"] - HANG - 0.8)) + Vector3(0, 0.6 - 0.002 * i, 0)
			_blades[i][0].scale = Vector3.ONE * lerpf(1.0, 1.35, minf(k, 1.0))
			_blades[i][1].set_shader_parameter("hot", 1.0 - 0.22 * i)
			_blades[i][1].set_shader_parameter("eat", clampf(0.13 * i + smoothstep(0.85, 1.6, k), 0.0, 1.0))
	await _sweep(a, clock, deal, fly)
	var tw := create_tween()
	tw.tween_method(fly, clock["sweep"], clock["sweep"] * 1.7, 0.35)
	tw.tween_callback(func() -> void:
		for b in _blades:
			b[0].visible = false)


# --- Silent Cut: Bell Toll → Reaping Strike -------------------------------------------------------------------

## Wer in den Waben steht, bleibt erschüttert auf der Stelle.
func _hold(t: float) -> void:
	for e in hero.combat.enemies():
		if hero.combat._flat_dist(e.global_position, hero.global_position) <= Hex.height() * 2.5 + e.hit_radius:
			e.stagger(t)
			e.root(t)


## Ein hauchdünner Schnitt durch alle, Stille, dann fallen sie auf einmal.
func _silent(a: Dictionary, deal: Callable) -> void:
	var o := HexField.ground(Vector2(hero.global_position.x, hero.global_position.z))
	var hits: Dictionary = hero.combat._in_cells(a["cells"], a["tiers"], true)
	var clock := HexField.clock("ring", a)
	clock["hit"] = CUT_HOLD
	hero.get_node("CastRing").strike(id(), a, clock)
	Sfx.play("swing", 2.0, 0.0, 0.0, 1.35)
	_hold(CUT_HOLD + 0.2)
	var ring := AshFx.material(preload("res://shaders/combo_sichel.gdshader"), 3)
	ring.set_shader_parameter("born", 2.0)
	ring.set_shader_parameter("full", 1.0)
	ring.set_shader_parameter("hot", 1.0)
	ring.set_shader_parameter("pale", 1.0)
	var mi := AshFx.node(self, AshFx._grid(64, 2, func(u: float, v: float) -> Vector3:
		return Vector3.FORWARD.rotated(Vector3.UP, u * TAU) * lerpf(0.9, 1.0, v)), ring)
	mi.global_position = o + Vector3(0, 0.95, 0)
	var tw := create_tween().set_parallel()
	tw.tween_method(func(r: float) -> void: mi.scale = Vector3(r, 1, r), 0.6, clock["hi"], 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_method(func(v: float) -> void: ring.set_shader_parameter("eat", v), 0.0, 1.0, 0.3)
	tw.chain().tween_callback(mi.queue_free)
	var eye := get_viewport().get_camera_3d().global_basis
	for e in hits:
		var m := AshFx.material(preload("res://shaders/combo_schnitt.gdshader"), 5)
		var h: float = e._bar_height()
		var q := QuadMesh.new()
		q.size = Vector2(h * 1.5 + 0.7, 0.34)
		var cut := AshFx.node(self, q, m)
		cut.global_transform = Transform3D(eye * Basis(Vector3.BACK, randf_range(-0.55, 0.55)), e.global_position + Vector3(0, h * 0.5, 0) + eye.z)
		var t := cut.create_tween()
		t.tween_method(func(v: float) -> void: m.set_shader_parameter("k", v), 0.0, 1.0, 0.12).set_delay(0.05 + randf() * 0.12)
		t.tween_interval(maxf(CUT_HOLD - 0.29, 0.0))
		t.tween_method(func(v: float) -> void: m.set_shader_parameter("open", v), 0.0, 1.0, 0.22)
		t.tween_callback(cut.queue_free)
	await _wait(CUT_HOLD)
	_boom(0.9)
	AshFx.wave(get_parent(), o, clock["hi"], 0.0, 0.35, 0.0, 1.2)
	for e in hits:
		if is_instance_valid(e):
			deal.call(e, hits[e])


# --- Pyre Bell: Ember Hurl → Bell Toll ------------------------------------------------------------------------

## Die eingesogenen Flammen brechen als Feuerring heraus.
func _pyre(a: Dictionary, deal: Callable) -> void:
	var o: Vector3 = a["center"]
	var clock := HexField.clock("ring", a)
	clock["sweep"] = 0.5
	_boom(1.0)
	hero.get_node("CastRing").strike(id(), a, clock)
	AshFx.slam(get_parent(), a["cells"].filter(func(c: Vector3) -> bool: return c.distance_to(o) < Hex.height() * 2.2), clock, 0.0)
	AshFx.plumes(get_parent(), a["cells"], a["tiers"], clock, 0.0)
	AshFx.wave(get_parent(), o, clock["hi"], 0.0, 0.5, 0.0, 1.6)
	AshFx.wave(get_parent(), o, clock["hi"] * 0.75, 0.0, 0.5, 0.16, 1.0)
	for i in range(0, a["cells"].size(), 6):
		Lights.cold_flash(a["cells"][i], 3.2, AshFx.EMBER, 0.9)
	await _sweep(a, clock, deal)


func _exit_tree() -> void:
	if is_instance_valid(hero) and hero.camera_rig:
		hero.camera_rig.lean = 0.0
