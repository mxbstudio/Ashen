## Eine Zahl je Schlag: zählt den Schaden aller Getroffenen hoch, während die Klinge durch die Meute läuft, springt bei
## jedem Treffer kurz auf und steigt danach weg. Ersetzt die Einzelzahlen, sobald ein Schlag drei oder mehr trifft.
class_name HitTally
extends Label3D

const PX := 0.0013
var _sum := 0.0
var _shown := 0.0
var _hits := 0
var _at := Vector3.ZERO            # Schwerpunkt der Getroffenen
var _quiet := -3.0                 # s seit dem letzten Treffer (am Anfang: so lange wartet sie auf den ersten)
var _punch := 0.0


func _init() -> void:
	add_to_group("no_photo")
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	fixed_size = true
	render_priority = 20
	outline_render_priority = 19
	outline_size = 14
	outline_modulate = Color(0.02, 0.01, 0.01, 0.95)


func add(amount: float, at: Vector3) -> void:
	_sum += amount
	_hits += 1
	_at = _at.lerp(at, 1.0 / _hits)
	_quiet = 0.0
	_punch = 1.0


func _process(delta: float) -> void:
	_quiet += delta
	_punch = move_toward(_punch, 0.0, delta * 7.0)
	_shown = move_toward(_shown, _sum, maxf(_sum * 9.0, 60.0) * delta)
	text = str(roundi(_shown)) if _hits > 0 else ""
	font_size = clampi(34 + _hits * 2, 38, 58)
	pixel_size = PX * (1.0 + 0.45 * _punch * _punch)
	modulate = Color(1.0, 0.9, 0.72).lerp(Color(1.0, 0.62, 0.26), clampf(_hits / 12.0, 0.0, 1.0))
	var gone := clampf((_quiet - 0.45) / 0.35, 0.0, 1.0)
	modulate.a = 1.0 - gone
	outline_modulate.a = 0.95 * (1.0 - gone)
	global_position = _at + Vector3(0, 0.9 + 0.7 * gone * gone, 0)
	if _quiet > 0.8:
		queue_free()
