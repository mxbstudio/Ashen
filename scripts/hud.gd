## HUD (Anzeige am Bildschirm). Wächst mit jeder Etappe.
## Oben: Rohstoff-Leiste (mit Bewohnern) und Statuszeile; rechts darunter Trage, Vorrat. Unten: Skill-Leiste mit Erfahrungsleiste darüber (über den Touch-Knöpfen).
## Roter Bildschirmrand bei Treffern, Todesbildschirm.
extends Control

@export var player: Node3D
@export var fortress: Node3D
@export var siege: Node

var _bell_flash := 0.0

const BAR_W := 230.0
const BAR_H := 26.0
const MARGIN := 16.0
const TOPBAR_H := 38.0     # Rohstoff-Leiste ganz oben (Wunsch Max, elfter Chat)
const TOPBAR_Y := 37.0     # beginnt unter der Build-Nummer/FPS-Zeile und den Knöpfen Klänge/Werte (dreizehnter/56. Chat)
const LINE_SHIFT := 4.0
const TOPBAR_GOODS := ["holz", "bretter", "stein", "nahrung", "getreide", "eisen", "werkzeug", "pfeile", "speere", "boegen"]    # die Zeilen oben links rücken dafür je 4 px zusammen


## Rohstoff-Leiste oben in der Mitte: je Gut sein Symbol (assets/ui/waren) und die Menge im Lager (19.12., Max: Symbole
## statt Kürzel). Nur die wichtigsten Rohstoffe (TOPBAR_GOODS, ab ihrer Ausbaustufe), Essbares zusammen als „Nahrung“
## (Brot). Ist die Leiste zu breit (Handy), wird sie bis 70 % kleiner, erst dann zweizeilig. Alles andere: Lager-Menü.
func _draw_resource_bar(font: Font) -> float:
	if fortress == null:
		return TOPBAR_Y + UiStyle.safe_top(get_viewport())
	var items := []   # [Symbol, Farbton, Zahl]
	# Bewohner (dreizehnter Chat): Anzahl / Platz, das Symbol in der Farbe der Stimmung
	var shown_res: int = fortress.residents.size()
	if player.madness.lie_amount() > 0.0:
		shown_res = maxi(0, shown_res + (1 if sin(_t * 2.3) > 0.0 else -2))   # der Wahn lügt
	var mood_col: Color = ResidentData.mood_color(fortress.average_mood()) if fortress.residents.size() > 0 else Color(0.7, 0.7, 0.7)
	items.append([_icon("mensch"), mood_col, "%d/%d" % [shown_res, fortress.residents_cap()]])
	for id in TOPBAR_GOODS:
		var n: int = int(fortress.food) if id == "nahrung" else int(fortress.amount(id))
		if id != "nahrung" and n < 1 and not fortress.good_known(id):
			continue   # gab es noch nie
		items.append([_icon("brot" if id == "nahrung" else id), Color.WHITE, str(n)])
	var col := UiStyle.column(size)
	var max_w := col.size.x - 196.0   # 56. Chat (Max, Handy): rechts bleibt Platz für „Speichern“ unter „Werte“
	var total := 0.0
	for it in items:
		total += _res_w(font, it[2], 1.0)
	var k := clampf(max_w / total, 0.7, 1.0)
	var box := 26.0 * k
	var fs := int(round(19 * k))
	var widths := []
	for it in items:
		widths.append(_res_w(font, it[2], k))
	var rows := [[]]
	var row_w := [0.0]
	for i in items.size():
		if row_w[-1] + widths[i] > max_w and not rows[-1].is_empty():
			rows.append([])
			row_w.append(0.0)
		rows[-1].append(i)
		row_w[-1] += widths[i]
	var y := TOPBAR_Y + UiStyle.safe_top(get_viewport())
	for r in rows.size():
		var x: float = (size.x - row_w[r]) / 2.0
		draw_style_box(UiStyle.box(Color(0, 0, 0, 0.45)), Rect2(x - 10.0, y - 6.0, row_w[r] + 12.0, box + 12.0))
		for i in rows[r]:
			var it: Array = items[i]
			if it[0]:
				draw_texture_rect(it[0], Rect2(x, y, box, box), false, it[1])
			draw_string(font, Vector2(x + box + 3.0, y + box * 0.5 + fs * 0.36), it[2], HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
					Color(0.95, 0.92, 0.85, 0.95))
			x += widths[i]
		y += box + 6.0
	return y


var _icons := {}
func _icon(id: String) -> Texture2D:
	if not _icons.has(id):
		var path: String = "res://assets/ui/waren/%s.svg" % id
		_icons[id] = load(path) if ResourceLoader.exists(path) else null
	return _icons[id]


## Breite eines Eintrags der Rohstoff-Leiste bei Größe k
func _res_w(font: Font, text: String, k: float) -> float:
	return 26.0 * k + 3.0 + font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(19 * k))).x + 12.0 * k


## 19.12. (Max: „Essen pro Tag“): Bilanz aus dem Dorfgedächtnis, „ +12/-30 per day“ – rot, wenn mehr hinausgeht.
## [] solange das Gedächtnis noch zu wenig weiß.
func _flow(id: String) -> Array:
	var l: RefCounted = fortress.ledger
	if not l.ready():
		return []
	var i: float = l.per_day_in(id)
	var o: float = l.per_day_out(id)
	return [" +%d/-%d per day" % [roundi(i), roundi(o)], Color(1, 0.4, 0.3) if i < o else Color(0.75, 0.9, 0.7, 0.85)]


