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
const CHOICE_PATH := "user://mauer_klaenge.json"
const MAX_CANDIDATES := 3

## [Schlüssel, Anzeigename, wofür, Standard-Kandidat (0 = Alt), Standard-Lautstärke dB]
const SOUNDS := [
	["bell", "Glocke", "Alarm: Belagerung beginnt, Boss erscheint", 1, 0.0],
	["omen", "Grollen", "Vorzeichen, Wahnsinn, Boss-Ruf, Skill „Riss“", 1, -2.0],
	["bark", "Hund", "bellt kurz vor einer Belagerung", 1, 0.0],
	["hit", "Treffer", "Schlag trifft einen Gegner", 1, -6.0],
	["swing", "Schwung", "Schwert-/Sichel-Hieb des Helden", 1, -6.0],
	["shoot", "Schuss", "Pfeil von Held, Turm und Bewohnern", 1, -6.0],
	["hurt", "Schmerz", "Held wird getroffen", 1, -3.0],
	["slam", "Aufprall", "schwerer Schlag (Boss, Verlorene, Skill)", 1, -2.0],
	["gate", "Holz-Schlag", "Tor, Gegner am Tor, Gebäude fertig, Bau", 1, -4.0],
	["pickup", "Aufheben", "Aufsammeln, Fackel nachfüllen, Werte ändern", 1, -8.0],
	["levelup", "Aufstieg", "Stufe/Talent, Haus ausgebaut", 1, -3.0],
	["death", "Tod", "Held stirbt, Fackel erlischt", 1, -2.0],
	["ignite", "Entzünden", "Feuer/Fackel/Leuchtfeuer an, Feuer-Skill", 1, -4.0],
	["call", "Ruf", "Bogner ruft „Bogen fertig!“", 1, -3.0],
]

var volume_db := -6.0
var _streams := {}
var _synth := {}                    # alte, im Code erzeugte Klänge („Alt“)
var _candidates := {}               # Schlüssel → Array der geladenen Splice-Klänge (Index 0 = Kandidat 1)
var _pick := {}                     # Schlüssel → gewählter Kandidat (0 = Alt)
var _gain := {}                     # Schlüssel → eigene Lautstärke in dB
var _players: Array[AudioStreamPlayer] = []
var _preview: AudioStreamPlayer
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
func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var cam := get_viewport().get_camera_3d()
	if player == null or cam == null:
		return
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


# --- Klang-Erzeugung ---------------------------------------------------------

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
