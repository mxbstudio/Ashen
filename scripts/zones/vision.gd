## Vision am Dorffeuer (31.12.): 20 Sekunden lang ist der Held, was ein Build aus ihm machen kann, in einem Saal unter der Asche.
## Kostet nichts und lässt nichts zurück: Held, Zählwerk und Chronik werden vorher gemerkt und danach zurückgelegt (JSON wie im
## Spielstand). Seine Gegner („dream“) geben weder Glut noch Beute.
class_name Vision
extends Node3D

const DEEP := Vector3(0, 0, -3400)
const SECS := 20.0
const WAVES := [["crawler", "crawler", "crawler", "crawler", "crawler", "crawler", "crawler", "crawler", "lost", "lost"],
	["crawler", "crawler", "crawler", "crawler", "crawler", "crawler", "lost", "lost", "lost", "shieldbearer"],
	["crawler", "crawler", "crawler", "crawler", "crawler", "crawler", "crawler", "crawler", "lost", "lost", "lost", "lost"]]

var _build := ""
var _hero: Node3D
var _was := {}
var _left := SECS
var _bau: GruftBau
var _wave := 0
var _next := 0.6
var _veil := ColorRect.new()
var _clock: Label
var _over := false


## Warum gerade nicht? ("" = geht)
static func blocker(hero: Node3D) -> String:
	var siege: Node = hero.get_tree().get_first_node_in_group("siege")
	if siege.active or siege.warning_active() or siege.fortress.phase() == "night":
		return "The fire shows nothing while the night is near"
	return "" if hero.is_alive() and not Lights.below and not FirstNight.on() else "Not here"


static func begin(hero: Node3D, build: String) -> void:
	var v := Vision.new()
	v._hero = hero
	v._build = build
	hero.get_parent().add_child(v)


func _ready() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 20
	add_child(cl)
	var d: Dictionary = BuildData.DEFS[_build]
	_clock = UiStyle.label("", 30, AshFx.BONE)
	_clock.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_clock.offset_top = 130
	_clock.offset_bottom = 170
	cl.add_child(_clock)
	var how := UiStyle.label("%s\n%s" % [d["name"], d["how"]], 24, Color(1, 0.86, 0.68))
	how.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	how.offset_left = 40
	how.offset_right = -40
	how.offset_top = 176
	how.offset_bottom = 290
	cl.add_child(how)
	how.create_tween().tween_property(how, "modulate:a", 0.0, 1.0).set_delay(8.0)
	_veil.color = Color(0, 0, 0, 0)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(_veil)
	set_physics_process(false)
	_dark(_enter)


func _dark(what: Callable) -> void:
	var tw := create_tween()
	tw.tween_property(_veil, "color:a", 1.0, 0.35)
	tw.tween_callback(what)
	tw.tween_interval(0.25)
	tw.tween_property(_veil, "color:a", 0.0, 0.6)


func _enter() -> void:
	var save: Node = get_tree().get_first_node_in_group("save")
	_was = JSON.parse_string(JSON.stringify({"player": save._collect()["player"], "stats": Run.stats, "book": Chronicle.book}))
	_clear()
	Lights.below = true
	get_parent().get_node("World").visible = false
	position = DEEP
	_bau = GruftBau.new(self, 1, 0, false, ["field"])
	_hero.global_position = DEEP
	_hero.velocity = Vector3.ZERO
	_become()
	Sfx.play("omen", -6.0, 0.0)
	set_physics_process(true)


## Alles, was der Build am Ende hat.
func _become() -> void:
	var d: Dictionary = BuildData.DEFS[_build]
	var bar: Node = _hero.skill_bar
	bar.slots.assign(d["bar"])
	for s in d["bar"]:
		bar.levels[s] = Config.max_skill_level
		if SkillData.BRANCHES.has(s) and not bar.branches.has(s):
			bar.branches[s] = "a"
	for i in 3:
		_hero.runes._socket(i, d["staff"][i], Config.rune_wake)
	_hero.talismans.assign([d["charm"], d["second"]])
	_hero.equipped.assign(_hero.talismans)
	_hero.gear = {"waffe": true}
	var a := {}
	for z in ArmorData.ZONES:
		a[z] = {"lin": d["armor"][1], "sh": d["armor"][0], "q": 2}
	_hero.set_armor(a)
	_hero.level = maxi(_hero.level, 20)
	_hero.madness.value = 0.0
	var b: Builds = _hero.builds
	b.lent = _build
	b.blade = _build
	b.lifted = [_build + ":charm", _build + ":blade"]
	_hero.health = _hero.max_hp()
	_hero.lantern.fuel = _hero.lantern_max()
	bar.reset_cycle()


func _physics_process(delta: float) -> void:
	_left -= delta
	_clock.text = "%d" % maxi(ceili(_left), 0)
	_hero.health = maxf(_hero.health, _hero.max_hp() * 0.7)   # hier stirbt er nicht (ein Schwall nimmt höchstens burst_cap)
	_bau.path_mat.set_shader_parameter("hero", _hero.global_position - DEEP)
	_next -= delta
	if _next <= 0.0 and _wave < WAVES.size() and _left > 4.0:
		_next = 5.5
		_spawn(WAVES[_wave])
		_wave += 1
	if not _over and (_left <= 0.0 or get_tree().get_first_node_in_group("siege").active):
		_over = true
		_dark(_leave)


func _spawn(kinds: Array) -> void:
	var from := randf() * TAU
	for i in kinds.size():
		var e: EnemyBase = Gruft.FOES[kinds[i]].new()
		e.player = _hero
		e.set_meta("gruft", true)
		e.set_meta("dream", true)
		e.hp_scale = 2.0
		get_parent().get_node("Enemies").add_child(e)
		e.xp = 0
		e.global_position = DEEP + Vector3.RIGHT.rotated(Vector3.UP, from + TAU * i / kinds.size()) * randf_range(8.0, 10.5)
		e.rise()


func _leave() -> void:
	set_physics_process(false)
	_clear()
	_hero.builds.lent = ""
	Lights.below = false
	get_parent().get_node("World").visible = true
	Run.stats = _was["stats"]
	Chronicle.book = _was["book"]
	get_tree().get_first_node_in_group("save")._apply_player(_was["player"])
	_hero.velocity = Vector3.ZERO
	_hero.skill_bar.reset_cycle()
	get_tree().call_group("hud", "toast", "The vision fades. The fire will show it again.", 4.0)
	visible = false
	get_tree().create_timer(1.2).timeout.connect(queue_free)


## Räumt auf, was die Builds hinterlassen haben, und alle Gegner der Vision.
func _clear() -> void:
	for p in _hero.builds.powers.values():
		p.clear()
	for e in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("converts"):
		if e.has_meta("dream") or e.is_in_group("converts") and is_inf(e._convert_t):
			e.queue_free()