## Statuszeile unter der Rohstoff-Leiste (ersetzt die alte Anzeige oben links, dreizehnter Chat):
## Tag, Phase und Restzeit mit Sonne/Mond · Feuer · Essen (rot blinkend, wenn knapp) · Stufe.
## Darunter klein nur, wenn es etwas zu sagen gibt: Fackel angegriffen/aus, nächster Trupp, was für die nächste Stufe fehlt.
func _draw_status(font: Font, y: float) -> float:
	if fortress == null:
		return y
	var blink := 0.5 + 0.5 * sin(_t * 8.0)
	var parts := []   # [Text, Farbe]
	var left := int(fortress.phase_left())
	var pcol: Color = {"work": Color(1, 0.9, 0.6), "free": Color(0.6, 0.9, 1.0), "night": Color(0.7, 0.7, 1.0)}[fortress.phase()]
	parts.append(["Day %d/%d · %s %d:%02d" % [fortress.day, Config.nights_to_win, fortress.phase_name(), left / 60, left % 60], pcol])
	if siege != null and fortress.phase() != "work":   # 19.12. Wind der Nacht (abends schon als Vorschau)
		parts.append(["Wind " + siege.wind_text(), Color(0.8, 0.7, 1.0)])
	var secs := int(fortress.wood_seconds_left())
	var wood_col := Color(1, 0.7, 0.35) if fortress.wood >= 5 else Color(1, 0.25, 0.15).lerp(Color(1, 0.7, 0.35), blink)
	parts.append(["Fire %d:%02d" % [secs / 60, secs % 60], wood_col] + _flow("holz"))
	var per_day: float = fortress.residents.size() * Config.day_length / maxf(Config.food_seconds_per_person, 1.0)
	var food_days: float = fortress.food / per_day if per_day > 0.0 else 99.0
	var low_food: bool = fortress.food < 3 or food_days < 2.0
	var food_col := Color(0.6, 1, 0.85) if not low_food else Color(1, 0.25, 0.15).lerp(Color(0.6, 1, 0.85), blink)
	parts.append(["Food %s" % ("%d days" % int(food_days) if food_days >= 2.0 else ("1 day" if food_days >= 1.0 else "< 1 day")), food_col]
			+ _flow("food"))
	var fs := 18
	var sep := "  ·  "
	var sep_w := 0.0
	var total := 0.0
	for attempt in 3:   # 19.12. (Max, Handy): zu breit → erst „/day“, dann kleinere Schrift (bis 13)
		if attempt == 1:
			for p in parts:
				if p.size() > 2:
					p[2] = p[2].replace(" per day", "/day")
		sep_w = font.get_string_size(sep, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		total = 26.0   # Platz für Sonne/Mond
		for p in parts:
			total += font.get_string_size(p[0] + p[2] if p.size() > 2 else p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		total += sep_w * (parts.size() - 1)
		if total <= size.x - 24.0:
			break
		if attempt == 1:
			fs = maxi(int(fs * (size.x - 24.0) / total), 13)
	var x := (size.x - total) / 2.0
	draw_rect(Rect2(x - 8.0, y - 2.0, total + 16.0, 26.0), Color(0, 0, 0, 0.45))
	# Sonne/Mond vorne
	var icon := Vector2(x + 9.0, y + 11.0)
	var n: float = Lights.night
	var blood: bool = siege != null and (siege.siege_tonight() or siege.active)   # Belagerungsnacht: roter Mond
	if n < 0.5:
		draw_circle(icon, 8.0, Color(1.0, 0.82, 0.45, 1.0 - n))
		if blood:
			draw_circle(icon + Vector2(10, 6), 4.0, Color(0.9, 0.2, 0.15, 0.9))
	else:
		draw_circle(icon, 8.0, Color(0.95, 0.3, 0.25, n) if blood else Color(0.8, 0.84, 1.0, n))
		draw_circle(icon + Vector2(4, -3), 7.0, Color(0.02, 0.02, 0.03, n))
	x += 26.0
	for i in parts.size():
		if i > 0:
			draw_string(font, Vector2(x, y + 18), sep, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.4))
			x += sep_w
		draw_string(font, Vector2(x, y + 18), parts[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, parts[i][1])
		x += font.get_string_size(parts[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if parts[i].size() > 2:   # Bilanz pro Tag (19.12.)
			draw_string(font, Vector2(x, y + 18), parts[i][2], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, parts[i][3])
			x += font.get_string_size(parts[i][2], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	y += 30.0
	# zweite Zeile nur bei Bedarf
	var burning := 0
	var total_t := 0
	var attacked := false
	for t in get_tree().get_nodes_in_group("torches"):
		total_t += 1
		if t.is_burning():
			burning += 1
			attacked = attacked or t.under_attack()
	var hint := ""
	var hcol := Color(0.85, 0.9, 0.7, 0.9)
	if attacked:
		hint = "A Lighteater is devouring a torch!"
		hcol = Color(1, 0.25, 0.15).lerp(Color(1, 0.8, 0.5), blink)
	elif burning < total_t and burning > 0:
		hint = "Torches: %d / %d burning" % [burning, total_t]
		hcol = Color(1, 0.8, 0.5, 0.9)
	elif burning == 0:
		var td: int = fortress.next_troop_day()
		if td > 0:
			hint = "Wave %d (%s): day %d" % [fortress.troops_arrived + 1, fortress.next_troop_name(), td]
		elif not fortress.has_room() and fortress.residents.size() < Config.residents_max:
			hint = "No room for newcomers – build or upgrade houses"   # fünfzehnter Chat: Wohnplätze
	if hint != "":
		var hs := 16
		var hw := minf(font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x, size.x - 40.0)
		var hx := (size.x - hw) / 2.0
		draw_rect(Rect2(hx - 8.0, y - 2.0, hw + 16.0, 22.0), Color(0, 0, 0, 0.4))
		draw_string(font, Vector2(hx, y + 15), hint, HORIZONTAL_ALIGNMENT_LEFT, hw, hs, hcol)
		y += 26.0
	return y

var _t := 0.0
var _slot_flash := {}      # Feld-Nummer -> Restzeit des Aufblitzens
var _popups: Array = []    # [text, farbe, restzeit] – Skillname, der beim Auslösen aufsteigt
var _toasts: Array = []    # [text, restzeit] – kurze Meldungen in der Bildschirmmitte
const FLASH_TIME := 0.3
const POPUP_TIME := 0.7


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("hud")
	if fortress:
		fortress.message.connect(toast)
		get_parent().add_child.call_deferred(preload("res://scripts/ui/request_card.gd").new())   # 19.12.: Bitten des Dorfs
	if player:
		player.skill_bar.skill_fired.connect(_on_skill_fired)
		player.leveled_up.connect(func(l: int): _levels.append(l))


# --- Stufenaufstieg (16.12., nach dem Reel „Make level ups juicy“) ------------------------------------------------
## 1 Glut fliegt vom besiegten Gegner in die EP-Leiste, 2 die volle Leiste lädt auf, dabei zieht sich das Negativ vom
## Bildrand in den Helden (miniature.gdshader „pull“), 3 Knall: Welle aus feinen weißen Wabenlinien und
## Asche-Druckwelle um den Helden, Rückstoß, 4 „Stufe N“ springt groß auf, 5 die Skillkarten klappen auf
## (levelup_panel). Läuft in echter Zeit.
const EMBER_TIME := 0.7     # s Flug je Glutkorn
const CHARGE_TIME := 0.8    # s volle Leiste lädt auf, Negativ zieht sich in den Helden
const SHOW_TIME := 0.85     # s nach dem Knall bis zu den Karten
var _embers: Array = []     # [start, knick, t, dauer, ep]
var _inflight := 0          # EP, die noch als Glut fliegen (die Leiste zeigt sie erst bei Ankunft)
var _levels: Array[int] = []   # erreichte Stufen, die noch gefeiert werden
var _lv_t := -1.0           # >= 0: Aufstieg läuft, Sekunden seit Beginn der Aufladung
var _xp_rect := Rect2()
var _xp_glow := 0.0         # Leiste blitzt, wenn Glut ankommt
var _tick_ms := 0
var _real_ms := 0


## Vom Gegner beim Tod: Glutkörner fliegen von pos (Welt) in die EP-Leiste.
func xp_embers(pos: Vector3, amount: int) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or amount <= 0 or cam.is_position_behind(pos) or _xp_rect.size == Vector2.ZERO:
		return
	var p := cam.unproject_position(pos)
	var n := clampi(int(amount / 3.0) + 2, 3, 8)
	for i in n:
		var a := p + Vector2(randf_range(-22.0, 22.0), randf_range(-22.0, 22.0))
		var k := a + Vector2(randf_range(-170.0, 170.0), randf_range(-230.0, -70.0))   # erst hoch/zur Seite, dann zur Leiste
		var ep := int(amount / float(n)) + (1 if i < amount % n else 0)
		_embers.append([a, k, -0.035 * i, EMBER_TIME * randf_range(0.8, 1.25), ep])
	_inflight += amount


## Angezeigte Stufe und Füllung der Leiste: ohne die EP, die noch fliegen; hält bei voller Leiste, bis gefeiert ist.
func _xp_shown() -> Vector2:
	var lv: int = player.level
	var xp := float(player.xp - _inflight)
	while xp < 0.0 and lv > 1:
		lv -= 1
		xp += player.xp_for_next_level(lv)
	if not _levels.is_empty() and lv >= _levels[0]:
		if _lv_t < CHARGE_TIME:
			return Vector2(_levels[0] - 1, 1.0)
		if lv > _levels[0]:
			return Vector2(_levels[0], 1.0)   # nächste Stufe wartet schon
	return Vector2(lv, clampf(maxf(xp, 0.0) / player.xp_for_next_level(lv), 0.0, 1.0))


func _level_step() -> void:
	var now := Time.get_ticks_msec()
	var dt := minf((now - _real_ms) / 1000.0, 0.1)
	_real_ms = now
	_xp_glow = maxf(_xp_glow - dt * 3.0, 0.0)
	var target := _xp_rect.position + Vector2(_xp_rect.size.x * _xp_shown().y, _xp_rect.size.y * 0.5)
	for e in _embers:
		e[2] += dt
		if e[2] >= e[3]:
			_inflight -= e[4]
			_xp_glow = 1.0
			if now - _tick_ms > 70:
				_tick_ms = now
				Sfx.play("pickup", -16.0, 0.25)
	_embers = _embers.filter(func(e): return e[2] < e[3])
	if _embers.is_empty():
		_inflight = 0
	if _lv_t < 0.0:
		_levels = _levels.filter(func(l): return l <= player.level)   # nach Laden/Neustart
		if not _levels.is_empty() and _xp_shown() == Vector2(_levels[0] - 1, 1.0):
			_lv_t = 0.0
		return
	var was := _lv_t
	_lv_t += dt
	if was < CHARGE_TIME and _lv_t >= CHARGE_TIME:
		_level_burst()
	if _lv_t >= CHARGE_TIME + SHOW_TIME:
		_lv_t = -1.0
		get_tree().call_group("levelup", "open_level", _levels.pop_front())


func _level_burst() -> void:
	var p: Vector3 = player.global_position
	Sfx.play("levelup", 0.0, 0.0)
	Sfx.play("slam", -4.0, 0.05)
	get_tree().call_group("camera", "impact", 1.0)
	player.get_node("CastRing").wave(11.0, 0.55)
	ImpactFx.shockwave(player.get_parent(), p + Vector3(0, 0.25, 0))
	ImpactFx.ash(player.get_parent(), p + Vector3(0, 0.6, 0), 2.5)
	ImpactFx.sparks(player.get_parent(), p + Vector3(0, 1.2, 0), 40)
	for e in get_tree().get_nodes_in_group("enemies"):   # die Druckwelle wirft Gegner in der Nähe zurück
		var away: Vector3 = e.global_position - p
		away.y = 0.0
		if away.length() < 6.0:
			e.knockback(away.normalized() * Config.momentum_knockback * 1.6)


## Rand des Negativs beim Aufladen (Anteil der Bildhöhe ab dem Helden; 2 = aus): zieht sich immer schneller in ihn hinein.
func invert_pull() -> float:
	if _lv_t < 0.0 or _lv_t >= CHARGE_TIME:
		return 2.0
	var c := _lv_t / CHARGE_TIME
	return 1.3 * (1.0 - c * c)


## Glut im Flug, Aufladen der Leiste, Lichtblitz und „Stufe N“ groß in der Mitte.
func _draw_level(font: Font) -> void:
	for e in _embers:
		var k: float = clampf(e[2] / e[3], 0.0, 1.0)
		if e[2] < 0.0:
			continue
		var target := _xp_rect.position + Vector2(_xp_rect.size.x * _xp_shown().y, _xp_rect.size.y * 0.5)
		var q := k * k   # langsam los, schnell in die Leiste
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var pos := a.lerp(b, q).lerp(b.lerp(target, q), q)
		draw_circle(pos, 15.0, Color(1.0, 0.45, 0.1, 0.22))
		draw_circle(pos, 6.0, Color(1.0, 0.8, 0.4, 0.95))
	if _lv_t < 0.0:
		return
	if _lv_t < CHARGE_TIME:   # Aufladen: Leiste glüht heller und pulsiert schneller
		var c := _lv_t / CHARGE_TIME
		var pulse := 0.5 + 0.5 * sin(_lv_t * (14.0 + 30.0 * c))
		draw_rect(_xp_rect.grow(3.0 + 5.0 * c * pulse), Color(1.0, 0.75, 0.35, 0.25 + 0.5 * c * pulse))
		return
	var t := _lv_t - CHARGE_TIME
	var flash := clampf(1.0 - t / 0.35, 0.0, 1.0)
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.8, 0.5, 0.35 * flash))
	var punch := 1.0 + 1.2 * clampf(1.0 - t / 0.14, 0.0, 1.0)   # springt groß auf und setzt sich
	var alpha := clampf((CHARGE_TIME + SHOW_TIME - _lv_t) / 0.2, 0.0, 1.0)
	var txt := "Level %d" % _levels[0]
	var fs := int(88 * punch)
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := Vector2((size.x - w) / 2.0, size.y * 0.36)
	draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, Color(0.1, 0.03, 0.0, 0.85 * alpha))
	draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.8, 0.45, alpha))


