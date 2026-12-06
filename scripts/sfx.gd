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
	["bell", "Glocke", "Alarm: Belagerung beginnt, Boss erscheint", 1, -2.0],
	["omen", "Grollen", "Vorzeichen, Wahnsinn, Boss-Ruf, Skill „Riss“", 1, -4.0],
	["bark", "Hund", "bellt kurz vor einer Belagerung", 1, -10.0],
	["hit", "Treffer", "Schlag trifft einen Gegner", 1, -12.0],
	["swing", "Schwung", "Schwert-/Sichel-Hieb des Helden", 1, -12.0],
	["shoot", "Schuss", "Pfeil von Held, Turm und Bewohnern", 1, -14.0],
	["hurt", "Schmerz", "Held wird getroffen", 1, -7.0],
	["slam", "Aufprall", "schwerer Schlag (Boss, Verlorene, Skill)", 1, -6.0],
	["gate", "Holz-Schlag", "Tor, Gegner am Tor, Gebäude fertig, Bau", 1, -10.0],
	["pickup", "Aufheben", "Aufsammeln, Fackel nachfüllen, Werte ändern", 1, -10.0],
	["levelup", "Aufstieg", "Stufe/Talent, Haus ausgebaut", 1, -11.0],
	["death", "Tod", "Held stirbt, Fackel erlischt", 1, -12.0],
	["ignite", "Entzünden", "Feuer/Fackel/Leuchtfeuer an, Feuer-Skill", 1, -10.0],
	["call", "Ruf", "Bogner ruft „Bogen fertig!“", 1, -7.0],
	# 21. Chat: neue Klänge (Splice; solange die Dateien fehlen, läuft der erzeugte Ersatz „Alt“)
	["chop", "Holzhacken", "Baum fällen (Held und Bewohner)", 1, -10.0],
	["pick", "Spitzhacke", "Stein abbauen (Held und Bewohner)", 1, -14.0],
	["hammer", "Hämmern", "Baustelle: es wird gebaut", 1, -10.0],
	["dig", "Schaufel", "Totengräber bestattet einen Toten", 1, -16.0],
	["step", "Schritte", "Schritte des Helden", 1, -28.0],
	["crow", "Krähe", "Aschkrähen fliegen ins Dorf", 1, -12.0],
	["wind", "Nachtwind", "leise im Hintergrund, nachts und draußen lauter", 1, -24.0],
	# 22. Chat: Tiere, Bewohner, Musik, Umgebung (Splice). Bei Schleifen und Musik heißt „Alt“ = aus.
	["cow", "Kuh", "Rinder muhen ab und zu (Stall, Hain)", 1, -18.0],
	["sheep", "Schaf", "Schafe blöken ab und zu", 1, -14.0],
	["hen", "Huhn", "Hühner gackern ab und zu", 1, -16.0],
	["pig", "Schwein", "Schweine grunzen ab und zu", 1, -14.0],
	["murmur", "Gemurmel", "Bewohner unterhalten sich in der Freizeit", 1, -20.0],
	["laugh", "Lachen", "Bewohner lachen (Gasthaus, Fest, Freizeit)", 1, -12.0],
	["scream", "Schrei", "Bewohner flieht vor Gegnern", 1, -10.0],
	["splash", "Platschen", "Fischer fängt einen Fisch", 1, -10.0],
	["stream", "Bach", "Schleife: Plätschern nahe am Bach", 1, -12.0],
	["crackle", "Feuerknistern", "Schleife: nahe an Feuern und Fackeln", 1, -12.0],
	["musicday", "Musik (Tag)", "leise Musik am Tag (Alt = aus)", 1, -28.0],
	["musicnight", "Musik (Nacht)", "düstere Musik nachts und bei Belagerungen (Alt = aus)", 1, -22.0],
	# 25. Chat: 16 neue Klänge (Splice; Kandidat 1 = Claudes Favorit nach Beschreibung). „Alt“ = still bzw. erzeugt.
	["horn", "Kriegshorn", "ein Trupp bricht zur Belagerung auf", 1, -8.0],
	["drums", "Marschtrommel", "Schleife, solange ein Trupp anrückt (Alt = aus)", 1, -10.0],
	["dust", "Zu Asche", "Gegner stirbt und zerfällt", 1, -18.0],
	["sling", "Schleuder", "Schleuderer wirft einen Stein", 1, -14.0],
	["ladder", "Leiter", "Sturmleiter schlägt an die Mauer", 1, -10.0],
	["roar", "Boss-Brüllen", "Boss erscheint, Boss ruft Kriecher", 1, -4.0],
	["trap", "Falle", "Stachelgrube/Fußangel schnappt zu", 1, -6.0],
	["shimmer", "Segen", "Schutzwall, Handauflegen, Letzter Wall, Fackelträger", 1, -10.0],
	["chain", "Kette", "Kettenhaken", 1, -8.0],
	["blast", "Glut-Explosion", "Glutsaat, Aschesturm, Pechgraben fängt Feuer", 1, -10.0],
	["choir", "Chor", "Morgengrauen (Ultimate)", 1, -8.0],
	["anvil", "Amboss", "die Schmiede arbeitet", 1, -14.0],
	["rooster", "Hahn", "der Tag bricht an", 1, -16.0],
	["howl", "Heulen", "ab und zu nachts, fern im Dunkeln", 1, -20.0],
	["drink", "Trinken", "Held trinkt einen Trank", 1, -8.0],
	["whisper", "Flüstern", "Wahnsinn: Flüstern (mit dem Text am Rand)", 1, -16.0],
]
const LOOPS := ["wind", "stream", "crackle", "musicday", "musicnight", "drums"]   # laufen als Schleife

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
	_synth["bark"] = _bark()   # Hund (Warnung vor Belagerungen)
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
	_synth["ladder"] = _thump(0.12, 80.0, 0.5)
	_synth["roar"] = _rumble()
	_synth["trap"] = _noise_hit(0.07, 0.5)
	_synth["shimmer"] = _chirp(0.09, 600.0, 900.0)
	_synth["chain"] = _noise_hit(0.1, 0.4)
	_synth["blast"] = _whoosh(0.5)
	_synth["choir"] = _arpeggio([523.0, 659.0, 784.0, 1047.0])
	_synth["anvil"] = _chirp(0.05, 2200.0, 1800.0)
	for e in SOUNDS:
		if not _synth.has(e[0]):
			_synth[e[0]] = _silence()
	_ambient = AudioStreamPlayer.new()
	add_child(_ambient)
	for k in ["musicday", "musicnight", "drums"]:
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
		lines.append("%s: %s, %+.0f dB" % [e[1], "Alt" if i == 0 else "Kandidat %d" % i, _gain[e[0]]])
	return "\n".join(lines)


