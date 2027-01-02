## HUD (Anzeige am Bildschirm). Wächst mit jeder Etappe.
## Oben: Tagesuhr, Holz, Essen, Bewohner (_draw_topbar); rechts darunter Vorrat; Trage unter dem Helden. Unten: Skill-Leiste mit Erfahrungsleiste darüber (über den Touch-Knöpfen).
## Roter Bildschirmrand bei Treffern, Todesbildschirm.
extends Control

@export var player: Node3D
@export var fortress: Node3D
@export var siege: Node

var _bell_flash := 0.0

const BAR_W := 230.0
const BAR_H := 26.0
const MARGIN := 16.0
const TOPBAR_Y := 50.0     # beginnt unter der Build-Nummer/FPS-Zeile und den Knöpfen Sounds/Values
const TOPBAR_H := 56.0
const TOPBAR_RIGHT := 66.0 # rechts frei für die Symbole (UiStyle.place_corner)
const DETAIL_TIME := 8.0   # s, so lange bleiben die Einzelheiten nach dem Antippen offen
const GOODS_SHOWN := ["holz", "food", "stein", "bretter", "getreide", "werkzeug", "pfeile", "heilkraeuter"]   # "food" = alles Essbare


## Obere Leiste (23.12., Max: weniger Symbole): Tagesuhr mit Tag und Phase, Holz, Essen in Tagen, Bewohner – sonst nichts.
## Pfeil neben Holz/Essen = Vorrat steigt oder fällt. Antippen (_tap) klappt Einzelheiten auf (_details, _draw_goods), alle übrigen Waren
## stehen im Lager. Passt sie nicht neben die Symbole oben rechts, wird sie kleiner. Gibt die nächste freie Zeile zurück.
func _draw_topbar(font: Font) -> float:
	var y := TOPBAR_Y + UiStyle.safe_top(get_viewport())
	if fortress == null:
		return y
	var blink := 0.5 + 0.5 * sin(_t * 8.0)
	var bone := Color(0.95, 0.92, 0.85, 0.95)
	var red := Color(1, 0.25, 0.15)
	var left := int(fortress.phase_left())
	var day := "Day %d" % fortress.day
	var best := "best %d" % _best if _best > 0 else ""   # Rekord (Nächte) aus dem Erbe
	var sub := "%s %d:%02d" % [fortress.phase_name(), left / 60, left % 60]
	var low_wood: bool = fortress.wood < 5
	var per_day: float = fortress.residents.size() * Config.day_length / maxf(Config.food_seconds_per_person, 1.0)
	var food_days: float = fortress.food / per_day if per_day > 0.0 else 99.0
	var low_food: bool = fortress.food < 3 or food_days < 2.0
	var people: int = fortress.residents.size()
	var mood: Color = ResidentData.mood_color(fortress.average_mood()) if people > 0 else Color(0.7, 0.7, 0.7)
	if player.madness.lie_amount() > 0.0:
		people = maxi(0, people + (1 if sin(_t * 2.3) > 0.0 else -2))   # der Wahn lügt
	var items := [   # [Symbol, Farbton, Text, Textfarbe, Bilanz]
		[_icon("holz"), Color.WHITE, str(int(fortress.wood)), red.lerp(bone, blink) if low_wood else bone, _flow("holz")],
		[_icon("brot"), Color.WHITE, "%d days" % int(food_days) if food_days >= 2.0 else ("1 day" if food_days >= 1.0 else "< 1 day"),
				red.lerp(bone, blink) if low_food else bone, _flow("food")],
		[_icon("mensch"), mood, "%d/%d" % [people, fortress.residents_cap()], bone, []]]
	var w := func(t: String, fs: int) -> float: return font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var head: float = 66.0 + maxf(w.call(day, 22) + (8.0 + w.call(best, 14) if best else 0.0), w.call(sub, 16))
	var total := head + 14.0
	for it in items:
		total += 58.0 + w.call(it[2], 22) + (16.0 if not it[4].is_empty() else 0.0)
	var col := UiStyle.column(size)
	var room := col.size.x - TOPBAR_RIGHT - 16.0
	var k := minf(room / total, 1.0)
	var x := minf((size.x - total * k) / 2.0, col.end.x - TOPBAR_RIGHT - total * k)
	_bar_rect = Rect2(x, y, total * k, TOPBAR_H * k)
	_band(_bar_rect)
	draw_set_transform(Vector2(x, y), 0.0, Vector2(k, k))
	_draw_dial(Vector2(30, TOPBAR_H / 2.0), 25.0)
	draw_string(font, Vector2(64, 25), day, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, bone)
	draw_string(font, Vector2(72.0 + w.call(day, 22), 25), best, HORIZONTAL_ALIGNMENT_LEFT, -1, 14,
			Color(1, 0.72, 0.38) if fortress.day - 1 > _best else Color(0.66, 0.6, 0.5))
	draw_string(font, Vector2(64, 46), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.78, 0.74, 0.66))
	var ix := head
	for it in items:
		draw_texture_rect(it[0], Rect2(ix + 20.0, 13, 30, 30), false, it[1])
		draw_string(font, Vector2(ix + 54.0, 36), it[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, it[3])
		ix += 58.0 + w.call(it[2], 22)
		if not it[4].is_empty():
			var up: bool = it[4][0] >= it[4][1]
			var c := Vector2(ix + 7.0, 28)
			var d := -5.0 if up else 5.0
			draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -d), c + Vector2(5, -d), c + Vector2(0, d)]),
					Color(0.58, 0.66, 0.48) if up else Color(0.85, 0.36, 0.24))
			ix += 16.0
	draw_set_transform(Vector2.ZERO)
	y = _bar_rect.end.y + 4.0
	# darunter nur, was gerade wichtig ist – oder mehr, wenn die Leiste angetippt wurde (Glocken-Knopf, Belagerung und Bitten rücken über top_end mit nach unten)
	var secs := int(fortress.wood_seconds_left())
	var fire := "%d:%02d" % [secs / 60, secs % 60]
	var soft := Color(0.88, 0.84, 0.76)
	if _details > 0.0:
		y = _draw_goods(font, y)
	var lines := []
	if low_wood or _details > 0.0:
		lines.append([("The fire dies in " if low_wood else "The fire burns for ") + fire, red.lerp(Color(1, 0.7, 0.35), blink) if low_wood else soft])
	if fortress.fire and fortress.fire.life < 99.5 and not siege.raiding:
		lines.append(["The fire is wounded – %d %%" % int(fortress.fire.life), Color(1, 0.7, 0.4)])
	if not fortress.has_room() and fortress.residents.size() < Config.residents_max:
		lines.append(["No room for newcomers – build or upgrade houses", Color(0.85, 0.9, 0.7, 0.9)])   # fünfzehnter Chat: Wohnplätze
	elif _details > 0.0 and fortress.growth.next_troop_day() > 0:
		lines.append(["Newcomers (%s) on day %d" % [fortress.growth.next_troop_name(), fortress.growth.next_troop_day()], soft])
	if _details > 0.0 and siege != null and fortress.phase() != "work":   # 19.12. Wind der Nacht (abends schon als Vorschau)
		lines.append(["Wind " + siege.wind_text(), Color(0.8, 0.7, 1.0)])
	var tallow := LanternRoad.it.warning()
	if tallow != "":
		lines.append([tallow, Color(0.93, 0.82, 0.62)])
	lines.append_array(get_node("../VillageSigns").troubles().map(func(t): return [t, Color(1, 0.5, 0.35)]))
	for l in lines:
		var lw: float = minf(w.call(l[0], 17), room)
		var lx := _bar_rect.get_center().x - lw / 2.0
		_band(Rect2(lx - 24.0, y, lw + 48.0, 25.0))
		draw_string(font, Vector2(lx, y + 18), l[0], HORIZONTAL_ALIGNMENT_LEFT, lw, 17, l[1])
		y += 25.0
	top_end = y
	return y