## Wird aufgerufen, sobald ein Skill ausgelöst wird (Feld war voll).
## Die Glocke läutet: kurzer heller Blitz über den ganzen Bildschirm.
func bell() -> void:
	_bell_flash = 1.0


## Kurze Meldung in der Bildschirmmitte (z. B. "Abgeladen: +5 Holz").
# --- 18.12. (Max, Reels „Make healing / bosses juicy“) -----------------------------------------------------------
## Leisten gleiten statt zu springen; Schaden lässt einen hellen Rest stehen, der nachrutscht. key → [gezeigt, Rest, Warten]
var _smooth := {}
var _dt := 0.016


func _smooth_frac(key: Variant, frac: float) -> Vector2:
	if _smooth.size() > 40:
		_smooth.clear()
	var v: Array = _smooth.get(key, [0.0 if key is int else frac, 0.0 if key is int else frac, 0.0])   # Bosse füllen sich auf
	if frac < v[0]:
		v[0] = frac   # Treffer: sofort runter, der Rest bleibt kurz stehen
		v[2] = 0.35
	else:
		v[0] = move_toward(v[0], frac, _dt * 1.4)
	v[2] -= _dt
	v[1] = maxf(v[0], v[1] - (_dt * 0.7 if v[2] <= 0.0 else 0.0))
	_smooth[key] = v
	return Vector2(v[0], v[1])


