## Klänge (Autoload "Sfx"). Aufruf überall: Sfx.play("bell")
## Vierzehnter Chat: Zu jedem Klang gibt es bis zu drei Kandidaten aus Splice (sounds/<name>_<n>.ogg)
## und den alten, im Code erzeugten Platzhalter („Alt“). Im Klang-Menü wählt Max je Klang einen aus und
## stellt die Lautstärke ein – gespeichert in user://mauer_klaenge.json (eigene Datei, damit das Werte-Menü
## sie nicht überschreibt). Quellen der Dateien: sounds/QUELLEN.md.
## Im Browser startet der Ton erst nach der ersten Berührung (Regel der Browser).
## Räumlich: Sfx.play_at("call", ort) – leiser mit der Entfernung zum Hüter, links/rechts verteilt,
## die Festungsmauer dämpft (drinnen hört man draußen kaum und umgekehrt). Zu weit weg: gar nicht.
extends Node

const RATE := 22050
const VOICES := 10
const FireScript := preload("res://scripts/fire.gd")
const CHOICE_PATH := "user://mauer_klaenge3.json"   # 25. Chat: neue Datei – Max' Auswahl (auch der 16 neuen Klänge) ist jetzt Standard
const MAX_CANDIDATES := 3

## [Schlüssel, Anzeigename, wofür, Standard-Kandidat (0 = Alt), Standard-Lautstärke dB]
const SOUNDS := [
	["bell", "Bell", "Alarm: siege begins, boss appears", 1, -2.0],
	["omen", "Rumble", "Omens, madness, boss call, skill “Rift”", 1, -4.0],
	["hit", "Hit", "A blow strikes an enemy", 1, -12.0],
	["swing", "Swing", "Hero's sword/sickle strike", 1, -12.0],
	["shoot", "Shot", "Arrow from hero and residents", 1, -14.0],
	["hurt", "Pain", "Hero is hit", 1, -7.0],
	["slam", "Impact", "heavy blow (boss, Lost, skill)", 1, -6.0],
	["gate", "Wood knock", "Gate, enemies at the gate, building finished, construction", 1, -10.0],
	["pickup", "Pick up", "Gathering, refilling torches, changing values", 1, -10.0],
	["levelup", "Level up", "Level, house upgraded", 1, -11.0],
	["death", "Death", "Hero dies, torch goes out", 1, -12.0],
	["ignite", "Ignite", "Fire/torch lit, fire skill", 1, -10.0],
	["call", "Call", "Bowyer calls “Bows ready!”", 1, -7.0],
	# 21. Chat: neue Klänge (Splice; solange die Dateien fehlen, läuft der erzeugte Ersatz „Alt“)
	["chop", "Chopping", "Felling trees (hero and residents)", 1, -10.0],
	["creak", "Creaking trunk", "A felled tree starts to tip over", 1, -8.0],
	["timber", "Tree crash", "A felled tree hits the ground", 1, -4.0],
	["pick", "Pickaxe", "Mining stone (hero and residents)", 1, -14.0],
	["hammer", "Hammering", "Construction site: building in progress", 1, -10.0],
	["dig", "Shovel", "Gravedigger buries the dead", 1, -16.0],
	["step", "Footsteps", "Hero's footsteps", 1, -28.0],
	["crow", "Crow", "Ash crows fly into the village", 1, -12.0],
	["wind", "Night wind", "quiet in the background, louder at night and outside", 1, -24.0],
	# 22. Chat: Tiere, Bewohner, Musik, Umgebung (Splice). Bei Schleifen und Musik heißt „Alt“ = aus.
	["cow", "Cow", "Cattle moo now and then (stall, grove)", 1, -18.0],
	["sheep", "Sheep", "Sheep bleat now and then", 1, -14.0],
	["hen", "Chicken", "Chickens cluck now and then", 1, -16.0],
	["pig", "Pig", "Pigs grunt now and then", 1, -14.0],
	["murmur", "Murmur", "Residents chatting in their free time", 1, -20.0],
	["laugh", "Laughter", "Residents laugh (tavern, feast, free time)", 1, -12.0],
	["scream", "Scream", "A resident flees from enemies", 1, -10.0],
	["splash", "Splash", "Fisher catches a fish", 1, -10.0],
	["stream", "Brook", "Loop: babbling near the brook", 1, -12.0],
	["crackle", "Fire crackle", "Loop: near fires and torches", 1, -12.0],
	["musicday", "Music (day)", "quiet music by day (Old = off)", 1, -28.0],
	["musicnight", "Music (night)", "grim music at night and during sieges (Old = off)", 1, -22.0],
	# 25. Chat: 16 neue Klänge (Splice; Kandidat 1 = Claudes Favorit nach Beschreibung). „Alt“ = still bzw. erzeugt.
	["horn", "War horn", "a war band sets out for the siege", 1, -8.0],
	# 31.12.: Lagen über Max' „The Wall“ (f-Moll, 85 BPM, gleich lang) – wachsen mit der Horde, siehe _music_step
	["musicpulse", "Music: pulse", "First layer: enemies near, siege begins (Old = off)", 1, -13.0],
	["musicmarch", "Music: march", "Second layer: a horde at the gate, a war band approaching (Old = off)", 1, -13.0],
	["musicstorm", "Music: storm", "Third layer: boss, great horde, fallen gate (Old = off)", 1, -12.0],
	["stingboss", "Moment: boss", "A boss steps out of the dark", 1, -3.0],
	["stinggate", "Moment: gate", "The gate falls", 1, -3.0],
	["stingdawn", "Moment: dawn", "First light after a held night", 1, -5.0],
	["dust", "To ash", "Enemy dies and crumbles", 1, -18.0],
	["sling", "Sling", "Slinger hurls a stone", 1, -14.0],
	["roar", "Boss roar", "Boss appears, boss summons Crawlers", 1, -4.0],
	["shimmer", "Blessing", "Bulwark, Laying of Hands, Last Stand, Torchbearer", 1, -10.0],
	["chain", "Chain", "Chain Hook", 1, -8.0],
	["blast", "Ember blast", "Ember Seeds, Ash Storm, pitch trench catches fire", 1, -10.0],
	["choir", "Choir", "Daybreak (Ultimate)", 1, -8.0],
	["anvil", "Anvil", "the smithy at work", 1, -14.0],
	["rooster", "Rooster", "day breaks", 1, -16.0],
	["chime", "Combo notes", "three rising notes before a combo lands", 1, -11.0],
	["toll", "Combo strike", "a combo lands", 1, -4.0],
	["howl", "Howl", "now and then at night, far off in the dark", 1, -20.0],
]
const MUSIC := ["musicday", "musicnight", "musicpulse", "musicmarch", "musicstorm"]   # laufen auf den Taktschlag gleich
const LOOPS := ["wind", "stream", "crackle"] + MUSIC   # laufen als Schleife