## Die wichtigsten Rohstoffe (23.12., Max): Vorrat groß, darunter was pro Tag hereinkommt und hinausgeht.
func _draw_goods(font: Font, y: float) -> float:
	const CELL := Vector2(150.0, 54.0)
	const COLS := 4
	var left := clampf(_bar_rect.get_center().x - CELL.x * COLS / 2.0, 12.0, UiStyle.column(size).end.x - TOPBAR_RIGHT - CELL.x * COLS - 12.0)
	_band(Rect2(left - 20.0, y, CELL.x * COLS + 40.0, CELL.y * ceilf(float(GOODS_SHOWN.size()) / COLS) + 6.0))
	for i in GOODS_SHOWN.size():
		var id: String = GOODS_SHOWN[i]
		var at := Vector2(left + CELL.x * (i % COLS), y + 4.0 + CELL.y * (i / COLS))
		draw_texture_rect(_icon("brot" if id == "food" else id), Rect2(at + Vector2(4, 8), Vector2(28, 28)), false)
		draw_string(font, at + Vector2(40, 20), "%s %d" % ["Food" if id == "food" else Goods.name_of(id).trim_prefix("Healing "),
				int(fortress.food if id == "food" else fortress.amount(id))], HORIZONTAL_ALIGNMENT_LEFT, CELL.x - 42.0, 20, Color(0.95, 0.92, 0.85))
		var f := _flow(id)
		if f.is_empty():
			continue
		var plus := "+%d" % f[0]
		draw_string(font, at + Vector2(40, 42), plus, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.62, 0.72, 0.5, 1.0 if f[0] > 0 else 0.45))
		draw_string(font, at + Vector2(50.0 + font.get_string_size(plus, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, 42), "−%d" % f[1],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.9, 0.42, 0.3, 1.0 if f[1] > 0 else 0.45))
	return y + CELL.y * ceilf(float(GOODS_SHOWN.size()) / COLS) + 6.0


## Dunkler Streifen, der links und rechts weich ausläuft.
func _band(r: Rect2, dark := 0.72) -> void:
	var f := minf(28.0, r.size.x * 0.2)
	var xs := [r.position.x - 8.0, r.position.x + f, r.end.x - f, r.end.x + 8.0]
	for i in 3:
		var a := Color(0.03, 0.035, 0.045, 0.0 if i == 0 else dark)
		var b := Color(0.03, 0.035, 0.045, 0.0 if i == 2 else dark)
		draw_polygon(PackedVector2Array([Vector2(xs[i], r.position.y), Vector2(xs[i + 1], r.position.y),
				Vector2(xs[i + 1], r.end.y), Vector2(xs[i], r.end.y)]), PackedColorArray([a, b, b, a]))