## Heilen: Summe zählt hoch, solange geheilt wird; größere Heilung mit Lichtfunken und Lichtsäule.
var _last_hp := -1.0
var _heal := [0.0, 0.0, 0.0]       # [Summe, gezeigt (zählt hoch), Restzeit]


func _heal_step(delta: float) -> void:
	if not player.is_alive():
		_last_hp = -1.0
		return
	var dh: float = player.health - _last_hp if _last_hp >= 0.0 else 0.0
	_last_hp = player.health
	if dh > 0.05:
		_heal[0] += dh
		_heal[2] = 1.4
		if dh >= 8.0:
			ImpactFx.heal_glow(player, dh)
	_heal[1] = move_toward(_heal[1], _heal[0], delta * maxf(_heal[0] * 2.5, 12.0))
	_heal[2] -= delta
	if _heal[2] <= 0.0:
		_heal = [0.0, 0.0, 0.0]


## Boss-Auftritt: Licht zieht sich zusammen, Namenstafel gleitet durchs Bild.
var _intro: Array = []             # [Name, Rang, Sekunden]


func boss_intro(name_txt: String, rank: String) -> void:
	_intro = [name_txt, rank, 0.0]


func _draw_intro(font: Font) -> void:
	if _intro.is_empty():
		return
	var t: float = _intro[2]
	var dark := clampf(t / 0.4, 0.0, 1.0) * clampf((3.2 - t) / 0.6, 0.0, 1.0)
	for i in 10:   # Rand wird schwarz, von außen nach innen
		var g := (10 - i) * minf(size.x, size.y) * 0.022
		draw_rect(Rect2(Vector2.ZERO, size).grow(-i * minf(size.x, size.y) * 0.022), Color(0, 0, 0, 0.09 * dark), false, g)
	var k := clampf((t - 0.45) / 0.35, 0.0, 1.0)
	if k <= 0.0:
		return
	var a := k * clampf((2.9 - t) / 0.45, 0.0, 1.0)
	var ez := 1.0 - pow(1.0 - k, 3.0)
	var y := size.y * 0.3
	var shift := (1.0 - ez) * size.x * 0.12 + (t - 0.8) * 14.0   # gleitet herein und driftet langsam weiter
	draw_rect(Rect2(0, y, size.x, 118), Color(0.02, 0.015, 0.012, 0.8 * a))
	for e in [y, y + 118.0]:   # Glutkanten, zur Mitte hin heller
		var w := size.x * 0.7 * ez
		draw_rect(Rect2(size.x / 2.0 - w / 2.0 + shift * 0.3, e - 1.0, w, 2.0), Color(1.0, 0.45, 0.12, 0.75 * a))
	var big: String = _intro[0]
	var bw := font.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, 60).x
	var at := Vector2((size.x - bw) / 2.0 + shift, y + 66.0)
	draw_string(font, at, big, HORIZONTAL_ALIGNMENT_LEFT, -1, 60, Color(0.95, 0.9, 0.82, a))
	var small: String = str(_intro[1]).to_upper()
	var sw := font.get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string(font, Vector2((size.x - sw) / 2.0 - shift * 0.5, y + 100.0), small, HORIZONTAL_ALIGNMENT_LEFT, -1, 20,
			Color(1.0, 0.5, 0.2, 0.9 * a))


## Beute (18.12.): Fund ruhig in der Bildmitte – klein die Art, groß der Name in seiner Farbe; blendet ein und aus.
var _found: Array = []             # [Art, Name, Farbe, Sekunden seit Beginn]


func found(what: String, name_txt: String, col: Color) -> void:
	_found = [what, name_txt, col, 0.0]


func _draw_found(font: Font) -> void:
	if _found.is_empty():
		return
	var t: float = _found[3]
	var a := clampf(t / 0.35, 0.0, 1.0) * clampf((3.2 - t) / 0.6, 0.0, 1.0)
	var col: Color = _found[2]
	var y := size.y * 0.3 + 10.0 * (1.0 - clampf(t / 0.5, 0.0, 1.0))   # sinkt kaum merklich an seinen Platz
	var small: String = str(_found[0]).to_upper()
	var sw := font.get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2((size.x - sw) / 2.0, y), small, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.8, 0.76, 0.7, 0.8 * a))
	var big: String = _found[1]
	var bw := font.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, 56).x
	var at := Vector2((size.x - bw) / 2.0, y + 58.0)
	draw_string_outline(font, at, big, HORIZONTAL_ALIGNMENT_LEFT, -1, 56, 10, Color(0.05, 0.02, 0.01, 0.85 * a))
	draw_string(font, at, big, HORIZONTAL_ALIGNMENT_LEFT, -1, 56, Color(col.lightened(0.5), a))
	var lw := bw * 0.6 * clampf(t / 0.6, 0.0, 1.0)   # dünne Linie darunter wächst aus der Mitte
	draw_line(Vector2(size.x / 2.0 - lw / 2.0, at.y + 16.0), Vector2(size.x / 2.0 + lw / 2.0, at.y + 16.0), Color(col, 0.6 * a), 2.0)