var volume_db := -6.0
var _streams := {}
var _synth := {}                    # alte, im Code erzeugte Klänge („Alt“)
var _candidates := {}               # Schlüssel → Array der geladenen Splice-Klänge (Index 0 = Kandidat 1)
var _pick := {}                     # Schlüssel → gewählter Kandidat (0 = Alt)
var _gain := {}                     # Schlüssel → eigene Lautstärke in dB
var _players: Array[AudioStreamPlayer] = []
var _preview: AudioStreamPlayer
var _ambient: AudioStreamPlayer     # 21. Chat: Nachtwind als Schleife im Hintergrund
var _ambient_src: AudioStream
var _loop_players := {}             # 22. Chat: Schlüssel → Player (Musik 2D, Bach/Feuer 3D)
var _loop_src := {}                 # Schlüssel → zuletzt gesetzte Quelle (damit nur bei Wechsel neu gestartet wird)
var _loop_scan := 0.0
var _howl_t := 60.0                 # 25. Chat: nächstes fernes Heulen
var _fire_pos = null                # nächstes Feuer (Vector3) oder null
var _fire_db := 0.0
var _last := {}                     # gegen zu viele gleiche Klänge auf einmal
var _next := 0
const VOICES_3D := 12
const HEAR_RANGE := 34.0           # m – weiter weg hört man nichts
const WALL_DAMP := 14.0            # dB leiser, wenn die Festungsmauer dazwischen ist
var _players3d: Array[AudioStreamPlayer3D] = []
var _next3d := 0
var _listener: AudioListener3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	volume_db = float(Config.saved_setting("sfx", volume_db))   # im Werte-Menü gemerkte Lautstärke
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	for i in VOICES_3D:
		var p3 := AudioStreamPlayer3D.new()
		p3.unit_size = 7.0
		p3.max_distance = HEAR_RANGE
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.panning_strength = 0.7
		add_child(p3)
		_players3d.append(p3)
	_listener = AudioListener3D.new()
	add_child(_listener)
	_preview = AudioStreamPlayer.new()
	add_child(_preview)
	_synth["bell"] = _bell()
	_synth["omen"] = _rumble()
	_synth["hit"] = _noise_hit(0.07, 0.5)
	_synth["swing"] = _whoosh(0.16)
	_synth["shoot"] = _twang()
	_synth["hurt"] = _thump(0.18, 110.0, 0.9)
	_synth["slam"] = _thump(0.4, 60.0, 1.0)
	_synth["gate"] = _thump(0.12, 80.0, 0.5)
	_synth["pickup"] = _chirp(0.09, 600.0, 900.0)
	_synth["levelup"] = _arpeggio([523.0, 659.0, 784.0, 1047.0])
	_synth["death"] = _arpeggio([392.0, 330.0, 262.0, 196.0], 0.18)
	_synth["ignite"] = _whoosh(0.5)
	_synth["call"] = _arpeggio([587.0, 784.0, 587.0], 0.13)   # Ruf des Bogners
	_synth["chop"] = _thump(0.09, 150.0, 0.6)
	_synth["creak"] = _creak()
	_synth["timber"] = _timber()
	_synth["pick"] = _chirp(0.05, 2200.0, 1800.0)
	_synth["hammer"] = _noise_hit(0.05, 0.35)
	_synth["dig"] = _whoosh(0.22)
	_synth["step"] = _thump(0.05, 90.0, 0.25)
	_synth["crow"] = _chirp(0.25, 760.0, 520.0)
	_synth["wind"] = _wind_loop()
	_synth["cow"] = _thump(0.6, 120.0, 0.5)
	_synth["sheep"] = _chirp(0.35, 420.0, 380.0)
	_synth["hen"] = _chirp(0.12, 900.0, 700.0)
	_synth["pig"] = _thump(0.2, 140.0, 0.6)
	_synth["murmur"] = _silence()
	_synth["laugh"] = _arpeggio([330.0, 300.0, 280.0], 0.09)
	_synth["scream"] = _chirp(0.35, 700.0, 500.0)
	_synth["splash"] = _noise_hit(0.15, 0.5)
	for k in ["stream", "crackle", "musicday", "musicnight"]:
		_synth[k] = _silence()   # „Alt“ = aus
	# 25. Chat: „Alt“ für die neuen Klänge – einfache erzeugte Ersatzklänge, sonst still
	_synth["horn"] = _rumble()
	_synth["dust"] = _whoosh(0.3)
	_synth["sling"] = _whoosh(0.12)
	_synth["roar"] = _rumble()
	_synth["shimmer"] = _chirp(0.09, 600.0, 900.0)
	_synth["chain"] = _noise_hit(0.1, 0.4)
	_synth["blast"] = _whoosh(0.5)
	_synth["choir"] = _arpeggio([523.0, 659.0, 784.0, 1047.0])
	_synth["chime"] = _strike_tone(KEY_F, 1.0, 4.5)
	_synth["toll"] = _strike_tone(KEY_F * 0.5, 2.4, 2.0)
	_synth["anvil"] = _chirp(0.05, 2200.0, 1800.0)
	for e in SOUNDS:
		if not _synth.has(e[0]):
			_synth[e[0]] = _silence()
	_ambient = AudioStreamPlayer.new()
	add_child(_ambient)
	for k in MUSIC:
		var mp := AudioStreamPlayer.new()
		add_child(mp)
		_loop_players[k] = mp
	for k in ["stream", "crackle"]:
		var lp := AudioStreamPlayer3D.new()
		lp.unit_size = 4.0
		lp.max_distance = 18.0
		lp.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		lp.panning_strength = 0.6
		add_child(lp)
		_loop_players[k] = lp
	_load_candidates()
	_load_choices()


