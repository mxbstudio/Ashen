## Die Laterne des Hüters.
## Brennstoff sinkt mit der Zeit -> Lichtradius schrumpft von max bis min.
## Am Feuer (später auch am Leuchtfeuer) füllt sie sich wieder auf.
extends Node3D

const FLAME := Color(1.0, 0.9, 0.74)    # volles Glas
const EMBER := Color(0.75, 0.2, 0.04)   # letzter Rest
const SOOT := Color(0.05, 0.045, 0.04)  # leer: dunkles, rußiges Glas

const TALLOW := Color(1.0, 0.84, 0.66)  # Schein: fahles Talglicht, orange erst durch Glut (ember_light)
const GLOW := Color(1.0, 0.45, 0.14)

const LIGHT_AT := Vector3(1.1, 2.9, 1.1)

signal refilling_changed(active: bool)

var fuel := 0.0                    # Sekunden Brenndauer übrig
var refilling := false
var fat := 0.0                     # 0 … 1: im Intro randvoll mit Talg (first_road.gd), scheint weiter
var omen := false                  # Vorzeichen der Belagerung: Laterne zuckt mit
var _light: OmniLight3D
var _glow: MeshInstance3D
var _halo: ShaderMaterial          # weicher Schein um das Glas
var _t := 0.0
var _flare := 0.0                  # 0 … 1: lodert auf, wenn Glut ankommt


func _ready() -> void:
	add_to_group("hero_lantern")   # Lichtkreis des Helden, siehe Lights.hero_can_see()
	fuel = _max()
	_light = OmniLight3D.new()
	_light.omni_attenuation = 0.7       # heller Kern um den Helden, weicher Rand
	_light.shadow_enabled = false       # spart Leistung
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
	var halo := Wegmarken.glow(Vector3.ZERO, TALLOW, 1.5, 0.0)
	_halo = halo.material_override
	_glow.add_child(halo)
	# Boden unter dem Helden etwas dunkler: er hebt sich ab und steht fest
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.6), Color(0, 0, 0, 0)])
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = g
	sm.render_priority = Material.RENDER_PRIORITY_MIN + 2   # nach der Aschewelt
	var spot := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * 2.6
	spot.mesh = pm
	spot.material_override = sm
	spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spot.position.y = 0.04
	add_child(spot)
	Lights.register(self)


func _exit_tree() -> void:
	Lights.unregister(self)


## Anteil Brennstoff 0..1
func fraction() -> float:
	return clampf(fuel / _max(), 0.0, 1.0)


## Aktueller Lichtradius in Metern (für Gegner, HUD usw.)
func get_light_radius() -> float:
	var p: Node = owner   # der Held (Laterne hängt am Modell)
	var k := 1.0 + Config.tallow_light * fat
	if p and p.has_method("torch_light_mult"):
		k *= p.torch_light_mult()   # Fackelträger (20. Chat)
	if Lights.below:
		k *= Gruft.light_factor()   # Laternen-Stufe gegen die Dunkelheit der Etage
	if p and p.has_method("way") and p.way("altar_a"):
		k *= Config.dawn_light   # Chapel of Dawn
	return lerpf(Config.lantern_radius_min, Config.lantern_radius_max, fraction()) * k


## So weit scheint sie im Bild: mit dem Auflodern. Für Gegner und Sicht zählt get_light_radius(), sonst wichen Kriecher zurück.
func glow_radius() -> float:
	return get_light_radius() * (1.0 + Config.ember_flare * _flare)


## So orange ist ihr Licht gerade (0 … 1): nur von Glut, die in sie strömt.
func ember_light() -> float:
	return smoothstep(0.0, 0.5, _flare)


## Glut erschlagener Gegner: Öl nachfüllen und auflodern (klingt in rund 3 s ab).
func feed(embers: int) -> void:
	fuel = minf(fuel + (Config.crypt_ember_oil if Lights.below else Config.ember_oil) * embers, _max())
	var before := _flare
	_flare = minf(_flare + 0.09 * embers, 1.0)
	if before < 0.5 and _flare >= 0.5 and owner:
		owner.runes.fire("docht")


