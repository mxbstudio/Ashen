## Werte-Menü: wichtige Spielwerte im Spiel mit − / + verändern und sofort ausprobieren.
## "Änderungen anzeigen" listet alles auf, was vom Standard abweicht – zum Abschreiben
## oder Kopieren, damit wir die Werte danach fest in config.gd übernehmen.
## Pausiert das Spiel, solange es offen ist. Gilt bis zum Schließen des Browsers
## (auch "Neu starten" behält die eingestellten Werte).
extends Control

@export var touch_controls: Control

const SoundPanel := preload("res://scripts/ui/sound_panel.gd")

## [Anzeigename, Wert in Config (oder "sfx"), Minimum, Maximum, Schritt, Hinweis]
## Einträge mit nur einem Text sind Überschriften.
const ENTRIES := [
	# 28. Chat (Wunsch Max): auf die wichtigsten ~40 Werte gekürzt – alle übrigen stehen weiter in config.gd.
	["View & Tech"],
	["Dark corners and film grain", "look_grade", 0, 1.5, 0.05, "0 = off"],
	["Film grain", "look_grain", 0, 2, 0.1, "only with dark corners"],
	["Impact (camera shake)", "impact", 0, 2, 0.1, "0 = off, 1 = normal"],
	["Blood", "blood", 0, 2, 0.25, "splatter on hits, pools under the dead; 0 = off"],
	["Camera width m (zoom)", "camera_width", 8, 32, 1, "also: two fingers, +/− or mouse wheel"],
	["Wall in front of the hero: opacity", "wall_fade_alpha", 0.05, 1, 0.05, "1 = never see-through (previously 0.18)"],
	["Readable on (1) / off (0)", "readable", 0, 1, 1, "little blur, more base light, calmer ground, rim light"],
	["Rim light on figures", "readable_rim", 0, 1.5, 0.05, "only with “Readable”"],
	["Brightness", "brightness", 0, 1, 0.05, "0 = as dark as up to #266, 1 = no darkness"],
	["Attackers visible s", "attacker_reveal", 0, 6, 0.5, "after a hit on the hero, also behind/in the dark"],
	["Shadows on (1) / off (0)", "shadows", 0, 1, 1, "Trees, rocks, buildings"],
	["Graphics: 3D resolution", "render_scale", 0.3, 1.0, 0.05, "less = more FPS, controls stay sharp"],
	["Cold mist", "look_haze", 0, 1, 0.1, "pale fog above ground; 0 = off"],
	["Figure shadows from fire m", "shadow_figure", 0, 0.5, 0.02, "hero and residents cast long shadows; 0 = off"],
	["Soft light edges", "light_fade", 0, 1.5, 0.1, "Light and sight circle fade out long; 0 = short like up to #423"],
	["Graphics: automatic resolution", "render_auto", 0, 1, 1, "1 = draw coarser briefly at low FPS"],
	["Graphics: light map m per point", "light_map_m", 0.05, 0.5, 0.05, "more = more FPS, softer shadows"],
	["PC controls: size", "ui_scale_pc", 0.4, 1.2, 0.1, "Phone: always 1"],
	["Volume dB", "sfx", -30, 6, 2, ""],
	["Hero"],
	["Move speed", "player_speed", 3.0, 10.0, 0.5, ""],
	["Reaping Strike damage", "sickle_damage", 4, 40, 1, ""],
	["Light Arrow damage", "bow_damage", 3, 30, 1, ""],
	["Lantern: burn time s", "lantern_burn_time", 60, 480, 20, ""],
	["Start & Supplies"],
	["Residents at start", "residents_start", 1, 12, 1, "after restart"],
	["Wood at start", "fire_wood_start", 5, 60, 5, "after restart"],
	["Wood reserve for the fire", "fire_wood_reserve", 0, 30, 1, "below this, nobody takes wood (previously 10)"],
	["Grain at start", "food_start", 5, 300, 5, "after restart"],
	["Fire: seconds per wood", "fire_seconds_per_wood", 5, 60, 5, ""],
	["Food: seconds per resident", "food_seconds_per_person", 60, 600, 30, ""],
	["Building: work per site (s)", "build_seconds", 10, 180, 5, ""],
	["Residents"],
	["New resident every … s", "survivor_interval", 60, 900, 30, ""],
	["Energy: s of work until empty", "energy_awake_seconds", 60, 900, 15, ""],
	["Mood: rate per s", "mood_rate", 0.02, 1.0, 0.02, ""],
	["Skill: faster per level", "skill_bonus", 0, 0.5, 0.05, ""],
	["Residents: health", "resident_hp", 5, 100, 5, ""],
	["Goods"],
	["Farm: growth until ripe (s)", "field_grow_seconds", 60, 1800, 60, ""],
	["Farm: grain per grid field", "field_yield", 1, 8, 1, ""],
	["Mushroom beds: s per mushroom", "mushroom_bed_seconds", 30, 300, 10, ""],
	["Residents: madness per mushroom eaten", "shroom_madness", 0, 30, 1, ""],
	["Cookfire: porridge per grain", "kitchen_porridge", 1, 4, 1, ""],
	["Bakery: s per bake", "bakery_seconds", 5, 120, 5, ""],
	["Bakery with mill: s per bake", "mill_bake_seconds", 5, 120, 5, ""],
	["Milk per cow per day", "milk_per_cow", 0, 10, 0.5, ""],
	["Eggs per hen per day", "eggs_per_hen", 0, 2, 0.1, ""],
	["Wool per sheep per day", "wool_per_sheep", 0, 4, 0.5, ""],
	["Stall slaughters: s per animal", "butcher_seconds", 10, 240, 10, ""],
	["Spoilage per day (meat, milk, fish)", "spoil_per_day", 0, 0.5, 0.02, "share"],
	["Variety: energy per level", "diet_energy", 0, 10, 1, ""],
	["Siege"],
	["First siege on night", "siege_first_night", 1, 20, 1, ""],
	["Attackers per siege", "siege_size", 4, 50, 2, ""],
	["Increase per siege", "siege_growth", 0, 20, 1, ""],
	["Enemies stronger per day (+)", "enemy_power_per_day", 0.0, 0.3, 0.01, "0,08 = +8 %"],
	["Enemy life: share of that growth", "enemy_life_share", 0.0, 1.0, 0.1, "damage always grows fully"],
	["The darkness learns: at most (+)", "dread_max", 0.0, 4.0, 0.25, "0 = never adapts to the village; from night 6"],
	["A second wave turns the night: chance", "turn_chance", 0, 1, 0.05, "from night 8, only if the gate held well"],
	["The Gravecaller comes: chance", "gravecaller_chance", 0, 1, 0.05, "from night 8, never with a boss"],
	["Breach: residents who may die", "raid_deaths", 0, 1, 0.05, "share of the village, the rest barricade themselves"],
	["The world is unmade: from night", "unmake_from", 0, 20, 1, "0 = never; a place falls every other night"],
	["The world is unmade: every … nights", "unmake_every", 1, 10, 1, ""],
	["The Keeper in the ruin: health on night 5", "keeper_hp", 100, 3000, 50, "+100 per night"],
	["The Keeper in the ruin: damage", "keeper_damage", 4, 80, 2, ""],
	["Max enemies at once", "max_enemies", 4, 30, 2, "Performance!"],
	["Rune bearers from night", "elite_night", 2, 20, 1, "enemies with a rune and its power; not on horde nights"],
	["Horde: Crawlers per wave", "horde_max", 50, 500, 50, "Performance! From the next horde night"],
	["Horde every night on (1) / off (0)", "horde_always", 0, 1, 1, "to try it out; not on boss nights"],
	["Gate health", "gate_health", 50, 600, 25, "from the next repair"],
	["Avatar every … nights", "avatar_every", 2, 60, 1, ""],
	["Fire: % lost per second when trodden", "fire_tread_max", 0, 10, 0.5, "with 4 or more intruders in it"],
	["Boss every … nights", "boss_night_every", 0, 25, 1, "0 = none"],
	["Ash rain: chance per day", "rain_chance", 0, 1, 0.05, "from day 3, not on boss nights"],
	["Ash rain: more attackers", "rain_more", 0, 1, 0.05, "0,3 = +30 %"],
	["Ashcatcher: s per emptying", "ashcatch_seconds", 10, 120, 5, ""],
	["Legacy: ash per night", "erbe_per_night", 0, 20, 1, ""],
	["Night boss: health", "siege_boss_hp", 200, 5000, 100, "first boss"],
	["Small boss: health", "miniboss_hp", 100, 2000, 50, "first"],
	["Pack Leader: talisman chance", "loot_mini_chance", 0, 1, 0.05, "a rune always drops"],
	["Night boss: talisman chance", "loot_boss_chance", 0, 1, 0.05, "a rune always drops"],
	["Runes: strength", "rune_damage", 0, 3, 0.1, "1.2 = as measured"],
	["Runes: embers to awaken", "rune_wake", 1, 60, 1, "1 per weak enemy"],
	["Sight"],
	["Darkness at night", "darkness_night", 0, 1, 0.02, "1 = black"],
	["Fully visible in the dark up to m", "sight_near", 0, 10, 0.5, ""],
	["Day: bright field of view", "day_glow", 0, 1.5, 0.1, "1 = like Daybreak, 0 = off"],
]

