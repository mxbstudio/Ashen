## Skill-Combo (24.12., Max; Vorbild League of Legends, Entwurf „Ashen: Skill-Combos“): Zwei passende Skills nebeneinander
## in der Leiste (SkillData.COMBOS) → der zweite Schlag wird zur Combo. Ohne Knopf, ohne Dash, ohne Zeitlupe.
## 1 Schlag 1 bleibt liegen (dieser Knoten entsteht, skill_bar.combo), 2 Stille beim Ausholen von Schlag 2 (Rand dunkel, Bild
## rückt heran, drei Töne; folgt dem Fortschritt der Leiste), 3 strike(): Einschlag. Räumt sich selbst ab.
class_name Combo
extends Node3D

const NOTES := [0.12, 0.42, 0.72]    # Anteil des Ausholens, bei dem die drei Töne steigen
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
var _swords := {}                    # Judgement: Gegner → [Netz, Material], hängen über den Köpfen
var _beads := []                     # Ember Rosary: Glutperlen um den Helden, in der Reihenfolge des Kreises
var _healed := 0                     # Harvest Moon, Cauterize: so oft hat ein Treffer schon geheilt


static func begin(k: String, player: Node3D) -> Combo:
	var c := Combo.new()
	c.key = k
	c.hero = player
	c._left = Config.combo_hold
	player.get_parent().add_child(c)
	return c


func id() -> String:
	return SkillData.COMBOS[key]["to"]


func minor() -> bool:
	return SkillData.COMBOS[key].has("minor")


## So weit (m) muss der nächste Gegner höchstens weg sein.
func reach() -> float:
	var c: Dictionary = SkillData.COMBOS[key]
	return Config.form_far_range if c["shape"] == "group" else c["reach"] * Hex.height() + 0.5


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
		"wheel", "harvest":
			_hang()
			for b in _blades:
				b[1].set_shader_parameter("pale", 1.0 if key == "harvest" else 0.0)
		"silent": _hold(1.5)
		"rosary": _thread_beads()


## Getroffene Waben (wie combat.form_area): h0 = Wabe des Helden, dir = Richtung.
func area(h0: Vector3, dir: Vector3) -> Dictionary:
	var c: Dictionary = SkillData.COMBOS[key]
	var tiers: Array = c["tiers"]
	if c["shape"] == "marks":
		var cells := []
		for e in _swords:
			var at := Hex.center(e.global_position)
			if not cells.any(func(p: Vector3) -> bool: return p.distance_to(at) < 0.1):
				cells.append(at)
		return {"cells": cells, "tiers": cells.map(func(_p: Vector3) -> int: return tiers[0]), "center": h0, "dir": dir, "rings": 0}
	var group: bool = c["shape"] == "group"
	var pat := []
	var n: int = c["reach"]
	for q in range(-n, n + 1):
		for r in range(-n, n + 1):
			var steps := (absi(q) + absi(r) + absi(q + r)) / 2
			var ahead := -r - q * 0.5
			if steps > n or (steps == 0 and not group):
				continue
			match c["shape"]:
				"group": pat.append([q, r, tiers[steps]])
				"ring": pat.append([q, r, tiers[steps - 1]])
				"fan":
					if ahead >= steps * 0.5 - 0.01:
						pat.append([q, r, tiers[steps - 1]])
				"lane":
					if absi(q) <= 1 and ahead > 0.4:
						pat.append([q, r, tiers[absi(q)]])
	var mid = hero.combat._far_center(id()) if group else null
	return hero.combat.place(pat, mid if mid != null else h0, dir)