## Klang abspielen. pitch_var = zufällige Tonhöhen-Schwankung (klingt natürlicher).
func play(name: String, volume := 0.0, pitch_var := 0.08) -> void:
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
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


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


## 27. Chat: Tag- und Nachtmusik sind dasselbe Stück (Max' „The Wall“, nachts dumpfer) – die einsetzende Musik
## beginnt an der Stelle, an der die andere gerade ist. So wird die Musik beim Überblenden nur dumpfer/klarer.
func _music_sync(key: String) -> float:
	var other := {"musicday": "musicnight", "musicnight": "musicday"}.get(key, "") as String
	if other == "" or not _loop_players.has(other):
		return 0.0
	var op = _loop_players[other]
	if op.playing and op.stream and op.stream.get_length() > 0.0 and is_equal_approx(op.stream.get_length(), _loop_players[key].stream.get_length()):
		return op.get_playback_position()
	return 0.0


## 22. Chat: Musik (Tag/Nacht überblendet), Bach und Feuerknistern als Schleifen.
func _loops_step(delta: float, player: Node3D) -> void:
	var pp := player.global_position
	# Musik: nachts oder bei einer Belagerung die düstere, sonst die ruhige
	var siege := get_tree().get_first_node_in_group("siege")
	var dark: bool = Lights.night > 0.5 or (siege != null and siege.get("active") == true)
	var base := volume_db
	_loop_to("musicday", base + _gain.get("musicday", 0.0) if not dark else -60.0, delta, 6.0)
	_loop_to("musicnight", base + _gain.get("musicnight", 0.0) if dark else -60.0, delta, 6.0)
	# 25. Chat: Marschtrommel, solange ein Trupp anrückt – leiser, je weiter er weg ist
	var march = siege.marching_center(pp) if siege != null and siege.has_method("marching_center") else null
	if march != null:
		var dd: float = (march as Vector3).distance_to(pp)
		_loop_to("drums", base + _gain.get("drums", 0.0) - clampf((dd - 12.0) * 0.35, 0.0, 14.0), delta, 10.0)
	else:
		_loop_to("drums", -60.0, delta, 5.0)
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
			var small: bool = src.is_in_group("torches") or src.is_in_group("small_torches") or src.is_in_group("outpost_torches")
			if not (small or src.is_in_group("fire_pits") or src.get_script() == FireScript):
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


## Hundebellen: zwei kurze, raue „Wuff“ (Ton fällt ab, mit Rauschen).
func _bark() -> AudioStreamWAV:
	var dur := 0.55
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for t0 in [0.0, 0.28]:
			var u: float = t - t0
			if u >= 0.0 and u < 0.2:
				var f := 520.0 - u * 1300.0
				ph += TAU * f / RATE
				var env := minf(u / 0.012, 1.0) * exp(-u * 14.0)
				v += (sin(ph) + 0.5 * sin(ph * 2.0) + randf_range(-0.6, 0.6)) * env
		s[i] = clampf(v * 0.45, -1.0, 1.0)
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