var _box: VBoxContainer
var _value_labels := {}
var _changes_label: Label
var _menu_button: Button
var _save_button: Button             # „Speichern“ oben rechts (55. Chat, Wunsch Max)
var _main_button: Button            # „Menu“ = zum Hauptmenü


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("touch_blockers")
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.9)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 24
	scroll.offset_right = -24
	UiStyle.keep_in_column(scroll, 24)
	scroll.offset_top = 60
	scroll.offset_bottom = -150
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_box)
	_box.add_child(UiStyle.label("Adjust Values", 40, Color(1, 0.8, 0.45)))
	_box.add_child(UiStyle.label("Change with − / +, then “Close” and try it out.", 22, Color(1, 1, 1, 0.6)))
	_switch("power_save", "Graphics: Battery Saver  (30 FPS, cooler phone)", "Graphics: Full Glory  (same look, sharper, full frame rate)")   # 21.12.
	_switch("reflections", "Reflections: On  (real, more work for the phone)", "Reflections: Off  (simple glow on wet ground)")   # 2.1.
	_switch("perf_card", "Measure frame rate: On  (card after each siege)", "Measure frame rate: Off")   # 31.12.
	for e in ENTRIES:
		if e.size() == 1:
			var h := UiStyle.label(e[0], 30, Color(1, 0.75, 0.4))
			h.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			_box.add_child(h)
		else:
			_box.add_child(_row(e))
	var show := UiStyle.button("Show / copy changes", Color(0.5, 0.7, 1.0), 24, Vector2(0, 80))
	show.pressed.connect(_show_changes)
	_box.add_child(show)
	_changes_label = UiStyle.label("", 22, Color(0.8, 0.9, 1.0))
	_box.add_child(_changes_label)
	var reset := UiStyle.button("Reset all to default", Color(0.7, 0.7, 0.7), 24, Vector2(0, 80))
	reset.pressed.connect(_reset_all)
	_box.add_child(reset)
	UiStyle.pass_touch(_box)
	UiStyle.foot(self, close)
	# kleiner Knopf oben rechts zum Öffnen (über der Rohstoff-Leiste, dreizehnter Chat)
	_menu_button = UiStyle.icon_button("values")
	_menu_button.pressed.connect(open)
	add_sibling.call_deferred(_menu_button)
	# Klang-Menü (vierzehnter Chat) – eigener Knopf „Klänge“ links daneben
	var sounds := Control.new()
	sounds.set_script(SoundPanel)
	sounds.name = "Sounds"
	sounds.touch_controls = touch_controls
	add_sibling.call_deferred(sounds)
	_save_button = UiStyle.icon_button("save")
	_save_button.pressed.connect(func(): get_tree().call_group("save", "manual_save"))
	add_sibling.call_deferred(_save_button)
	_main_button = UiStyle.icon_button("menu")
	_main_button.pressed.connect(func(): get_tree().call_group("main_menu", "open_from_game"))
	add_sibling.call_deferred(_main_button)