func _process(delta: float) -> void:
	_t += delta
	var bar: Node = hero.skill_bar
	var casting: bool = not _struck and bar.combo == self and bar.slots[bar.index] == id() and bar.progress > 0.0 and not bar.waiting
	var f: float = bar.fraction() if casting else 0.0
	if casting:
		_left = Config.combo_hold
		while _note < (2 if minor() else NOTES.size()) and f >= NOTES[_note]:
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
	_rim.set_shader_parameter("dark", _hush * (0.4 if minor() else 0.8))
	var vp := get_viewport().get_visible_rect().size
	_rim.set_shader_parameter("aspect", vp / minf(vp.x, vp.y))
	_rim.set_shader_parameter("mid", get_viewport().get_camera_3d().unproject_position(hero.global_position) / vp)
	if hero.camera_rig:
		hero.camera_rig.lean = _zoom * (0.4 if minor() else 1.0)
	for b in _blades:
		b[1].set_shader_parameter("clock", _t)
	if not _blades.is_empty() and not _struck:   # die Sichel schwebt vor dem Helden mit
		var mi: MeshInstance3D = _blades[0][0]
		if key == "crescent":
			var way: Vector3 = hero.combat.form_area(id())["dir"] if casting else hero.facing
			mi.rotation.y = lerp_angle(mi.rotation.y, atan2(way.x, way.z), 1.0 - exp(-9.0 * delta))
		else:   # kreist um ihn, immer schneller
			mi.rotation.y += delta * (1.5 + (11.0 if key == "wheel" else 5.0) * f * f)
		var at: Vector3 = hero.global_position + mi.global_basis.z.normalized() * HANG + Vector3(0, 0.75 + 0.1 * sin(_t * 4.0), 0)
		mi.global_position = mi.global_position.lerp(at, 1.0 - exp(-(14.0 if key == "crescent" else 60.0) * delta))
		_blades[0][1].set_shader_parameter("born", clampf(_t / 0.22, 0.0, 1.0))
		_blades[0][1].set_shader_parameter("hot", f * 0.55)
	if not _struck:
		for i in _beads.size():
			_beads[i].position = hero.global_position + _bead_at(i) + Vector3(0, 0.7 + 0.12 * sin(_t * 3.0 + i), 0)
			_beads[i].scale = Vector3.ONE * clampf(f * 1.25 * _beads.size() - i, 0.0, 1.0)
		_aim(casting)
		for e in _swords:
			_swords[e][0].global_position = e.global_position + Vector3(0, SWORD_UP - 0.4 * _hush, 0)
			_swords[e][1].set_shader_parameter("k", _hush)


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
	for n: Node3D in _beads + _swords.values().map(func(s: Array) -> Node3D: return s[0]):
		tw.tween_property(n, "scale", Vector3.ONE * 0.01, 0.3)
	tw.chain().tween_callback(queue_free)


## Der Einschlag. deal(Gegner, Schadensfarbe 1–4) teilt den Schaden aus.
func strike(deal: Callable) -> void:
	_aim(true)
	_struck = true   # die Leiste gibt die Combo erst danach frei: form_area liefert noch ihre Waben
	var a: Dictionary = hero.combat.form_area(id())
	if SkillData.COMBOS[key]["shape"] in ["lane", "fan"]:
		hero.facing = a["dir"]
	match key:
		"crescent": await _crescent(a, deal)
		"silent": await _silent(a, deal)
		"pyre": await _pyre(a, deal)
		"wheel", "harvest": await _spin(a, deal)
		"judgement": await _judgement(a, deal)
		"rosary": await _rosary(a, deal)
		"firestorm", "flare": await _sky(a, deal)
		"gravetoll": await _gravetoll(a, deal)
		_: await _small(a, deal)
	await _wait(1.0)
	queue_free()


## Was die Combo mit einem Getroffenen macht. true: ersetzt die Wirkung des Skills (combat._form_effect).
func touch(e: Node3D) -> bool:
	var away: Vector3 = e.global_position - hero.global_position
	away.y = 0.0
	away = away.normalized() * (0.3 if e.is_in_group("boss") else 1.0)
	match key:
		"harvest": _drink(e, 1.5, 6)
		"cauterize":
			if e.is_burning():
				_drink(e, 2.5, 4)
		"gravetoll":
			e.stagger(2.5)
			return true
		"bastion", "parting":
			e.stagger(0.6)
			e.knockback(away * Config.bell_knockback * (1.1 if key == "bastion" else 0.8))
			return true
		"dread": e.frighten(Config.scream_fear)
		"beacon", "flare": e.mark(Config.mark_time)
		"thorns":
			e.root(1.8)
			return true
	return false


## Ein Getroffener heilt den Helden, höchstens `most` je Combo.
func _drink(e: Node3D, amount: float, most: int) -> void:
	if _healed < most:
		_healed += 1
		hero.combat._heal(amount * hero.vital())
		EmberStream.release(hero, e.global_position + Vector3(0, 0.7, 0), 0)