## Tagesuhr: der Ring ist der ganze Tag (warm = Tag, blau = Nacht), der helle Teil ist vergangen. Innen Sonne/Mond;
## roter Punkt bzw. roter Mond = Belagerung heute Nacht.
func _draw_dial(c: Vector2, r: float) -> void:
	draw_circle(c, r, Color(0.03, 0.035, 0.045, 0.9))
	var dusk: float = Config.work_share + Config.free_share
	var now := clampf(fortress.day_time / Config.day_length, 0.0, 1.0)
	for s in [[0.0, dusk, Color(0.88, 0.62, 0.3)], [dusk, 1.0, Color(0.5, 0.58, 0.85)]]:
		draw_arc(c, r - 2.5, -PI / 2.0 + TAU * s[0], -PI / 2.0 + TAU * s[1], 32, Color(s[2], 0.25), 3.5, true)
		if now > s[0]:
			draw_arc(c, r - 2.5, -PI / 2.0 + TAU * s[0], -PI / 2.0 + TAU * minf(now, s[1]), 32, s[2], 3.5, true)
	var n: float = Lights.night
	var blood: bool = siege != null and (siege.due() or siege.active)
	if n < 0.5:
		draw_circle(c, 8.5, Color(0.9, 0.66, 0.32, 1.0 - n), true, -1.0, true)
		if blood:
			draw_circle(c + Vector2(9, 8), 3.5, Color(0.85, 0.2, 0.14), true, -1.0, true)
	else:
		draw_circle(c, 10.0, Color(0.85, 0.26, 0.2, n) if blood else Color(0.8, 0.84, 0.95, n), true, -1.0, true)
		draw_circle(c + Vector2(5, -3), 8.5, Color(0.03, 0.035, 0.045, n), true, -1.0, true)


var _icons := {}
func _icon(id: String) -> Texture2D:
	if not _icons.has(id):
		var path: String = "res://assets/ui/waren/%s.svg" % ("knochen" if id == "holz" and Run.treeless() else id)
		_icons[id] = load(path) if ResourceLoader.exists(path) else null
	return _icons[id]


## Bilanz pro Tag aus dem Dorfgedächtnis: [hinein, hinaus]; [] solange es noch zu wenig weiß.
func _flow(id: String) -> Array:
	var l: RefCounted = fortress.ledger
	return [roundi(l.per_day_in(id)), roundi(l.per_day_out(id))] if l.ready() else []


var _best := int(preload("res://scripts/save_game.gd").erbe().get("best", 0))   # längster Lauf (Nächte)
var _details := 0.0        # Restzeit der aufgeklappten Einzelheiten
var _bar_rect := Rect2()
var top_end := 0.0          # Unterkante der oberen Leiste samt Einzelheiten (gate_button.gd, request_card.gd)
var _tap := Button.new()   # unsichtbar über der Leiste
var _t := 0.0
var _slot_flash := {}      # Feld-Nummer -> Restzeit des Aufblitzens
var _popups: Array = []    # [text, farbe, restzeit] – Skillname, der beim Auslösen aufsteigt
var _toasts: Array = []    # [text, restzeit] – kurze Meldungen in der Bildschirmmitte
const FLASH_TIME := 0.3
const POPUP_TIME := 0.7


func _ready() -> void:
	_front.set_anchors_preset(PRESET_FULL_RECT)
	_front.mouse_filter = MOUSE_FILTER_IGNORE
	_front.draw.connect(_draw_intro)
	add_child(_front)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("hud")
	_tap.flat = true
	_tap.focus_mode = Control.FOCUS_NONE
	_tap.add_to_group("touch_blockers")
	for st in ["normal", "hover", "pressed"]:
		_tap.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_tap.pressed.connect(func(): _details = DETAIL_TIME if _details <= 0.0 else 0.0)
	add_child(_tap)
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
const CHARGE_TIME := 0.8    # s volle Leiste lädt auf, Negativ zieht sich in den Helden
const SHOW_TIME := 0.85     # s nach dem Knall bis zu den Karten
var _inflight := 0          # EP, die noch als Glut fliegen (die Leiste zeigt sie erst bei Ankunft)
var _levels: Array[int] = []   # erreichte Stufen, die noch gefeiert werden
var _lv_t := -1.0           # >= 0: Aufstieg läuft, Sekunden seit Beginn der Aufladung
var _xp_rect := Rect2()
var _xp_glow := 0.0         # Leiste blitzt, wenn Glut ankommt
var _real_ms := 0


## Erfahrung, die noch als Glut zum Helden fliegt (ember_stream.gd): die Leiste zeigt sie erst bei der Ankunft.
func xp_sent(amount: int) -> void:
	_inflight += amount


func xp_arrived(amount: int) -> void:
	_inflight = maxi(_inflight - amount, 0)
	_xp_glow = 1.0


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
	if _lv_t < 0.0:
		if not FirstNight.shows("level"):
			return   # gefeiert wird erst am brennenden Feuer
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
			e.knockback(away.normalized() * 8.0)