func _process(_delta: float) -> void:
	UiStyle.place_corner(_menu_button, 1)
	UiStyle.place_corner(_save_button, 2)
	UiStyle.place_corner(_main_button, 3)


## Breiter Knopf, der einen Wert an- und ausschaltet.
func _switch(key: String, on: String, off: String) -> void:
	var b := UiStyle.button(on if Config.get(key) else off, Color(1.0, 0.75, 0.4), 26, Vector2(0, 80))
	b.pressed.connect(func():
		Config.set(key, not Config.get(key))
		Config.keep_as_default(key)
		b.text = on if Config.get(key) else off)
	_box.add_child(b)


func _row(e: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name := UiStyle.label(e[0] + ("\n(%s)" % e[5] if e[5] != "" else ""), 22)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name)
	var minus := UiStyle.button("−", Color(1, 0.6, 0.4), 34, Vector2(80, 70))
	minus.pressed.connect(_step.bind(e, -1))
	row.add_child(minus)
	var val := UiStyle.label(_fmt(_read_value(e[1])), 26, Color(1, 0.9, 0.6))
	val.custom_minimum_size = Vector2(110, 0)
	row.add_child(val)
	_value_labels[e[1]] = val
	var plus := UiStyle.button("+", Color(0.5, 0.9, 0.5), 34, Vector2(80, 70))
	plus.pressed.connect(_step.bind(e, 1))
	row.add_child(plus)
	return row