# --- Klang-Auswahl (Klang-Menü) -----------------------------------------------

func _load_candidates() -> void:
	for e in SOUNDS:
		var list := []
		for i in range(1, MAX_CANDIDATES + 1):
			var path := "res://sounds/%s_%d.ogg" % [e[0], i]
			if ResourceLoader.exists(path):
				var st = load(path)
				if st is AudioStream:
					list.append(st)
		_candidates[e[0]] = list


func _load_choices() -> void:
	var saved := {}
	if FileAccess.file_exists(CHOICE_PATH):
		var f := FileAccess.open(CHOICE_PATH, FileAccess.READ)
		if f:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				saved = d
	for e in SOUNDS:
		var s: Dictionary = saved.get(e[0], {}) if saved.get(e[0]) is Dictionary else {}
		_pick[e[0]] = int(s.get("pick", e[3]))
		_gain[e[0]] = float(s.get("db", e[4]))
		_apply(e[0])


func _apply(key: String) -> void:
	var list: Array = _candidates.get(key, [])
	var i: int = _pick.get(key, 0)
	if i < 0 or i > list.size():
		i = 0 if list.is_empty() else 1
		_pick[key] = i
	_streams[key] = list[i - 1] if i > 0 else _synth[key]


func save_choices() -> void:
	var d := {}
	for e in SOUNDS:
		d[e[0]] = {"pick": _pick[e[0]], "db": _gain[e[0]]}
	var f := FileAccess.open(CHOICE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
		f.close()


## Wie viele Splice-Kandidaten es für diesen Klang gibt.
func candidate_count(key: String) -> int:
	return (_candidates.get(key, []) as Array).size()


func picked(key: String) -> int:
	return _pick.get(key, 0)


func gain(key: String) -> float:
	return _gain.get(key, 0.0)


func choose(key: String, i: int) -> void:
	_pick[key] = i
	_apply(key)


func set_gain(key: String, db: float) -> void:
	_gain[key] = db


## Auf Standard zurück (Kandidat und Lautstärke wie in SOUNDS).
func reset_choice(key: String) -> void:
	for e in SOUNDS:
		if e[0] == key:
			_pick[key] = e[3]
			_gain[key] = e[4]
			_apply(key)


## Im Menü anhören: eigener Kanal, ohne Tonhöhen-Schwankung, mit der eingestellten Lautstärke.
func preview(key: String) -> void:
	if not _streams.has(key):
		return
	_preview.stop()
	_preview.stream = _streams[key]
	_preview.volume_db = volume_db + _gain.get(key, 0.0)
	_preview.pitch_scale = 1.0
	_preview.play()


## Text zum Kopieren für Claude (damit die Auswahl fest in den Code kommt).
func choices_text() -> String:
	var lines := []
	for e in SOUNDS:
		var i: int = _pick[e[0]]
		lines.append("%s: %s, %+.0f dB" % [e[1], "Old" if i == 0 else "Candidate %d" % i, _gain[e[0]]])
	return "\n".join(lines)


## Klang abspielen. pitch_var = zufällige Tonhöhen-Schwankung (klingt natürlicher). from = s, die vorn übersprungen
## werden (20.12.: der Dash-Wusch schwillt erst nach 0,08 s an – so knallt er gleich beim Losspurten).
func play(name: String, volume := 0.0, pitch_var := 0.08, from := 0.0, pitch := 1.0) -> void:
	if not _streams.has(name):
		return
	var now := Time.get_ticks_msec()
	if now - _last.get(name, -1000) < 45:
		return
	_last[name] = now
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = _streams[name]
	p.volume_db = volume_db + volume + _gain.get(name, 0.0)
	p.pitch_scale = pitch + randf_range(-pitch_var, pitch_var)
	p.play(from if _pick.get(name, 0) > 0 else 0.0)   # nur bei der Splice-Datei, der erzeugte Ersatz ist kurz


## Ohr am Hüter, ausgerichtet wie die Kamera (links/rechts wie auf dem Bildschirm).
func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var cam := get_viewport().get_camera_3d()
	if player == null or cam == null:
		_ambient.stop()
		for k in _loop_players:
			_loop_players[k].stop()
		return
	_ambient_step(delta, player)
	_loops_step(delta, player)
	_listener.global_transform = Transform3D(cam.global_transform.basis, player.global_position + Vector3(0, 1.5, 0))
	if not _listener.is_current():
		_listener.make_current()


## Im Lager hinter der Mauer? (Mauer bei z = −12, sie läuft über die ganze Breite)
static func _inside(p: Vector3) -> bool:
	return p.z > -12.0


## Würde der Hüter einen Klang an diesem Ort hören? (für Meldungen wie den Ruf des Bogners)
func audible(pos: Vector3, loud_range := 24.0) -> bool:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return true
	var d := player.global_position.distance_to(pos)
	if _inside(pos) != _inside(player.global_position):
		return d < loud_range * 0.4   # durch die Mauer nur ganz nah
	return d < loud_range


## Klang an einem Ort in der Welt abspielen.
func play_at(name: String, pos: Vector3, volume := 0.0, pitch_var := 0.08) -> void:
	if not _streams.has(name):
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player and player.global_position.distance_to(pos) > HEAR_RANGE:
		return
	var key := name + "@3d"
	var now := Time.get_ticks_msec()
	if now - _last.get(key, -1000) < 45:
		return
	_last[key] = now
	var p := _players3d[_next3d]
	_next3d = (_next3d + 1) % VOICES_3D
	p.stream = _streams[name]
	var damp := 0.0
	if player and _inside(pos) != _inside(player.global_position):
		damp = WALL_DAMP
	p.volume_db = volume_db + volume + _gain.get(name, 0.0) + 4.0 - damp
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.global_position = pos + Vector3(0, 1.0, 0)
	p.play()


## Nachtwind (21. Chat): läuft als Schleife; am Tag und im Dorf leiser, nachts draußen am lautesten.
func _ambient_step(delta: float, player: Node3D) -> void:
	var src: AudioStream = _streams.get("wind")
	if src == null:
		return
	if src != _ambient_src:
		_ambient_src = src
		var st: AudioStream = src.duplicate()
		if st is AudioStreamOggVorbis:
			st.loop = true
		elif st is AudioStreamWAV:
			st.loop_mode = AudioStreamWAV.LOOP_FORWARD
			st.loop_begin = 0
			st.loop_end = st.data.size() / 2
		_ambient.stream = st
		_ambient.volume_db = -60.0
		_ambient.play()
	if not _ambient.playing:
		_ambient.play()
	var night: float = Lights.night
	var goal: float = volume_db + _gain.get("wind", 0.0) + lerpf(-10.0, 0.0, night) - (6.0 if _inside(player.global_position) else 0.0)
	_ambient.volume_db = move_toward(_ambient.volume_db, goal, delta * 8.0)


## Eine Quelle als Schleife (Kopie, damit der Kandidat im Menü als Einzelklang bleibt).
func _as_loop(src: AudioStream) -> AudioStream:
	var st: AudioStream = src.duplicate()
	if st is AudioStreamOggVorbis:
		st.loop = true
	elif st is AudioStreamWAV:
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_begin = 0
		st.loop_end = st.data.size() / 2
	return st


## Schleife key auf Lautstärke goal (dB) bringen; startet/wechselt die Quelle bei Bedarf. goal <= -60: ausblenden.
func _loop_to(key: String, goal: float, delta: float, rate := 8.0) -> void:
	var p = _loop_players[key]
	var src: AudioStream = _streams.get(key)
	if src == null:
		return
	if _loop_src.get(key) != src:
		_loop_src[key] = src
		p.stream = _as_loop(src)
		p.volume_db = -60.0
		p.play(_music_sync(key))
	if goal <= -59.0 and p.volume_db <= -59.0:
		if p.playing:
			p.stop()
		return
	if not p.playing:
		p.play(_music_sync(key))
	p.volume_db = move_toward(p.volume_db, goal, delta * rate)


# --- Musik (27. Chat: Max' „The Wall“, nachts dumpfer; 31.12.: wächst mit der Gefahr) -------------------------------
## Alle Musik-Dateien sind gleich lang und laufen auf derselben Stelle. Drei Lagen (Puls, Marsch, Sturm) kommen je nach
## tension dazu – immer erst auf der nächsten Takt-Eins. Klänge mit Ton (chime, toll) stehen in derselben Tonart; note()
## gibt die Stufen des Akkords, der gerade läuft.
const KEY_F := 173.3               # Hz: f, wie „The Wall“ gestimmt (13 Cent tief)
const BEAT := 60.0 / 85.0          # s
const BEAT_0 := 0.079              # s bis zum ersten Schlag
const DOMINANT := [20, 32, 60, 72] # Takte, an denen das Stück f-Moll für vier Takte verlässt (C – C – b – C)
const STEPS := {"f": [0, 3, 5, 7, 10, 12], "c": [-1, 2, 5, 7, 11, 14], "b": [0, 2, 5, 8, 12, 14]}   # Halbtöne über f
const LAYERS := {"musicpulse": [0.1, 0.3], "musicmarch": [0.4, 0.6], "musicstorm": [0.75, 0.95]}   # ab / voll bei tension
var tension := 0.0                 # 0 ruhig … 1 Sturm
var _layer := {"musicpulse": 0.0, "musicmarch": 0.0, "musicstorm": 0.0}   # Stärke seit der letzten Takt-Eins
var _bar := -1
var _hush := 0.0                   # s, die die Musik noch schweigt (moments.gd)


## Stelle im Stück (s).
func music_pos() -> float:
	for k in ["musicday", "musicnight"]:
		if _loop_players[k].playing:
			return _loop_players[k].get_playback_position()
	return 0.0


## Tonhöhe der i-ten Stufe im laufenden Akkord, für play("chime", …, pitch).
func note(i: int) -> float:
	var bar := int((music_pos() - BEAT_0) / (BEAT * 4.0))
	var chord := "f"
	for d in DOMINANT:
		if bar >= d and bar < d + 4:
			chord = "b" if bar == d + 2 else "c"
	var st: Array = STEPS[chord]
	return pow(2.0, (st[i % 6] + 12 * (i / 6)) / 12.0)


## Die Musik schweigt t Sekunden (Atemholen vor einem großen Moment); danach steht die Spannung sofort auf `then`.
func hush(t: float, then := -1.0) -> void:
	_hush = t
	if then >= 0.0:
		tension = then
		_bar = -1


func _music_sync(key: String) -> float:
	return music_pos() if key in MUSIC else 0.0


## Wie groß ist die Gefahr? Angreifer in Hörweite, das Tor, ein Boss, ein anrückender Trupp; draußen am Tag nur Gegner.
func _danger(pp: Vector3, siege: Node) -> float:
	if Lights.below:
		return 0.3
	var near := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.is_alive() and e.global_position.distance_to(pp) < 24.0:
			near += 1
	var d := clampf(near / 14.0, 0.0, 1.0) * 0.6 if near > 2 else 0.0
	if siege == null:
		return d
	if siege.warning_active():
		d = maxf(d, 0.15)
	if siege.active:
		d = maxf(d, 0.3) + 0.25 * (1.0 - siege.gate.hp / siege.gate.max_hp())
		if siege.marching_center(pp) != null:
			d = maxf(d, 0.5)
	for b in get_tree().get_nodes_in_group("boss"):
		if b.is_engaged() and b.global_position.distance_to(pp) < 24.0:
			d = maxf(d, 0.9)
	return 1.0 if siege.raiding else minf(d, 1.0)


func _music_step(delta: float, pp: Vector3) -> void:
	var siege := get_tree().get_first_node_in_group("siege")
	_hush -= delta
	var quiet := _hush > 0.0
	_danger_t -= delta
	if _danger_t <= 0.0:
		_danger_t = 0.25
		_danger_goal = _danger(pp, siege)
	if not quiet:   # steigt schnell, sinkt langsam
		tension = move_toward(tension, _danger_goal, delta * (0.3 if _danger_goal > tension else 0.06))
	var bar := int((music_pos() - BEAT_0) / (BEAT * 4.0))
	if bar != _bar:
		_bar = bar
		for k in _layer:
			_layer[k] = clampf(inverse_lerp(LAYERS[k][0], LAYERS[k][1], tension), 0.0, 1.0)
	var dark: bool = Lights.night > 0.5 or (siege != null and siege.active)
	var rate := 60.0 if quiet else 6.0
	var low := -58.0 if quiet else -60.0   # beim Schweigen weiterlaufen, sonst reißt der Takt ab
	_loop_to("musicday", volume_db + _gain["musicday"] if not dark and not quiet else (low if not dark else -60.0), delta, rate)
	_loop_to("musicnight", volume_db + _gain["musicnight"] + 8.0 * tension if dark and not quiet else (low if dark else -60.0), delta, rate)
	for k in _layer:
		var on: float = _layer[k]
		_loop_to(k, volume_db + _gain[k] - 14.0 * (1.0 - on) if on > 0.0 and not quiet else (low if on > 0.0 else -60.0), delta,
				60.0 if quiet or on > 0.0 else 12.0)


var _danger_t := 0.0
var _danger_goal := 0.0


## 22. Chat: Musik, Bach und Feuerknistern als Schleifen.
func _loops_step(delta: float, player: Node3D) -> void:
	var pp := player.global_position
	var base := volume_db
	_music_step(delta, pp)
	# 25. Chat: fernes Heulen ab und zu, nachts (im Dorf gedämpft)
	_howl_t -= delta
	if _howl_t <= 0.0:
		_howl_t = randf_range(40.0, 90.0)
		if Lights.night > 0.6:
			play("howl", -6.0 if _inside(pp) else 0.0, 0.12)
	# Bach: Player an den nächsten Punkt des Bachs (drinnen und draußen)
	var sp: Vector3 = ZoneDefs.stream_nearest(pp)
	var bach: AudioStreamPlayer3D = _loop_players["stream"]
	bach.global_position = sp + Vector3(0, 0.3, 0)
	var dmp := WALL_DAMP if _inside(sp) != _inside(pp) else 0.0
	_loop_to("stream", base + _gain.get("stream", 0.0) + 6.0 - dmp if sp.distance_to(pp) < 20.0 else -60.0, delta)
	# Feuer: alle 0,5 s das nächste brennende Feuer (Lagerfeuer, Feuerstellen, Fackeln) suchen
	_loop_scan -= delta
	if _loop_scan <= 0.0:
		_loop_scan = 0.5
		_fire_pos = null
		var best := 12.0
		for src in Lights._sources:
			if not is_instance_valid(src) or src.is_in_group("hero_lantern") or not src.has_method("get_light_radius"):
				continue
			var small := false
			if src.get_script() != FireScript:
				continue
			if src.get_light_radius() <= 0.0:
				continue
			var d := src.global_position.distance_to(pp)
			if d < best:
				best = d
				_fire_pos = src.global_position
				_fire_db = -6.0 if small else 0.0
	var crack: AudioStreamPlayer3D = _loop_players["crackle"]
	if _fire_pos != null:
		crack.global_position = _fire_pos + Vector3(0, 0.5, 0)
		var dmp2 := WALL_DAMP if _inside(_fire_pos) != _inside(pp) else 0.0
		_loop_to("crackle", base + _gain.get("crackle", 0.0) + 4.0 + _fire_db - dmp2, delta)
	else:
		_loop_to("crackle", -60.0, delta)


# --- Klang-Erzeugung ---------------------------------------------------------

func _silence() -> AudioStreamWAV:
	var s := PackedFloat32Array()
	s.resize(RATE / 4)
	return _wav(s)


## Wind: gefiltertes Rauschen, das langsam an- und abschwillt (2 s, nahtlos wiederholbar).
func _wind_loop() -> AudioStreamWAV:
	var n := RATE * 4
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / n
		lp += (randf_range(-1, 1) - lp) * 0.02
		s[i] = lp * (0.6 + 0.4 * sin(TAU * t * 2.0)) * 1.4
	return _wav(s)


func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


## Glocke: mehrere Teiltöne, die langsam ausklingen.
func _bell() -> AudioStreamWAV:
	var n := int(RATE * 2.8)
	var s := PackedFloat32Array()
	s.resize(n)
	var partials := [[180.0, 1.0, 1.2], [360.0, 0.6, 1.8], [433.0, 0.45, 2.4], [540.0, 0.35, 3.0], [905.0, 0.2, 4.5]]
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for p in partials:
			v += sin(TAU * p[0] * t) * p[1] * exp(-t * p[2])
		s[i] = v * 0.35 * minf(t * 200.0, 1.0)
	return _wav(s)

## Dunkler Glockenton der Combos (24.12.): f Hz, decay = wie schnell er verklingt.
func _strike_tone(f: float, dur: float, decay: float) -> AudioStreamWAV:
	var s := PackedFloat32Array()
	s.resize(int(RATE * dur))
	for i in s.size():
		var t := float(i) / RATE
		var v := sin(TAU * f * t) + 0.45 * sin(TAU * f * 2.01 * t) * exp(-t * 3.0) + 0.25 * sin(TAU * f * 2.76 * t) * exp(-t * 5.0)
		if f < 100.0:   # Wucht darunter
			v += 0.9 * sin(TAU * f * 0.5 * t + 3.0 * exp(-t * 9.0))
		s[i] = v * 0.4 * exp(-t * decay) * minf(t * 120.0, 1.0)
	return _wav(s)


## Tiefes Grollen (Vorzeichen).
func _rumble() -> AudioStreamWAV:
	var n := int(RATE * 2.2)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (randf_range(-1, 1) - lp) * 0.02   # stark gefiltertes Rauschen
		var env := sin(PI * t / 2.2)
		s[i] = (lp * 3.0 + sin(TAU * 45.0 * t) * 0.3) * env * 0.8
	return _wav(s)


## Knarren: Holzfasern reißen ruckweise, immer schneller, durch einen hölzernen Resonanzkörper.
func _creak() -> AudioStreamWAV:
	var n := int(RATE * 2.4)
	var s := PackedFloat32Array()
	s.resize(n)
	var next := 0.0
	var a := 0.0
	var b := 0.0
	for i in n:
		var t := float(i) / RATE
		var hit := 0.0
		if t >= next:
			hit = randf_range(0.4, 1.0)
			next = t + lerpf(0.05, 0.008, t / 2.4) * randf_range(0.5, 1.6)
		var f := 260.0 + 140.0 * sin(t * 2.3)   # Resonanz wandert
		var w := TAU * f / RATE
		var v := hit + 2.0 * 0.994 * cos(w) * a - 0.994 * 0.994 * b
		b = a
		a = v
		s[i] = clampf(v * 0.12, -1.0, 1.0) * minf(t * 4.0, 1.0) * minf((2.4 - t) * 4.0, 1.0)
	return _wav(s)


## Aufschlag: tiefer Wumms, Rauschen der Äste und nachknackende Zweige.
func _timber() -> AudioStreamWAV:
	var n := int(RATE * 1.9)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var crack := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (randf_range(-1, 1) - lp) * lerpf(0.35, 0.06, minf(t, 1.0))
		if randf() < 18.0 / RATE * exp(-t * 1.6):
			crack = randf_range(0.3, 0.8)
		crack *= 0.992
		s[i] = clampf(sin(TAU * (52.0 - 14.0 * t) * t) * exp(-t * 5.0) * 0.8 + lp * exp(-t * 3.0) * 1.3
				+ randf_range(-1, 1) * crack * 0.35, -1.0, 1.0) * minf((1.9 - t) * 6.0, 1.0)
	return _wav(s)


func _noise_hit(dur: float, vol: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = randf_range(-1, 1) * exp(-t * 50.0) * vol
	return _wav(s)


func _whoosh(dur: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var cut := 0.05 + 0.25 * sin(PI * t / dur)
		lp += (randf_range(-1, 1) - lp) * cut
		s[i] = lp * sin(PI * t / dur) * 0.9
	return _wav(s)


func _twang() -> AudioStreamWAV:
	var n := int(RATE * 0.12)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = sin(TAU * (300.0 - t * 1200.0) * t) * exp(-t * 30.0) * 0.5
	return _wav(s)


func _thump(dur: float, freq: float, vol: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var f := freq * (1.0 - 0.5 * t / dur)
		s[i] = (sin(TAU * f * t) + randf_range(-0.3, 0.3)) * exp(-t * 8.0 / dur) * vol
	return _wav(s)


func _chirp(dur: float, f0: float, f1: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += TAU * lerpf(f0, f1, t / dur) / RATE
		s[i] = sin(ph) * sin(PI * t / dur) * 0.35
	return _wav(s)


func _arpeggio(freqs: Array, step := 0.1) -> AudioStreamWAV:
	var n := int(RATE * (step * freqs.size() + 0.3))
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for k in freqs.size():
			var t0: float = k * step
			if t >= t0:
				v += sin(TAU * freqs[k] * (t - t0)) * exp(-(t - t0) * 6.0)
		s[i] = v * 0.25
	return _wav(s)