## Rand des Negativs beim Aufladen (Anteil der Bildhöhe ab dem Helden; 2 = aus): zieht sich immer schneller in ihn hinein.
func invert_pull() -> float:
	if _lv_t < 0.0 or _lv_t >= CHARGE_TIME:
		return 2.0
	var c := _lv_t / CHARGE_TIME
	return 1.3 * (1.0 - c * c)


## Aufladen der Leiste, Lichtblitz und „Stufe N“ groß in der Mitte.
func _draw_level(font: Font) -> void:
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
	var at := Vector2((size.x - w) / 2.0, _big_y + 80.0)
	draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, Color(0.1, 0.03, 0.0, 0.85 * alpha))
	draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.8, 0.45, alpha))


## Name der Combo beim Einschlag (skills/combo.gd): springt auf, steht kurz, verglüht nach oben.
const COMBO_TIME := 1.3
var _combo_name := ""
var _combo_size := 76
var _combo_t := 0.0


func combo_shown(combo_name: String, minor: bool) -> void:
	_combo_name = combo_name
	_combo_size = 50 if minor else 76
	_combo_t = COMBO_TIME


func _draw_combo() -> void:
	if _combo_t <= 0.0 or not _intro.is_empty() or _lv_t >= 0.0:
		return
	var t := COMBO_TIME - _combo_t
	var font: Font = preload("res://assets/ui/fonts/Ashen.otf")
	var fs := int(_fit(font, _combo_name, _combo_size) * (1.0 + 0.5 * pow(clampf(1.0 - t / 0.16, 0.0, 1.0), 2.0)))
	var a := clampf(_combo_t / 0.45, 0.0, 1.0)
	var w := font.get_string_size(_combo_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := Vector2((size.x - w) / 2.0, _big_y + 66.0 - 26.0 * (1.0 - a))
	draw_string_outline(font, at, _combo_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 14, Color(0.06, 0.02, 0.0, 0.8 * a))
	draw_string(font, at, _combo_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			Color(1.0, 0.93, 0.82, a).lerp(Color(1.0, 0.52, 0.2, a), clampf(t / 0.5, 0.0, 1.0)))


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
	_intro = [name_txt, rank, 0.35 - Moments.BOSS_HIT]   # die Tafel schlägt mit dem Klang ein


## Eigene Lage, damit sie in großen Momenten stehen bleibt, wenn alles andere ausgeblendet ist (moments.gd).
var _front := Control.new()


func _draw_intro() -> void:
	var font := get_theme_default_font()
	if _intro.is_empty():
		return
	var t: float = _intro[2]
	var dark := clampf((t + Moments.BOSS_HIT - 0.35) / 1.2, 0.0, 1.0) * clampf((3.2 - t) / 0.6, 0.0, 1.0)
	for i in 10:   # Rand wird schwarz, von außen nach innen
		var g := (10 - i) * minf(size.x, size.y) * 0.022
		_front.draw_rect(Rect2(Vector2.ZERO, size).grow(-i * minf(size.x, size.y) * 0.022), Color(0, 0, 0, 0.09 * dark), false, g)
	var k := clampf((t - 0.45) / 0.35, 0.0, 1.0)
	if k <= 0.0:
		return
	var a := k * clampf((2.9 - t) / 0.45, 0.0, 1.0)
	var ez := 1.0 - pow(1.0 - k, 3.0)
	var y := _big_y
	var shift := (1.0 - ez) * size.x * 0.12 + (t - 0.8) * 14.0   # gleitet herein und driftet langsam weiter
	_front.draw_rect(Rect2(0, y, size.x, 118), Color(0.02, 0.015, 0.012, 0.8 * a))
	for e in [y, y + 118.0]:   # Glutkanten, zur Mitte hin heller
		var w := size.x * 0.7 * ez
		_front.draw_rect(Rect2(size.x / 2.0 - w / 2.0 + shift * 0.3, e - 1.0, w, 2.0), Color(1.0, 0.45, 0.12, 0.75 * a))
	var big: String = _intro[0]
	var fs := _fit(font, big, 60)
	var bw := font.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := Vector2((size.x - bw) / 2.0 + shift, y + 66.0)
	_front.draw_string(font, at, big, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.95, 0.9, 0.82, a))
	var small: String = str(_intro[1]).to_upper()
	var sw := font.get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	_front.draw_string(font, Vector2((size.x - sw) / 2.0 - shift * 0.5, y + 100.0), small, HORIZONTAL_ALIGNMENT_LEFT, -1, 20,
			Color(1.0, 0.5, 0.2, 0.9 * a))


## Beute (18.12.): Fund ruhig in der Bildmitte – klein die Art, groß der Name in seiner Farbe; blendet ein und aus.
var _found: Array = []             # [Art, Name, Farbe, Sekunden seit Beginn]


func found(what: String, name_txt: String, col: Color) -> void:
	_found = [what, name_txt, col, 0.0]