func _read_value(key: String) -> float:
	return Sfx.volume_db if key == "sfx" else float(Config.get(key))


func _write_value(key: String, v: float) -> void:
	if key == "sfx":
		Sfx.volume_db = v
		Sfx.play("pickup", 0.0, 0.0)
		return
	var old = Config.get(key)
	if typeof(old) == TYPE_BOOL:
		Config.set(key, v > 0.5)
	else:
		Config.set(key, int(v) if typeof(old) == TYPE_INT else v)
	Config.keep_as_default(key)


func _fmt(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v


func _step(e: Array, dir: int) -> void:
	var v := clampf(_read_value(e[1]) + e[4] * dir, e[2], e[3])
	_write_value(e[1], v)
	_value_labels[e[1]].text = _fmt(_read_value(e[1]))
	_changes_label.text = ""


func open() -> void:
	touch_controls.reset()
	get_tree().paused = true
	visible = true
	for e in ENTRIES:
		if e.size() > 1:
			_value_labels[e[1]].text = _fmt(_read_value(e[1]))


func close() -> void:
	visible = false
	get_tree().paused = false
	Config.save_settings({"sfx": Sfx.volume_db})   # Werte im Browser merken


## Alles auflisten, was vom ursprünglichen Standard abweicht.
func _show_changes() -> void:
	var lines := []
	for e in ENTRIES:
		if e.size() == 1:
			continue
		var now := _read_value(e[1])
		var orig: float = -6.0 if e[1] == "sfx" else float(Config.original(e[1]))
		if not is_equal_approx(now, orig):
			lines.append("%s: %s → %s" % [e[0], _fmt(orig), _fmt(now)])
	var text := "No changes." if lines.is_empty() else "\n".join(lines)
	_changes_label.text = text.replace("→", "->")
	DisplayServer.clipboard_set("Ashen values:\n" + text)
	if not lines.is_empty():
		_changes_label.text += "\n(copied to clipboard)"


func _reset_all() -> void:
	for e in ENTRIES:
		if e.size() == 1:
			continue
		if e[1] == "sfx":
			Sfx.volume_db = -6.0
		else:
			Config.set(e[1], Config.original(e[1]))
			Config.keep_as_default(e[1])
		_value_labels[e[1]].text = _fmt(_read_value(e[1]))
	_changes_label.text = "Reset to default."
	Config.save_settings()