## Wucht: Bild wirft zurück, Rand reißt auf, Glocke und Name.
func _boom(trauma: float) -> void:
	_zoom = -0.6
	_hush = 0.55
	if minor():
		trauma *= 0.5
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "_zoom", 0.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_hush", 0.0, 0.9)
	tw.tween_method(func(v: float) -> void: _rim.set_shader_parameter("flash", v), 0.35 if minor() else 1.0, 0.0, 0.32)
	get_tree().call_group("camera", "impact", trauma)
	get_tree().call_group("hud", "combo_shown", SkillData.COMBOS[key]["name"], minor())
	Sfx.play("slam", -4.0 if minor() else 4.0, 0.0)
	Sfx.play("toll", -7.0 if minor() else 0.0, 0.0, 0.0, 1.5 if minor() else 1.0)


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
	for e in hits:
		RuneFx.cut(self, e, CUT_HOLD - 0.29)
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


# --- Butcher's Wheel (Chain Hook → Reaping Strike), Harvest Moon (Void Scream → Scythe) -------------------------

## Die Klinge reißt einmal (Harvest Moon) oder zweimal um den Helden; der erste Umlauf trifft.
func _spin(a: Dictionary, deal: Callable) -> void:
	var wheel := key == "wheel"
	var clock := HexField.clock("ring", a, true)
	clock["sweep"] = 0.28 if wheel else 0.5
	var turns := 2.0 if wheel else 1.0
	_boom(0.7 if wheel else 0.9)
	Sfx.play("swing", 4.0, 0.0, 0.0, 1.1 if wheel else 0.7)
	hero.get_node("CastRing").strike(id(), a, clock)
	AshFx.plumes(get_parent(), a["cells"], a["tiers"], clock, 0.0 if wheel else 1.0)
	for i in range(0, a["cells"].size(), 6):
		Lights.cold_flash(a["cells"][i], 3.0, AshFx.EMBER if wheel else AshFx.BONE, 0.7)
	if wheel:
		_pull(a, 6)
	var start := atan2(a["dir"].x, a["dir"].z) - PI
	var big: float = (a["rings"] + 0.5) * Hex.height() / 2.5
	for b in _blades:
		b[0].visible = true
		b[1].set_shader_parameter("born", 1.0)
	var fly := func(t: float) -> void:
		for i in _blades.size():
			var k := maxf((t - i * 0.022) / clock["sweep"], 0.0)
			var mi: MeshInstance3D = _blades[i][0]
			var s := lerpf(1.0, big, smoothstep(0.0, 0.35, k))
			mi.rotation.y = start + TAU * minf(k, turns)
			mi.scale = Vector3(s, 1, s)
			mi.global_position = hero.global_position + Vector3(sin(mi.rotation.y), 0, cos(mi.rotation.y)) * HANG * s + Vector3(0, 0.7 - 0.002 * i, 0)
			_blades[i][1].set_shader_parameter("hot", 1.0 - 0.2 * i)
			_blades[i][1].set_shader_parameter("eat", clampf(0.13 * i + smoothstep(turns * 0.85, turns + 0.5, k), 0.0, 1.0))
	await _sweep(a, clock, deal, fly)
	var tw := create_tween()
	tw.tween_method(fly, clock["sweep"], clock["sweep"] * (turns + 0.6), clock["sweep"] * (turns - 0.4))
	tw.tween_callback(func() -> void:
		for b in _blades:
			b[0].visible = false)


## Ketten schießen zu bis zu `n` Gegnern in den Waben und reißen sie zum Helden.
func _pull(a: Dictionary, n: int) -> void:
	var hits: Array = hero.combat._in_cells(a["cells"], a["tiers"], true).keys()
	for i in hits.size():
		var e: Node3D = hits[i]
		if i < Config.eco(n, n / 2):
			AshFx.chain(get_parent(), hero, e, e.global_position)
		var to: Vector3 = hero.global_position - e.global_position
		to.y = 0.0
		e.stagger(0.5)
		e.knockback(to.normalized() * sqrt(50.0 * maxf(to.length() - 1.6, 0.0)) * (0.3 if e.is_in_group("boss") else 1.0))


# --- Judgement: Binding Light → Light Arrow -------------------------------------------------------------------

const SWORD_UP := 3.4                # m über dem Gegner
const FALL := 0.16                   # s