func _draw_found(font: Font) -> void:
	if _found.is_empty() or _big():
		return
	var t: float = _found[3]
	var a := clampf(t / 0.35, 0.0, 1.0) * clampf((3.2 - t) / 0.6, 0.0, 1.0)
	var col: Color = _found[2]
	var y := _big_y + 22.0 + 10.0 * (1.0 - clampf(t / 0.5, 0.0, 1.0))   # sinkt kaum merklich an seinen Platz
	var small: String = str(_found[0]).to_upper()
	var sw := font.get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2((size.x - sw) / 2.0, y), small, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.8, 0.76, 0.7, 0.8 * a))
	var big: String = _found[1]
	var fs := _fit(font, big, 56)
	var bw := font.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := Vector2((size.x - bw) / 2.0, y + 58.0)
	draw_string_outline(font, at, big, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, Color(0.05, 0.02, 0.01, 0.85 * a))
	draw_string(font, at, big, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col.lightened(0.5), a))
	var lw := bw * 0.6 * clampf(t / 0.6, 0.0, 1.0)   # dünne Linie darunter wächst aus der Mitte
	draw_line(Vector2(size.x / 2.0 - lw / 2.0, at.y + 16.0), Vector2(size.x / 2.0 + lw / 2.0, at.y + 16.0), Color(col, 0.6 * a), 2.0)


## Kampf (24.12., Max): Im oberen Viertel steht immer nur ein großer Schriftzug (Boss vor Stufe vor Combo vor Fund). Meldungen
## warten, bis der Kampf vorbei ist (now = Antwort auf einen Knopf, sofort); kurze verfallen nach WAIT_MAX, lange (ab 6 s) nicht.
const FIGHT_HOLD := 2.0   # s ohne sichtbaren Gegner, bis der Kampf als vorbei gilt
const WAIT_MAX := 20.0
var _fight_left := 0.0
var _look_t := 0.0
var _big_y := 0.0         # Oberkante für den großen Schriftzug, unter Leiste, Belagerung und Boss


func _fight_step(delta: float) -> void:
	_fight_left -= delta
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.25
		if player.is_alive() and player.combat.enemy_near():
			_fight_left = FIGHT_HOLD
	UiStyle.fight = move_toward(UiStyle.fight, 1.0 if _fight_left > 0.0 else 0.0, delta * 4.0)


## Schriftgröße, bei der txt zwischen die Symbole oben rechts und den linken Rand passt.
func _fit(font: Font, txt: String, fs: int) -> int:
	var room := UiStyle.column(size).size.x - 2.0 * TOPBAR_RIGHT - 16.0
	return mini(fs, int(fs * room / font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x))


## Steht gerade ein Schriftzug, der Vorrang vor einem Fund hat?
func _big() -> bool:
	return not _intro.is_empty() or _lv_t >= 0.0 or _combo_t > 0.0


func _toast_on(t: Array) -> bool:
	return t[2] or (_fight_left <= 0.0 and _found.is_empty() and not _big())


func toast(text: String, duration := 2.5, now := false) -> void:
	if not now and not FirstNight.shows("top"):
		return
	_toasts.append([text, duration, now, WAIT_MAX if duration < 6.0 else INF])
	if _toasts.size() > 4:
		_toasts.pop_front()


func _on_skill_fired(id: String, slot: int) -> void:
	_slot_flash[slot] = FLASH_TIME
	_popups.append([SkillData.DEFS[id]["name"] + "!", SkillData.color(id), POPUP_TIME])


func _process(delta: float) -> void:
	_t += delta
	_details = maxf(_details - delta, 0.0)
	_tap.position = _bar_rect.position
	_tap.size = _bar_rect.size
	_level_step()
	_bell_flash = maxf(_bell_flash - delta * 1.5, 0.0)
	_combo_t = maxf(_combo_t - delta, 0.0)
	for k in _slot_flash.keys():
		_slot_flash[k] -= delta
		if _slot_flash[k] <= 0.0:
			_slot_flash.erase(k)
	for p in _popups:
		p[2] -= delta
	_popups = _popups.filter(func(p): return p[2] > 0.0)
	for t in _toasts:
		t[1 if _toast_on(t) else 3] -= delta
	_toasts = _toasts.filter(func(t): return t[1] > 0.0 and t[3] > 0.0)
	_dt = delta
	if player:
		_fight_step(delta)
		_heal_step(delta)
	if not _intro.is_empty():
		_intro[2] += delta
		if _intro[2] > 3.3:
			_intro = []
	if not _found.is_empty() and not _big():
		_found[3] += delta
		if _found[3] > 3.2:
			_found = []
	queue_redraw()
	_front.queue_redraw()


func _draw() -> void:
	if player == null:
		return
	var font := get_theme_default_font()
	var col := UiStyle.column(size)
	var x := col.end.x - BAR_W - MARGIN
	var y := _draw_topbar(font) if FirstNight.shows("top") else 0.0
	_draw_player_bars(font)   # Leben, Wahn als Bogen links neben dem Helden
	# Stufe und Erfahrung stehen jetzt direkt über der Skill-Leiste (Wunsch Max)
	if not player.skill_bar.stash.is_empty():
		draw_string(font, Vector2(x, y + 22), "Stash: %d skill(s)" % player.skill_bar.stash.size(),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.85, 0.5, 0.9))
	_draw_pointers(font)
	var top := _draw_boss(font, _draw_siege(font))   # von oben nach unten gestapelt, nie übereinander
	_big_y = maxf(size.y * 0.14 + UiStyle.safe_top(get_viewport()), top + 20.0)
	_draw_toasts(font, top)
	if player.is_alive() and UiStyle.fight < 1.0:   # Band unter den Menü-Knöpfen (UiStyle.place_in_row)
		var row := range(5).filter(FirstNight.row)
		if not row.is_empty():
			_band(UiStyle.menu_row(size, row[0]).merge(UiStyle.menu_row(size, row[-1])), 0.72 * (1.0 - UiStyle.fight))
	if fortress.construction.placing == "" and FirstNight.shows("skills"):   # sonst liegen dort die Knöpfe zum Setzen
		_draw_skill_bar(font, player.skill_bar)
	_draw_combo()
	_draw_level(font)
	_draw_found(font)
	_draw_hurt(player.hurt_flash)
	if not player.is_alive():
		_draw_death(font)


