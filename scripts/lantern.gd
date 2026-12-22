## Die Laterne des Hüters.
## Brennstoff sinkt mit der Zeit -> Lichtradius schrumpft von max bis min.
## Am Feuer (später auch am Leuchtfeuer) füllt sie sich wieder auf.
extends Node3D

const FLAME := Color(1.0, 0.86, 0.52)   # volles Glas
const EMBER := Color(0.75, 0.2, 0.04)   # letzter Rest
const SOOT := Color(0.05, 0.045, 0.04)  # leer: dunkles, rußiges Glas

signal refilling_changed(active: bool)

var fuel := 0.0                    # Sekunden Brenndauer übrig
var refilling := false
var omen := false                  # Vorzeichen der Belagerung: Laterne zuckt mit
var _light: OmniLight3D
var _glow: MeshInstance3D
var _t := 0.0


func _ready() -> void:
	add_to_group("hero_lantern")   # Lichtkreis des Helden, siehe Lights.hero_can_see()
	fuel = _max()
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.72, 0.4)
	_light.omni_attenuation = 0.6       # flacher Abfall -> klarer Lichtkreis
	_light.shadow_enabled = false       # spart Leistung
	_light.position = Vector3(0, 2.4, 0)
	add_child(_light)
	# kleines leuchtendes Glas
	_glow = MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.14
	m.height = 0.28
	m.radial_segments = 8
	m.rings = 4
	_glow.mesh = m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.material_override = mat
	_glow.position = Vector3(0.35, 1.0, 0.25)
	add_child(_glow)
	Lights.register(self)


func _exit_tree() -> void:
	Lights.unregister(self)


## Anteil Brennstoff 0..1
func fraction() -> float:
	return clampf(fuel / _max(), 0.0, 1.0)


## Aktueller Lichtradius in Metern (für Gegner, HUD usw.)
func get_light_radius() -> float:
	var p: Node = owner   # der Held (Laterne hängt am Modell)
	var k := 1.0
	if p and p.has_method("rune_stat"):
		k += p.rune_stat("shine")   # Rune „Morgen“
	if p and p.has_method("torch_light_mult"):
		k *= p.torch_light_mult()   # Fackelträger (20. Chat)
	return lerpf(Config.lantern_radius_min, Config.lantern_radius_max, fraction()) * k


## Brennstoff abziehen (z. B. später durch Lichtfresser oder Opferlicht).
func drain(seconds: float) -> void:
	fuel = maxf(fuel - seconds, 0.0)


func _process(delta: float) -> void:
	_t += delta
	var source := Lights.lantern_refill_at(global_position)   # Feuer, Leuchtfeuer, Feuerstelle
	var now_refilling := source != null and fuel < _max()
	if source != null:
		fuel = minf(fuel + _max() / Config.lantern_refill_seconds * delta,
				_max())
	else:
		var player := get_tree().get_first_node_in_group("player")
		var rate := 0.7 if player and player.has_talisman("wick") else 1.0   # Stiller Docht
		if player and player.has_method("rune_stat"):
			rate *= maxf(1.0 - player.rune_stat("lantern_slow"), 0.3)   # Rune „Sonne“
		fuel = maxf(fuel - delta * rate, 0.0)
	if now_refilling != refilling:
		refilling = now_refilling
		refilling_changed.emit(refilling)

	# Flackern: stärker, wenn wenig Brennstoff übrig ist
	var f := fraction()
	var flicker_amount := 0.04 + (0.25 if f < 0.2 else 0.0) + (0.3 * absf(sin(_t * 2.3)) if omen else 0.0)
	var flicker := 1.0 + (sin(_t * 11.0) * 0.6 + sin(_t * 27.0) * 0.4) * flicker_amount
	var r := get_light_radius()
	_light.omni_range = r * 1.3 * flicker
	_light.light_energy = lerpf(0.6, 1.6, f) * flicker
	# Das Glas am Gürtel zeigt das Öl (statt einer Leiste): hell und groß → klein und glutrot → leer = aus.
	# Beim Auffüllen pulsiert es, im Wahn lügt es manchmal.
	var shown := f
	if owner and owner.madness.lie_amount() > 0.0:
		shown = clampf(f + sin(_t * 3.7) * 0.35, 0.02, 1.0)
	if refilling:
		shown = minf(shown + 0.12 + 0.12 * sin(_t * 10.0), 1.0)
	_glow.scale = Vector3.ONE * lerpf(0.55, 1.15, shown) * flicker
	var col := EMBER.lerp(FLAME, smoothstep(0.0, 0.6, shown)) * lerpf(0.6, 1.0, shown) * flicker
	(_glow.material_override as StandardMaterial3D).albedo_color = col if shown > 0.0 else SOOT

	DebugOverlay.watch("Lantern", "%d s · radius %.1f m%s" % [int(fuel), r, " · refilling" if refilling else ""])


## Brenndauer: Grundwert + Bonus-Karte + Runen (beim Held, siehe player.lantern_max()).
func _max() -> float:
	var p := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	return p.lantern_max() if p and p.has_method("lantern_max") else Config.lantern_burn_time