## Über bis zu acht Gegnern hängen Klingen aus Licht; fällt einer vorher, rückt der nächste nach.
func _aim(more: bool) -> void:
	for e in _swords.keys():
		if not is_instance_valid(e) or not e.is_alive():
			_swords[e][0].queue_free()
			_swords.erase(e)
	if key != "judgement" or not more or _swords.size() >= 8:
		return
	for e in hero.combat.nearest_enemies(reach(), 8):
		if _swords.has(e) or _swords.size() >= 8:
			continue
		var m := AshFx.material(preload("res://shaders/combo_schnitt.gdshader"), 5)
		var q := QuadMesh.new()
		q.size = Vector2(2.6, 0.5)
		var mi := AshFx.node(self, q, m)
		mi.global_basis = get_viewport().get_camera_3d().global_basis * Basis(Vector3.BACK, -PI / 2.0)
		_swords[e] = [mi, m]


func _judgement(a: Dictionary, deal: Callable) -> void:
	var clock := HexField.clock("chain", a)
	clock["step"] = 0.0
	clock["hit"] = FALL
	hero.get_node("CastRing").strike(id(), a, clock)
	Sfx.play("shoot", 3.0, 0.0, 0.0, 0.8)
	var tw := create_tween().set_parallel()
	for e in _swords:
		var mi: MeshInstance3D = _swords[e][0]
		var m: ShaderMaterial = _swords[e][1]
		m.set_shader_parameter("k", 1.0)
		tw.tween_property(mi, "global_position", e.global_position + Vector3(0, 1.0, 0), FALL).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_method(func(v: float) -> void: m.set_shader_parameter("open", v), 0.0, 1.0, 0.4).set_delay(FALL)
	await _wait(FALL)
	_boom(0.9)
	AshFx.thorns(get_parent(), a["cells"], a["tiers"], clock.merged({"hit": 0.0}, true), 1.0)
	for c: Vector3 in a["cells"]:
		AshFx.wave(get_parent(), c, 1.6, 1.0, 0.18, 0.0, 0.7)
		Lights.cold_flash(c, 3.0, AshFx.BONE, 0.9)
	for e in _swords.keys():   # wer unter einer Klinge steht, wird getroffen, auch hinter einem Baum
		if is_instance_valid(e) and e.is_alive():
			deal.call(e, a["tiers"][0])


# --- Ember Rosary: Ember Seeds → Bell Toll --------------------------------------------------------------------

func _thread_beads() -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.13
	ball.height = 0.26
	ball.radial_segments = 10
	ball.rings = 5
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.52, 0.18)
	m.render_priority = AshFx.OVER_DARK + 2
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 12:
		var mi := MeshInstance3D.new()
		mi.mesh = ball
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.scale = Vector3.ZERO
		add_child(mi)
		_beads.append(mi)


## Perle i: im Kreis um den Helden, in der Richtung, in der auch die Front läuft (−PI … PI).
func _bead_at(i: int) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0) * Hex.height() * 1.6


## Perle für Perle zerspringt einmal rundum.
func _rosary(a: Dictionary, deal: Callable) -> void:
	var clock := HexField.clock("ring", a, true)
	clock["dir"] = Vector3.BACK   # die Front beginnt bei der ersten Perle
	clock["sweep"] = 0.75
	hero.get_node("CastRing").strike(id(), a, clock)
	AshFx.plumes(get_parent(), a["cells"], a["tiers"], clock, 0.0)
	_boom(0.6)
	var next := [0]
	await _sweep(a, clock, deal, func(t: float) -> void:
		while next[0] < 12 and t >= clock["sweep"] * next[0] / 12.0:
			var b: MeshInstance3D = _beads[next[0]]
			b.visible = false
			AshFx.wave(get_parent(), b.global_position, 1.9, 0.0, 0.16, 0.0, 0.9)
			Lights.cold_flash(b.global_position, 3.0, AshFx.EMBER, 0.6)
			Sfx.play_at("blast", b.global_position, -8.0, 0.15)
			next[0] += 1)
	_beads.map(func(b: MeshInstance3D) -> void: b.visible = false)
	get_tree().call_group("camera", "impact", 0.6)


# --- Firestorm (Ash Storm → Ember Hurl), Falling Star (Light Arrow → Ember Hurl) --------------------------------