## Lebensbogen (23.12., Max: erst um die Füße, jetzt „ähnlich gebogen links vom Spieler“): steht wie eine Klammer links
## neben dem Helden und füllt sich von unten, Schild weiß darüber. Außen fein der klare Verstand als Glutlinie; der Wahn
## frisst sie von oben violett auf.
const ARC_FROM := PI * 0.71   # links unten …
const ARC_TO := PI * 1.29     # … bis links oben
func _draw_player_bars(font: Font) -> void:
	if not player.is_alive():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var feet := cam.unproject_position(player.global_position)
	var h := maxf(feet.y - cam.unproject_position(player.global_position + Vector3(0, 2.0, 0)).y, 70.0)
	var mid := feet - Vector2(0, h * 0.5)
	var r := Vector2(0.68, 0.6) * h
	var w := maxf(h * 0.05, 4.5)
	# Leben + Schild: übersteigen sie zusammen das Maximum, wird der Bogen auf die Summe gestaucht (25. Chat)
	var sh: float = player.shield_left()
	var total: float = maxf(player.max_hp(), player.health + sh)
	var hf: float = player.health / total
	var hcol := Color(0.72, 0.17, 0.15)
	if player.health / player.max_hp() < 0.25:
		hcol = hcol.lerp(Color(1, 0.5, 0.4), 0.5 + 0.5 * sin(_t * 9.0))
	var sm := _smooth_frac("hero", hf)
	_arc(mid, r, -0.012, 1.012, w + 4.0, Color(0.36, 0.36, 0.38, 0.8))
	_arc(mid, r, -0.006, 1.006, w + 2.0, Color(0.03, 0.035, 0.045))
	if sm.y > sm.x:   # heller Rest nach Schaden
		_arc(mid, r, sm.x, sm.y, w, Color(0.85, 0.68, 0.56, 0.8))
	if hf > sm.x:     # Ziel beim Heilen
		_arc(mid, r, sm.x, hf, w, Color(hcol, 0.35))
	_arc(mid, r, 0.0, sm.x, w, hcol)
	if sh > 0.0:
		_arc(mid, r, hf, minf(hf + sh / total, 1.0), w, Color(0.88, 0.9, 0.92))
	for k in [0.25, 0.5, 0.75]:
		_arc(mid, r, k - 0.004, k + 0.004, w, Color(0.03, 0.035, 0.045, 0.75))
	if _heal[1] >= 1.0:   # Heilung zählt links neben dem Bogen hoch
		var ht := "+%d" % int(_heal[1])
		var ha := clampf(_heal[2] / 0.4, 0.0, 1.0)
		var at := mid + Vector2(-r.x - w * 4.0 - font.get_string_size(ht, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x, 8.0)
		draw_string_outline(font, at, ht, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 6, Color(0, 0, 0, 0.75 * ha))
		draw_string(font, at, ht, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.72, 0.85, 0.5, ha))
	# Verstand / Wahn
	var mad: Node = player.madness
	var mcol := Color(0.55, 0.36, 0.78)
	if mad.value >= 75.0:
		mcol = mcol.lerp(Color(0.86, 0.6, 1.0), 0.5 + 0.5 * sin(_t * 6.0))
	var clear: float = 1.0 - clampf(mad.value / 100.0, 0.0, 1.0)
	var ro := r + Vector2(1.0, 1.0) * (w * 1.55 + 2.0)
	var ow := maxf(w * 0.36, 2.0)
	_arc(mid, ro, 0.0, 1.0, ow + 2.0, Color(0.03, 0.035, 0.045, 0.7))
	_arc(mid, ro, 0.0, clear, ow, Color(0.86, 0.6, 0.31), Color(0.47, 0.43, 0.37))
	_arc(mid, ro, clear, 1.0, ow + 0.6, mcol)
	if player.carry_total() > 0 or not player.goods.is_empty() or (is_instance_valid(fortress.mule) and fortress.mule.total() > 0):
		_draw_carry(font, feet + Vector2(0, h * 0.16))


