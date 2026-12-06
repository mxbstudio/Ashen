## Die Laterne des Hüters.
## Brennstoff sinkt mit der Zeit -> Lichtradius schrumpft von max bis min.
## Am Feuer (später auch am Leuchtfeuer) füllt sie sich wieder auf.
extends Node3D

signal refilling_changed(active: bool)

var fuel := 0.0                    # Sekunden Brenndauer übrig
var refilling := false
var omen := false                  # Vorzeichen der Belagerung: Laterne zuckt mit
var _light: OmniLight3D
var _glow: MeshInstance3D
var _t := 0.0


func _ready() -> void:
	add_to_group("hero_lantern")   # zählt nur für das Sichtfeld des Helden (nach vorn), siehe Lights.hero_can_see()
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
	mat.albedo_color = Color(1, 0.8, 0.45)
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
	var k: float = 1.0 + (Config.talent_shine * p.talent("schein") if p and p.has_method("talent") else 0.0)   # Talent „Heller Schein“
	if p and p.has_method("rune_stat"):
		k += p.rune_stat("shine")   # Rune „Morgen“
	if p and p.has_method("light_potion_mult"):
		k *= p.light_potion_mult()   # Lichttrank (22. Chat)
	if p and p.has_method("torch_light_mult"):
		k *= p.torch_light_mult()   # Fackelträger (20. Chat)
	if p and "on_tower" in p and p.on_tower != null:
		k *= Config.tower_lantern_mult   # Weitblick oben auf einem Turm (21. Chat)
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
	_light.light_energy = lerpf(0.9, 1.6, f) * flicker
	_glow.scale = Vector3.ONE * lerpf(0.6, 1.1, f) * flicker

	DebugOverlay.watch("Laterne", "%d s · Radius %.1f m%s" % [int(fuel), r, " · füllt auf" if refilling else ""])


## Brenndauer: Grundwert + Bonus-Karte + Talent „Langer Docht“ (beim Held, siehe player.lantern_max()).
func _max() -> float:
	var p := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	return p.lantern_max() if p and p.has_method("lantern_max") else Config.lantern_burn_time