## Glut stürzt vom Himmel auf die dichteste Gruppe; der Feuersturm schlägt noch zweimal nach.
func _sky(a: Dictionary, deal: Callable) -> void:
	var clock := HexField.clock("far", a)
	hero.get_node("CastRing").strike(id(), a, clock)
	for n in 1 if minor() else 3:
		AshFx.meteors(get_parent(), a["cells"], clock.merged({"hit": clock["hit"] + 0.22 * n}, true), 0.0)
	AshFx.plumes(get_parent(), a["cells"], a["tiers"], clock, 0.0)
	AshFx.slam(get_parent(), a["cells"], clock, 0.0)
	AshFx.wave(get_parent(), a["center"], clock["hi"], 0.0, 0.3, clock["hit"], 1.4)
	get_tree().create_timer(clock["hit"], false).timeout.connect(func() -> void:
		_boom(1.0)
		Sfx.play_at("blast", a["center"], 4.0)
		Lights.cold_flash(a["center"], 6.0, AshFx.EMBER, 1.2))
	await _sweep(a, clock, deal)


# --- Kleine Combos ----------------------------------------------------------------------------------------------

## Grave Toll: alle Ketten auf einmal, dann ein dumpfer Schlag in die Mitte.
func _gravetoll(a: Dictionary, deal: Callable) -> void:
	var clock := HexField.clock("ring", a)
	clock["hit"] = 0.36
	hero.get_node("CastRing").strike(id(), a, clock)
	_pull(a, 8)
	Sfx.play("swing", 0.0, 0.0, 0.0, 0.7)
	get_tree().create_timer(clock["hit"], false).timeout.connect(_boom.bind(0.9))
	AshFx.slam(get_parent(), a["cells"].filter(func(c: Vector3) -> bool: return c.distance_to(a["center"]) < Hex.height() * 1.2), clock, 0.0)
	await _sweep(a, clock, deal)


## Alle übrigen: ein Bild aus den Asche-Effekten, dazu die Wirkung auf Held und Verbündete.
func _small(a: Dictionary, deal: Callable) -> void:
	var fan: bool = SkillData.COMBOS[key]["shape"] == "fan"
	var pale := 1.0 if key in ["bastion", "mercy", "beacon", "parting"] else 0.0
	var clock := HexField.clock("cone" if fan else ("line" if key == "beacon" else "ring"), a)
	clock["sweep"] = 0.3
	clock["pale"] = pale
	var o: Vector3 = hero.global_position
	hero.get_node("CastRing").strike(id(), a, clock)
	_boom(0.7)
	for i in range(0, a["cells"].size(), 6):
		Lights.cold_flash(a["cells"][i], 3.0, AshFx.BONE if pale > 0.0 else AshFx.EMBER, 0.7)
	if fan:
		AshFx.slash(get_parent(), a["cells"], clock)
	if key != "thorns" and key != "dread":
		AshFx.plumes(get_parent(), a["cells"], a["tiers"], clock, pale)
	match key:
		"bastion":
			for f in hero.combat.allies(Config.ward_radius, true):
				f.ally_shield(Config.ward_amount * 0.6 * (hero.vital() if f == hero else 1.0), Config.ward_time, 0.0)
				AshDome.on(f, Config.ward_time)
			AshFx.wave(get_parent(), o, clock["hi"], pale, 0.3, 0.0, 1.6)
		"mercy":
			hero.combat._heal(6.0 * hero.vital())
			for f in hero.combat.allies(Config.lay_radius, false):
				f.ally_heal(Config.lay_heal * 0.6)
				Lights.cold_flash(f.global_position, 2.5, AshFx.BONE, 1.0)
			AshFx.wave(get_parent(), o, clock["hi"], pale, 0.6, 0.0, 0.8)
		"dread":
			Sfx.play("omen", 0.0, 0.1)
			for n in 3:
				AshFx.wave(get_parent(), o, clock["hi"], 0.0, 0.4, 0.13 * n, 1.5 - 0.4 * n)
		"beacon":
			hero.combat._lantern(12.0)
			AshFx.beam(get_parent(), o, o + a["dir"] * clock["hi"], pale, true, 1.3)
		"parting": hero.haste_run(3.0)
		"thorns": AshFx.thorns(get_parent(), a["cells"], a["tiers"], clock, 0.0)
	await _sweep(a, clock, deal)


func _exit_tree() -> void:
	if is_instance_valid(hero) and hero.camera_rig:
		hero.camera_rig.lean = 0.0