func toast(text: String, duration := 2.5) -> void:
	_toasts.append([text, duration])
	if _toasts.size() > 4:
		_toasts.pop_front()


func _on_skill_fired(id: String, slot: int) -> void:
	_slot_flash[slot] = FLASH_TIME
	_popups.append([SkillData.DEFS[id]["name"] + "!", SkillData.color(id), POPUP_TIME])


func _process(delta: float) -> void:
	_t += delta
	_level_step()
	_bell_flash = maxf(_bell_flash - delta * 1.5, 0.0)
	for k in _slot_flash.keys():
		_slot_flash[k] -= delta
		if _slot_flash[k] <= 0.0:
			_slot_flash.erase(k)
	for p in _popups:
		p[2] -= delta
	_popups = _popups.filter(func(p): return p[2] > 0.0)
	for t in _toasts:
		t[1] -= delta
	_toasts = _toasts.filter(func(t): return t[1] > 0.0)
	_dt = delta
	_heal_step(delta)
	if not _intro.is_empty():
		_intro[2] += delta
		if _intro[2] > 3.3:
			_intro = []
	if not _found.is_empty():
		_found[3] += delta
		if _found[3] > 3.2:
			_found = []
	queue_redraw()


func _draw() -> void:
	if player == null:
		return
	var font := get_theme_default_font()
	var col := UiStyle.column(size)
	var x := col.end.x - BAR_W - MARGIN
	var top := _draw_status(font, _draw_resource_bar(font))
	var y := top - 4.0
	_draw_player_bars(font)   # Leben, Laterne, Wahn direkt an der Spielfigur
	# Stufe und Erfahrung stehen jetzt direkt über der Skill-Leiste (Wunsch Max)
	var load_txt := "Carrying %d/%d" % [player.carry_total(), Config.carry_capacity]
	if player.carry_total() > 0:
		var parts := []
		for k in [["wood", "Wood"], ["food", "Food"], ["stone", "Stone"]]:
			if player.carry[k[0]] > 0:
				parts.append("%d %s" % [player.carry[k[0]], k[1]])
		for g in player.goods:
			parts.append("%d %s" % [player.goods[g], Goods.name_of(g)])
		load_txt += ": " + ", ".join(parts)
	draw_string(font, Vector2(x - 40, y + 22), load_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20,
			Color(1, 0.85, 0.6, 0.9) if player.carry_total() < Config.carry_capacity else Color(1, 0.5, 0.3))
	if not player.skill_bar.stash.is_empty():
		y += 34.0
		draw_string(font, Vector2(x, y + 22), "Stash: %d skill(s)" % player.skill_bar.stash.size(),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.85, 0.5, 0.9))
	_draw_pointers(font)
	_draw_siege(font)
	_draw_boss(font)
	_draw_toasts(font)
	_draw_skill_bar(font, player.skill_bar)
	_draw_level(font)
	_draw_found(font)
	_draw_intro(font)
	_draw_hurt(player.hurt_flash)
	if not player.is_alive():
		_draw_death(font)


## Leben (links), Laterne und Wahn (rechts) als schmale Balken direkt neben der Spielfigur.
func _draw_player_bars(font: Font) -> void:
	if not player.is_alive():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var feet := cam.unproject_position(player.global_position)
	var head := cam.unproject_position(player.global_position + Vector3(0, 2.0, 0))
	var h := maxf(feet.y - head.y, 60.0)
	var top := head.y + h * 0.05
	var bh := h * 0.85
	var gap := maxf(h * 0.42, 34.0)
	# Leben links
	# 25. Chat: Schutzwall-Schild weiß oben auf dem Leben – wie zusätzliches Leben;
	# übersteigen Leben + Schild das Maximum, wird der Balken auf die Summe gestaucht.
	var sh: float = player.shield_left()
	var total: float = maxf(player.max_hp(), player.health + sh)
	var hf: float = player.health / total
	var hcol := Color(0.9, 0.22, 0.2)
	if player.health / player.max_hp() < 0.25:
		hcol = hcol.lerp(Color(1, 0.6, 0.5), 0.5 + 0.5 * sin(_t * 9.0))
	var bw: float = Config.hero_bar_width   # 25. Chat: schmaler (vorher 11)
	var hr := Rect2(feet.x - gap - bw, top, bw, bh)
	var sm := _smooth_frac("hero", hf)
	_vbar(hr, sm.x, hcol, sm.y, hf)
	if _heal[1] >= 1.0:   # Heilung zählt neben der Leiste hoch
		var ht := "+%d" % int(_heal[1])
		var ha := clampf(_heal[2] / 0.4, 0.0, 1.0)
		var hp_at := Vector2(hr.position.x - 12.0 - font.get_string_size(ht, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x,
				hr.end.y - hr.size.y * sm.x + 8.0)
		draw_string_outline(font, hp_at, ht, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 6, Color(0, 0, 0, 0.75 * ha))
		draw_string(font, hp_at, ht, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.72, 0.85, 0.5, ha))
	if sh > 0.0:
		var sf := clampf(sh / total, 0.0, 1.0 - hf)
		draw_rect(Rect2(hr.position.x, hr.end.y - hr.size.y * (hf + sf), hr.size.x, hr.size.y * sf), Color(1, 1, 1, 0.95))
	var hs := str(ceili(player.health)) + ("+%d" % ceili(sh) if sh >= 0.5 else "")
	var hw := font.get_string_size(hs, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_string_outline(font, Vector2(feet.x - gap - bw / 2.0 - hw / 2.0, top - 6), hs, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color(0, 0, 0, 0.8))
	draw_string(font, Vector2(feet.x - gap - bw / 2.0 - hw / 2.0, top - 6), hs, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.6, 0.55))
	# Laterne rechts (die Anzeige lügt manchmal im Wahn)
	var lf: float = player.lantern.fraction()
	if player.madness.lie_amount() > 0.0:
		lf = clampf(lf + sin(_t * 3.7) * 0.35, 0.02, 1.0)
	var lcol := Color(1.0, 0.72, 0.3)
	if lf < 0.2:
		lcol = lcol.lerp(Color(1, 0.2, 0.1), 0.5 + 0.5 * sin(_t * 8.0))
	if player.lantern.refilling:
		lcol = lcol.lightened(0.25 + 0.2 * sin(_t * 10.0))
	_vbar(Rect2(feet.x + gap, top, bw, bh), lf, lcol)
	# Wahn daneben (schmaler, violett, mit Stufen-Strichen)
	var mad: Node = player.madness
	var mcol := Color(0.6, 0.3, 0.95)
	if mad.value >= 75.0:
		mcol = mcol.lerp(Color(1, 0.3, 0.8), 0.5 + 0.5 * sin(_t * 6.0))
	var mr := Rect2(feet.x + gap + bw + 4, top, maxf(roundf(bw * 0.65), 2.0), bh)
	_vbar(mr, mad.value / 100.0, mcol)
	for k in [0.25, 0.5, 0.75]:
		draw_line(Vector2(mr.position.x, mr.end.y - mr.size.y * k), Vector2(mr.end.x, mr.end.y - mr.size.y * k), Color(1, 1, 1, 0.35), 1.0)
	if mad.stage() > 0:
		var st: String = mad.stage_name()
		draw_string_outline(font, Vector2(feet.x + gap - 4, top + bh + 18), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(feet.x + gap - 4, top + bh + 18), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.8, 0.55, 1.0))