## Die Trage direkt unter den Füßen (23.12., Max: oben rechts unübersichtlich): Symbol und Menge je Ware, dann voll/Platz.
func _draw_carry(font: Font, top: Vector2) -> void:
	var load := {}
	for k in player.carry:
		load[Goods.LEGACY[k]] = load.get(Goods.LEGACY[k], 0) + player.carry[k]
	for g in player.goods:
		load[g] = load.get(g, 0) + player.goods[g]
	var parts := []   # [Symbol, Text]
	for g in load:
		if load[g] > 0:
			parts.append([_icon(g), str(load[g])])
	var n: int = player.carry_total()
	parts.append([null, "%d/%d" % [n, player.capacity()]])
	var mule = fortress.mule
	if is_instance_valid(mule) and mule.is_alive() and mule.total() > 0:
		parts.append([null, "Mule %d/%d" % [mule.total(), Config.mule_capacity]])
	var total := 0.0
	for p in parts:
		total += (30.0 if p[0] else 0.0) + font.get_string_size(p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 12.0
	_band(Rect2(top.x - total / 2.0 - 8.0, top.y, total + 10.0, 32.0))
	var x := top.x - total / 2.0
	for p in parts:
		if p[0]:
			draw_texture_rect(p[0], Rect2(x, top.y + 3.0, 26, 26), false)
			x += 30.0
		var c := Color(0.95, 0.92, 0.85) if p[0] else (Color(0.72, 0.68, 0.6) if n < player.capacity() else Color(1, 0.5, 0.3))
		draw_string(font, Vector2(x, top.y + 23.0), p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, c)
		x += font.get_string_size(p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 12.0


## Stück des Lebensbogens von f0 bis f1 (0 = unten, 1 = oben); col2: Farbe am Ende des ganzen Bogens (Verlauf).
func _arc(c: Vector2, r: Vector2, f0: float, f1: float, w: float, col: Color, col2 := col) -> void:
	if f1 - f0 < 0.001:
		return
	var n := maxi(int(48.0 * (f1 - f0)), 2)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in n + 1:
		var f := lerpf(f0, f1, float(i) / n)
		var a := lerpf(ARC_FROM, ARC_TO, f)
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
		cols.append(col.lerp(col2, f))
	draw_polyline_colors(pts, cols, w, true)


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
	var lines := ["The light leaves you …"]
	if not FirstNight.on():
		lines += ["%d seconds pass." % int(Config.death_time_loss), "You wake by the fire."]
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
	var y0 := UiStyle.bottom(size) - 360.0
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
			UiStyle.draw_knob(self, c, rad * 0.8, Color(1, 1, 1, 0.25))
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
			var ct := "%.1fs" % bar.cast_time(id)
			if SkillData.is_aura(id):
				ct = "Aura"
			if tex and bar.level_of(id) > 1:   # Stufe steht mit dem Zeichen unten statt im Namen
				ct = SkillData.ROMAN[bar.level_of(id)] + " · " + ct
			var cs := font.get_string_size(ct, HORIZONTAL_ALIGNMENT_CENTER, -1, 18)
			draw_string(font, r.position + Vector2((slot_w - cs.x) / 2.0, slot_h - 14), ct,
					HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.5))

	for i in n:   # Combos: Glutfaden von Feld zu Feld
		var next: Array = bar.combo_at(i)
		if next.is_empty():
			continue
		var low := Vector2(x0 + slot_w * 0.5, y0 + slot_h * 0.5 + slot_h * 0.56)
		var loaded: bool = bar.combo != null and bar.combo.key == next[0]
		UiStyle.draw_thread(self, low + Vector2(i * (slot_w + gap), 0), low + Vector2(next[1] * (slot_w + gap), 0), 26.0,
				0.6 - 0.36 * clampf(bar.combo_wait / Config.combo_every, 0.0, 1.0), loaded,
				bar.fraction() if loaded and bar.index == next[1] else 0.0, _t)

	# Marker: Dreieck über der Leiste
	var mx: float = x0 + bar.index * (slot_w + gap) + slot_w * (bar.fraction() if running else 0.0)
	var my := y0 - 14.0
	var mcol := Color(1, 0.85, 0.4) if running else Color(1, 1, 1, 0.3)
	draw_colored_polygon(PackedVector2Array([Vector2(mx - 11, my - 14), Vector2(mx + 11, my - 14),
			Vector2(mx, my + 2)]), mcol)
	draw_line(Vector2(mx, y0), Vector2(mx, y0 + slot_h), Color(mcol, 0.8 if running else 0.2), 3.0)

	# Skillname steigt beim Auslösen über der Leiste auf (dort steht sonst die Menü-Reihe)
	for p in _popups if UiStyle.fight >= 1.0 else []:
		var k: float = 1.0 - p[2] / POPUP_TIME
		var txt: String = p[0]
		var ps := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 34)
		draw_string_outline(font, Vector2((size.x - ps.x) / 2.0, y0 - 70 - k * 50), txt,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 8, Color(0, 0, 0, 1.0 - k))
		draw_string(font, Vector2((size.x - ps.x) / 2.0, y0 - 70 - k * 50), txt,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(p[1].lightened(0.3), 1.0 - k))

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
		draw_string(font, Vector2(x0, y0 + slot_h + 34), "Attack off" + (" – round button “Attack”" if UiStyle.is_phone() else ""),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.45))
	elif (not running or bar.waiting) and not FirstNight.on():
		draw_string(font, Vector2(x0, y0 + slot_h + 34), "Bar resting – no enemy in range",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.4))
	if not UiStyle.is_phone() and not FirstNight.on():   # am Handy steht das auf den runden Knöpfen
		var keys := "Attack: %s  [V]" % bar.mode_name()
		if player.combat.ult_unlocked():
			var cd: float = player.combat.ult_cooldown_left()
			keys += "     Daybreak%s  [U]" % (" in %d s" % ceili(cd) if cd > 0.0 else "")
		var kw := font.get_string_size(keys, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(font, Vector2((size.x - kw) / 2.0, size.y - 10.0), keys, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.45))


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
func _draw_toasts(font: Font, top: float) -> void:
	var y := maxf(size.y * 0.17 + UiStyle.safe_top(get_viewport()), top + 34.0)   # 60. Chat: höher und kleiner, der Held bleibt frei
	for t in _toasts.filter(_toast_on):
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