## Brennstoff abziehen (z. B. später durch Lichtfresser oder Opferlicht).
func drain(seconds: float) -> void:
	fuel = maxf(fuel - seconds, 0.0)


func _process(delta: float) -> void:
	_t += delta
	_flare = maxf(_flare - delta * 0.35, 0.0)
	var source := Lights.lantern_refill_at(global_position)   # Feuer, Leuchtfeuer, Feuerstelle
	var now_refilling := source != null and fuel < _max()
	if source != null:
		fuel = minf(fuel + _max() / Config.lantern_refill_seconds * delta,
				_max())
	else:
		var player := get_tree().get_first_node_in_group("player")
		var rate := 0.7 if player and player.has_talisman("wick") else 1.0   # Stiller Docht
		fuel = maxf(fuel - delta * rate, 0.0)
	if now_refilling != refilling:
		refilling = now_refilling
		refilling_changed.emit(refilling)

	# Flackern: stärker, wenn wenig Brennstoff übrig ist
	var f := fraction()
	var flicker_amount := 0.04 + (0.25 if f < 0.2 else 0.0) + (0.3 * absf(sin(_t * 2.3)) if omen else 0.0)
	var flicker := 1.0 + (sin(_t * 11.0) * 0.6 + sin(_t * 27.0) * 0.4) * flicker_amount
	var r := glow_radius()
	var tint := TALLOW.lerp(GLOW, ember_light())
	_light.light_color = tint
	_light.omni_range = r * (2.2 if Lights.below else 1.5) * flicker
	# zur Kamera hin versetzt, sonst ist die Seite, die man sieht, im eigenen Schatten
	_light.global_position = global_position + LIGHT_AT * (1.25 if Lights.below else 1.0)
	_light.light_energy = lerpf(1.6, 5.5, f) * (1.0 + 0.7 * _flare) * flicker * (2.6 if Lights.below else 1.0)   # Gruft: dunkler Stein, kein Mond
	_light.omni_attenuation = 0.55 if Lights.below else 0.7
	_light.light_specular = 0.0 if Lights.below else 0.5   # nasser Stein: sonst nur ein greller Streifen
	# Das Glas am Gürtel zeigt das Öl (statt einer Leiste): hell und groß → klein und glutrot → leer = aus.
	# Beim Auffüllen pulsiert es, im Wahn lügt es manchmal.
	var shown := f
	if owner and owner.madness.lie_amount() > 0.0:
		shown = clampf(f + sin(_t * 3.7) * 0.35, 0.02, 1.0)
	if refilling:
		shown = minf(shown + 0.12 + 0.12 * sin(_t * 10.0), 1.0)
	_glow.scale = Vector3.ONE * lerpf(0.55, 1.15, shown) * (1.0 + 0.5 * _flare) * flicker
	var col := EMBER.lerp(FLAME, smoothstep(0.0, 0.6, shown)) * lerpf(0.6, 1.0, shown) * flicker
	(_glow.material_override as StandardMaterial3D).albedo_color = col if shown > 0.0 else SOOT
	# Schein und warmes Licht auf der Kutte: nachts und in der Gruft voll, am Tag kaum
	var warm := smoothstep(0.0, 0.5, shown) * (1.0 if Lights.below else lerpf(0.15, 1.0, Lights.night)) * flicker
	_halo.set_shader_parameter("strength", 0.9 * warm)
	_halo.set_shader_parameter("col", tint)
	if owner and owner.fig:
		for robe: ShaderMaterial in [owner.fig.body.material_override] + owner.fig.armor_mats.values():
			robe.set_shader_parameter("lamp", _glow.global_position)
			robe.set_shader_parameter("lamp_col", Vector3(tint.r, tint.g, tint.b))
			robe.set_shader_parameter("lamp_on", (2.2 if Lights.below else 0.6) * warm)   # oben beleuchtet ihn schon die Aschewelt

	DebugOverlay.watch("Lantern", "%d s · radius %.1f m%s" % [int(fuel), r, " · refilling" if refilling else ""])


## Brenndauer: Grundwert + Bonus-Karte (beim Held, siehe player.lantern_max()).
func _max() -> float:
	var p := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	return p.lantern_max() if p and p.has_method("lantern_max") else Config.lantern_burn_time