## Senkrechter Balken, füllt sich von unten.
## lag: heller Rest nach Schaden (bis dorthin), goal: Ziel beim Auffüllen (dünn vorgezeichnet). −1 = keins.
func _vbar(r: Rect2, frac: float, col: Color, lag := -1.0, goal := -1.0) -> void:
	frac = clampf(frac, 0.0, 1.0)
	draw_rect(r.grow(2), Color(0, 0, 0, 0.55))
	if lag > frac:
		draw_rect(Rect2(r.position.x, r.end.y - r.size.y * lag, r.size.x, r.size.y * (lag - frac)), Color(1.0, 0.85, 0.7, 0.75))
	if goal > frac:
		draw_rect(Rect2(r.position.x, r.end.y - r.size.y * goal, r.size.x, r.size.y * (goal - frac)), Color(col, 0.35))
	draw_rect(Rect2(r.position.x, r.end.y - r.size.y * frac, r.size.x, r.size.y * frac), col)
	draw_rect(r.grow(2), Color(1, 1, 1, 0.3), false, 1.5)


## Roter Rand, wenn der Hüter getroffen wird. 60. Chat: weich auslaufend, und unter 30 % Leben pocht er wie ein
## Herzschlag (stärker, je weniger Leben).
func _draw_hurt(v: float) -> void:
	var a := clampf(v / 0.35, 0.0, 1.0) * 0.45
	var low: float = 1.0 - player.health / maxf(player.max_hp(), 1.0)
	if player.is_alive() and low > 0.7:
		var beat := pow(maxf(sin(Time.get_ticks_msec() / 1000.0 * TAU * 1.1), 0.0), 6.0)
		a = maxf(a, (low - 0.7) / 0.3 * (0.25 + 0.2 * beat))
	if a <= 0.01:
		return
	for i in 6:   # sechs Bänder: außen kräftig, innen fast durchsichtig
		var t := 14.0 * i
		var c := Color(0.55, 0.02, 0.01, a * (1.0 - i / 6.0) * 0.5)
		draw_rect(Rect2(t, t, size.x - 2.0 * t, 14.0), c)
		draw_rect(Rect2(t, size.y - t - 14.0, size.x - 2.0 * t, 14.0), c)
		draw_rect(Rect2(t, t + 14.0, 14.0, size.y - 2.0 * t - 28.0), c)
		draw_rect(Rect2(size.x - t - 14.0, t + 14.0, 14.0, size.y - 2.0 * t - 28.0), c)


func _draw_death(font: Font) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.7))
	var lines := ["The light leaves you …", "%d seconds pass." % int(Config.death_time_loss),
			"You wake by the fire."]
	for i in lines.size():
		var fs := 40 if i == 0 else 28
		var ts := font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
		draw_string(font, Vector2((size.x - ts.x) / 2.0, size.y * 0.42 + i * 56), lines[i],
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.7, 0.4, 0.95))