## Während der Belagerung: Torleben und verbleibende Angreifer (oben Mitte, unter dem Glocken-Knopf). Gibt die Unterkante zurück.
func _draw_siege(font: Font) -> float:
	if _bell_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.85, 0.6, 0.35 * _bell_flash))
	var y := maxf(296.0 + UiStyle.safe_top(get_viewport()), top_end + 114.0)
	if siege == null or not siege.active:
		return y - 36.0 if fortress and fortress.defense.bell_on else top_end + 8.0
	var gate: Node3D = siege.gate
	var w := 360.0
	var x := (size.x - w) / 2.0
	var title := "THE AVATAR'S STORM" if siege.avatar_storm() else "SIEGE"
	if siege.raiding:
		title = "THE CAMP IS BREACHED"
	title += " · %d attackers" % siege.attackers_left()
	var ts := font.get_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, -1, 28)
	draw_string(font, Vector2((size.x - ts.x) / 2.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 28,
			Color(1, 0.35, 0.25).lerp(Color(1, 0.8, 0.5), 0.5 + 0.5 * sin(_t * 5.0)))
	if siege.raiding:
		_draw_bar_at(font, x, y + 10, w, "They retreat in %d s" % ceili(siege.raid_left),
				siege.raid_left / maxf(Config.raid_time, 1.0), Color(0.8, 0.25, 0.2))
		var life: float = fortress.fire.life / 100.0   # 31.12.: geht es aus, ist der Lauf vorbei
		var sm := _smooth_frac("fire", life)
		y += 54.0
		_draw_bar_at(font, x, y + 10, w, "The fire  %d %%" % ceili(life * 100.0), sm.x,
				Color(1, 0.5, 0.15).lerp(Color(1, 0.15, 0.08), (0.5 + 0.5 * sin(_t * 9.0)) * (1.0 - life)), sm.y)
	else:
		_draw_bar_at(font, x, y + 10, w, "%s  %d / %d" % [gate.level_name(), ceili(gate.hp), int(gate.max_hp())],
				gate.hp / maxf(gate.max_hp(), 1.0), Color(0.75, 0.5, 0.3))
	return y + 62.0


## Lebensbalken des Bosses, sobald er kämpft, unter top. Gibt die Unterkante zurück.
func _draw_boss(font: Font, top: float) -> float:
	var boss: Node = null
	for b in get_tree().get_nodes_in_group("boss"):
		if b.is_engaged() and (boss == null or b.tier > boss.tier):   # Nacht-Boss vor dem Hauptmann
			boss = b
	if boss == null or not _intro.is_empty():   # die Tafel nennt ihn schon
		return top
	var col := UiStyle.column(size)
	var w := col.size.x - 40.0 - (TOPBAR_RIGHT + 16.0 if UiStyle.is_phone() else 40.0)   # Symbole oben rechts frei
	var y := top + 12.0
	var sm := _smooth_frac(boss.get_instance_id(), boss.hp / boss.max_hp)   # füllt sich beim Auftauchen auf
	_draw_bar_at(font, col.position.x + 40.0, y, w, boss.boss_name,
			sm.x, Color(0.55, 0.2, 0.85) if boss.tier == 5 else Color(0.7, 0.15, 0.2), sm.y)
	return y + 52.0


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
	if Lights.below:
		var g: Gruft = get_tree().get_first_node_in_group("gruft")
		for m in g.marks():
			_sign_or_pointer(font, cam, m[4].global_position + m[5], m[3], m[2])
		return
	if player.global_position.z > -11.0:
		return
	if FirstNight.on():   # dort zeigen die Hinweise den Weg
		return
	if siege and siege.raiding:
		_pointer(font, cam, fortress.fire.global_position, "The fire", Color(1, 0.35, 0.15))
		return
	var near := Gruft.open_near(player)
	if near != "":
		_pointer(font, cam, Dungeons.mouth(near), Dungeons.DEFS[near]["name"], UiStyle.BONE)
	_pointer(font, cam, Vector3(0, 0, -12), "Gate", UiStyle.BONE)


## Ziel in der Gruft: Name darüber, solange es im Bild ist, sonst ein Pfeil am Rand.
func _sign_or_pointer(font: Font, cam: Camera3D, world: Vector3, label: String, col: Color) -> void:
	_pointer(font, cam, world, label, col)
	var p := cam.unproject_position(world + Vector3(0, 2.9, 0))
	var at := p - Vector2(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x / 2.0, 14)
	draw_string_outline(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 8, Color(0, 0, 0, 0.8))
	draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, col)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-9, -6), p + Vector2(9, -6), p + Vector2(0, 5)]), col)


func _pointer(font: Font, cam: Camera3D, world: Vector3, label: String, col: Color) -> void:
	var p := cam.unproject_position(world)
	var colr := UiStyle.column(size)
	var inner := Rect2(Vector2(colr.position.x + 70, 230), Vector2(colr.size.x - 140, UiStyle.bottom(size) - 230 - 420))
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