## Skill-Leiste: 3 Felder nebeneinander; ein Marker wandert während des Casts
## von links nach rechts über das aktuelle Feld.
func _draw_skill_bar(font: Font, bar: Node) -> void:
	var n: int = bar.slots.size()
	var gap := 12.0
	var slot_w := minf(130.0, (size.x - 40.0 - gap * (n - 1)) / n)
	var slot_h := 100.0
	var total := n * slot_w + (n - 1) * gap
	var x0 := (size.x - total) / 2.0
	var y0 := size.y - 360.0
	var running: bool = bar.running

	# Hintergrund
	draw_rect(Rect2(x0 - 10, y0 - 10, total + 20, slot_h + 20), Color(0, 0, 0, 0.35))

	# Erfahrung (Wunsch Max): schmale Leiste direkt über der Skill-Leiste, links die Heldenstufe
	var xy := y0 - 46.0
	var shown := _xp_shown()
	var lvl_txt := "Level %d" % int(shown.x)
	var lw := font.get_string_size(lvl_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var xr := Rect2(x0 - 10 + lw + 12, xy, total + 20 - lw - 12, 12)
	draw_string_outline(font, Vector2(x0 - 10, xy + 12), lvl_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, Color(0, 0, 0, 0.8))
	draw_string(font, Vector2(x0 - 10, xy + 12), lvl_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.85, 0.8, 1.0, 0.95))
	_xp_rect = xr
	draw_rect(xr.grow(2), Color(0, 0, 0, 0.6))
	var xf := shown.y
	var need: int = player.xp_for_next_level(int(shown.x))
	draw_rect(Rect2(xr.position, Vector2(xr.size.x * xf, xr.size.y)), Color(0.65, 0.6, 1.0, 0.95).lerp(Color(1.0, 0.8, 0.45), _xp_glow))
	var xt := "%d / %d XP" % [roundi(xf * need), need]
	var xw := font.get_string_size(xt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_string_outline(font, Vector2(xr.get_center().x - xw / 2.0, xy + 11), xt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.9))
	draw_string(font, Vector2(xr.get_center().x - xw / 2.0, xy + 11), xt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.9))

	for i in n:
		var id: String = bar.slots[i]
		var r := Rect2(x0 + i * (slot_w + gap), y0, slot_w, slot_h)
		var flash: float = _slot_flash.get(i, 0.0) / FLASH_TIME   # 1 -> 0
		if flash > 0.0:
			r = r.grow(10.0 * flash)   # Feld springt beim Auslösen kurz größer
		var col := SkillData.color(id)
		var is_current: bool = i == bar.index
		var lit: bool = is_current and running
		var frame := UiStyle.skill_frame(id)
		var c := r.get_center()
		var rad := r.size.y * 0.66   # runder Rahmen der Skillart, etwas größer als das Feld
		if frame:
			if lit:
				draw_circle(c, rad * 0.82, Color(col, 0.35))   # Glühen hinter dem aktiven Feld
			draw_texture_rect(frame, Rect2(c - Vector2(rad, rad), Vector2(rad, rad) * 2.0), false,
					Color.WHITE if lit or not running else Color(0.8, 0.8, 0.8))
			if lit and id != "":
				# Fortschritt des Casts als Bogen
				draw_arc(c, rad * 0.7, -PI / 2.0, -PI / 2.0 + TAU * bar.fraction(), 40, Color(col.lightened(0.3), 0.9), 5.0)
		else:
			draw_style_box(UiStyle.box(Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.25)), r)
		if flash > 0.0:
			draw_circle(c, rad * 0.7, Color(1, 1, 1, 0.6 * flash))
		var tex := SkillData.icon(id, bar.branches.get(id, "")) if id != "" else null
		if tex:   # 16.12.: Max' Zeichen statt Name, Stufe unten bei der Cast-Zeit
			var s := rad * 1.05
			draw_texture_rect(tex, Rect2(c - Vector2(s, s) * 0.5 - Vector2(0, rad * 0.12), Vector2(s, s)), false,
					SkillData.icon_tint(id) if lit or not running else SkillData.icon_tint(id).darkened(0.3))
		if not tex:
			var label := SkillData.short_with_level(id, bar.level_of(id)) if id != "" else "empty"
			var fs := 26 if slot_w >= 125.0 else 22
			var ts := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
			while ts.x > rad * 1.3 and fs > 14:   # lange Namen (z. B. „Bekehren II“) kleiner schreiben
				fs -= 2
				ts = font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
			draw_string(font, r.position + Vector2((slot_w - ts.x) / 2.0, slot_h / 2.0 + 4),
					label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
					Color(1, 1, 1, 0.9 if id != "" else 0.35))
		if id != "":
			var ct := "%.1fs" % SkillData.cast_time(id)
			if SkillData.is_aura(id):
				ct = "Aura"
			if tex and bar.level_of(id) > 1:   # Stufe steht mit dem Zeichen unten statt im Namen
				ct = SkillData.ROMAN[bar.level_of(id)] + " · " + ct
			var cs := font.get_string_size(ct, HORIZONTAL_ALIGNMENT_CENTER, -1, 18)
			draw_string(font, r.position + Vector2((slot_w - cs.x) / 2.0, slot_h - 14), ct,
					HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.5))

	# Marker: Dreieck über der Leiste
	var mx: float = x0 + bar.index * (slot_w + gap) + slot_w * (bar.fraction() if running else 0.0)
	var my := y0 - 14.0
	var mcol := Color(1, 0.85, 0.4) if running else Color(1, 1, 1, 0.3)
	draw_colored_polygon(PackedVector2Array([Vector2(mx - 11, my - 14), Vector2(mx + 11, my - 14),
			Vector2(mx, my + 2)]), mcol)
	draw_line(Vector2(mx, y0), Vector2(mx, y0 + slot_h), Color(mcol, 0.8 if running else 0.2), 3.0)

	# Skillname steigt beim Auslösen über der Leiste auf
	for p in _popups:
		var k: float = 1.0 - p[2] / POPUP_TIME
		var txt: String = p[0]
		var ps := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 34)
		draw_string_outline(font, Vector2((size.x - ps.x) / 2.0, y0 - 70 - k * 50), txt,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 8, Color(0, 0, 0, 1.0 - k))
		draw_string(font, Vector2((size.x - ps.x) / 2.0, y0 - 70 - k * 50), txt,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(p[1].lightened(0.3), 1.0 - k))

	if bar.momentum > 0:   # Schwung-Kette (42. Chat)
		draw_string(font, Vector2(x0, y0 - 22), "Momentum " + "●".repeat(bar.momentum) + "○".repeat(3 - bar.momentum),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.75, 0.35))
	# vorgemerkte Modifikatoren anzeigen
	if bar.round_bonus > 0.0:
		draw_string(font, Vector2(x0 + total - 170, y0 - 22), "Oath +%d %%" % roundi(bar.round_bonus * 100),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.85, 0.4))
	if not bar.pending_mods.is_empty():
		var names := []
		for m in bar.pending_mods:
			names.append(SkillData.short_name(m))
		draw_string(font, Vector2(x0, y0 + slot_h + 34), "Queued: " + ", ".join(names),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.7, 0.75, 1.0))
	elif not bar.active:
		draw_string(font, Vector2(x0, y0 + slot_h + 34), "Attack off – round button “Attack”%s" % UiStyle.key_hint("V"),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.45))
	elif not running or bar.waiting:
		draw_string(font, Vector2(x0, y0 + slot_h + 34), "Bar resting – no enemy in range",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.4))


## Zeichnet einen beschrifteten Balken.
func _draw_bar(font: Font, x: float, y: float, label: String, frac: float, col: Color,
		pulse := false) -> void:
	draw_string(font, Vector2(x, y + 18), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20,
			Color(1, 1, 1, 0.8))
	var by := y + 26.0
	draw_rect(Rect2(x, by, BAR_W, BAR_H), Color(0, 0, 0, 0.6))
	var c := col
	if frac < 0.2:
		# fast leer: blinkt rot
		c = col.lerp(Color(1, 0.2, 0.1), 0.5 + 0.5 * sin(_t * 8.0))
	if pulse:
		c = c.lightened(0.25 + 0.2 * sin(_t * 10.0))
	draw_rect(Rect2(x + 2, by + 2, (BAR_W - 4) * frac, BAR_H - 4), c)
	draw_rect(Rect2(x, by, BAR_W, BAR_H), Color(1, 1, 1, 0.35), false, 2.0)


## Festung oben links: Holz im Feuer (mit Restzeit), Nahrung, Bewohner.
func _draw_toasts(font: Font) -> void:
	var y := size.y * 0.17 + UiStyle.safe_top(get_viewport())   # 60. Chat: höher und kleiner, der Held bleibt frei
	for t in _toasts:
		var a := clampf(t[1], 0.0, 1.0)
		var txt: String = t[0]
		var fs := 21
		var ts := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
		while ts.x > size.x - 48.0 and fs > 16:   # lange Meldungen kleiner schreiben
			fs -= 2
			ts = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
		var px := (size.x - ts.x) / 2.0
		draw_rect(Rect2(px - 12, y - 23, ts.x + 24, 32), Color(0, 0, 0, 0.4 * a))
		draw_string(font, Vector2(px, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.95, 0.85, 0.68, a))
		y += 36.0


## Während der Belagerung: Torleben und verbleibende Angreifer (oben Mitte).
func _draw_siege(font: Font) -> void:
	if _bell_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.85, 0.6, 0.35 * _bell_flash))
	if siege == null or not siege.active:
		return
	var gate: Node3D = siege.gate
	var w := 360.0
	var x := (size.x - w) / 2.0
	var y := 380.0   # unter den Menü-Knöpfen (vorher 300 – überlappte sie)
	var title := "FINAL SIEGE" if siege.is_final else "BELAGERUNG"
	if siege.raiding:
		title = "THE CAMP IS BREACHED"
	var ts := font.get_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, -1, 28)
	draw_string(font, Vector2((size.x - ts.x) / 2.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 28,
			Color(1, 0.35, 0.25).lerp(Color(1, 0.8, 0.5), 0.5 + 0.5 * sin(_t * 5.0)))
	if siege.raiding:
		_draw_bar_at(font, x, y + 10, w, "They retreat in %d s" % ceili(siege.raid_left),
				siege.raid_left / maxf(Config.raid_time, 1.0), Color(0.8, 0.25, 0.2))
	else:
		_draw_bar_at(font, x, y + 10, w, "%s  %d / %d" % [gate.level_name(), ceili(gate.hp), int(gate.max_hp())],
				gate.hp / maxf(gate.max_hp(), 1.0), Color(0.75, 0.5, 0.3))
	draw_string(font, Vector2(x, y + 82), "Attackers: %d" % siege.attackers_left(),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.8))


## Lebensbalken des Bosses, sobald er kämpft.
func _draw_boss(font: Font) -> void:
	var boss: Node = null
	for b in get_tree().get_nodes_in_group("boss"):
		if b.is_engaged() and (boss == null or b.tier > boss.tier):   # Nacht-Boss vor dem Hauptmann
			boss = b
	if boss == null:
		return
	var col := UiStyle.column(size)
	var w := col.size.x - 80.0
	var y := 480.0 if siege != null and siege.active else 380.0   # unter der Belagerungs-Anzeige
	var sm := _smooth_frac(boss.get_instance_id(), boss.hp / boss.max_hp)   # füllt sich beim Auftauchen auf
	_draw_bar_at(font, col.position.x + 40.0, y, w, boss.boss_name,
			sm.x, Color(0.55, 0.2, 0.85) if boss.tier == 5 else Color(0.7, 0.15, 0.2), sm.y)


func _draw_bar_at(font: Font, x: float, y: float, w: float, label: String, frac: float, col: Color, lag := -1.0) -> void:
	draw_string(font, Vector2(x, y + 20), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.85))
	var by := y + 28.0
	draw_rect(Rect2(x, by, w, 22), Color(0, 0, 0, 0.65))
	if lag > frac:
		draw_rect(Rect2(x + 2 + (w - 4) * frac, by + 2, (w - 4) * (lag - frac), 18), Color(1.0, 0.85, 0.7, 0.75))
	draw_rect(Rect2(x + 2, by + 2, (w - 4) * clampf(frac, 0.0, 1.0), 18), col)
	draw_rect(Rect2(x, by, w, 22), Color(1, 1, 1, 0.35), false, 2.0)


## Wegweiser am Bildschirmrand: zum Tor (orange),
## wenn sie gerade nicht im Bild sind und der Hüter draußen ist.
func _draw_pointers(font: Font) -> void:
	if not player.is_alive():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# Belagerung fast vorbei: Wegweiser zu den letzten Angreifern (auch von drinnen)
	if siege and siege.active and siege.attackers_left() <= 3:
		for e in siege._enemies:
			if is_instance_valid(e) and e.is_alive():
				_pointer(font, cam, e.global_position, "Attackers", Color(1, 0.3, 0.3))
	if player.global_position.z > -11.0:
		return
	_pointer(font, cam, Vector3(0, 0, -12), "Gate", Color(1, 0.7, 0.3))
	for t in get_tree().get_nodes_in_group("torches"):
		if t.under_attack():
			_pointer(font, cam, t.global_position, "Torch!", Color(1, 0.35, 0.25))



func _pointer(font: Font, cam: Camera3D, world: Vector3, label: String, col: Color) -> void:
	var p := cam.unproject_position(world)
	var colr := UiStyle.column(size)
	var inner := Rect2(Vector2(colr.position.x + 70, 230), Vector2(colr.size.x - 140, size.y - 230 - 420))
	if inner.grow(60).has_point(p):
		return   # sichtbar genug, kein Pfeil nötig
	var center := size / 2.0
	var dir := (p - center).normalized()
	# Schnittpunkt mit dem inneren Rechteck
	var t := INF
	if dir.x != 0.0:
		t = minf(t, ((inner.end.x if dir.x > 0 else inner.position.x) - center.x) / dir.x)
	if dir.y != 0.0:
		t = minf(t, ((inner.end.y if dir.y > 0 else inner.position.y) - center.y) / dir.y)
	var at := center + dir * t
	var side := Vector2(-dir.y, dir.x)
	var pts := PackedVector2Array([at + dir * 26.0, at - dir * 10.0 + side * 18.0, at - dir * 10.0 - side * 18.0])
	draw_colored_polygon(pts, Color(col, 0.85))
	var ts := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, 20)
	var lp := at - dir * 40.0 - Vector2(ts.x / 2.0, -6)
	draw_string_outline(font, lp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color(0, 0, 0, 0.8))
	draw_string(font, lp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
