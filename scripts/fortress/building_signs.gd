## Schild über einem Gebäude (aus building.gd ausgelagert, 20.12.): Name, Stufe, was es tut oder warum es ruht,
## nur nah am Helden/unter der Maus; Engpass-Zeichen und Waren-Symbole über dem Dach. me = das Gebäude.
class_name BuildingSigns
extends RefCounted

var me: Building


func _init(host: Building) -> void:
	me = host


func update_label() -> void:
	if not me.built:
		var t := "Construction site: %s" % me.display_name()
		var c := me.build_cost()
		if me.progress > 0.0:
			t += "\nunder construction – %d %%" % roundi(me.site_fraction() * 100.0)
		if me.has_site_work() and me.builders.is_empty():
			t += "\n(waiting for builders)"
		if not me.materials_complete():
			var parts := []
			for g in c:
				var miss := ceili(c[g] - me.input.get(g, 0.0))   # 26.12.: nur, was fehlt
				if miss > 0:
					parts.append("%d %s" % [miss, Goods.name_of(g)])
			t += "\nneeds " + ", ".join(parts)
		_set_label(t, 3.2)
		if me._bar:
			me._bar.set_fraction(maxf(me.site_fraction(), 0.002))
			me._bar.visible = me.progress > 0.0   # Balken erst, wenn gebaut wird
		return
	var t := me.display_name() + (" (Lv. %d)" % me.level if me.level > 1 and me.path == "" and not me.is_inn() and not me.has_forge() and not me.has_mill() else "") \
			+ (" (Lv. %d)" % (me.level - 1) if me.has_forge() and me.level > 2 and me.path == "" else "") \
			+ (" (Lv. %d)" % me.inn_level() if me.inn_level() > 1 else "")
	if me.needs_worker() and me.resting:
		t += "\n(resting – %s)" % me.rest_reason()
	elif me.needs_worker():
		if me.workers.is_empty():
			t += "\n(no resident)"
		elif me.capacity() > 1:
			t += "\n%d/%d residents" % [me.workers.size(), me.capacity()]
		if me.burial_text() != "":
			t += "\n" + me.burial_text()
	if me.is_field():
		t = "%s (%d %s)" % [me.display_name(), me.plots.size(), "field" if me.plots.size() == 1 else "fields"] \
				+ t.substr(me.display_name().length())
		var parts := []
		if me.farming._ripe_cells() > 0:
			parts.append("ripe %d" % me.farming._ripe_cells())
		if me.farming._growing_cells() > 0:
			parts.append("growing %d" % me.farming._growing_cells())
		if me.farming._bare_cells() > 0:
			parts.append("empty %d" % me.farming._bare_cells())
		t += "\n" + " · ".join(parts)
	if me.is_stall() and me.built:
		var a := []
		for sp in ["ochse", "kuh", "schwein", "huhn", "schaf"]:
			if me.animals.get(sp, 0) > 0:
				a.append("%d %s" % [me.animals[sp], me.get_parent().livestock.animal_name(sp, me.animals[sp]) if me.get_parent() is Fortress else sp])
		t += "\n" + (", ".join(a) if not a.is_empty() else "empty") + " (place %d)" % me.stall_room()
	if me.kind == "workshop" and me.built:
		t += "\nWood here: %d" % int(me.input.get("holz", 0.0))
		if me.has_forge():
			var fj := me.forge_job(me.get_parent())
			if not fj.is_empty():
				var have := []
				for g in fj["in"]:
					if g != "holz":
						have.append("%s %d" % [Goods.name_of(g), int(me.input.get(g, 0.0))])
				t += "\nforging: %s%s" % [Goods.name_of(fj["out"]), (" (" + " · ".join(have) + ")") if not have.is_empty() else ""]
	if me.kind == "kitchen" and me.built:
		t += "\nGrain here: %d" % int(me.input.get("getreide", 0.0))
	if me.is_crafter() and me.built and me.kind != "mine":
		var have := []
		if me.has_mill():
			have.append("Grain %d" % int(me.input.get("getreide", 0.0)))
		for g in me.my_recipe()["in"]:
			have.append("%s %d" % ["Flour" if g == "mehl" else Goods.name_of(g), int(me.input.get(g, 0.0))])
		t += "\nhere: " + " · ".join(have)
	_set_label(t, 3.2)


## 30. Chat (Max): Maus über dem Gebäude (nur PC, fortress._hover_step) – dann Name und Einzelheiten zeigen.
func set_hover(on: bool) -> void:
	_hover_on = on
	_sync_label()


## 60. Chat: Name zeigen (nah am Helden, beim Bauen, Baustelle) – fortress._label_step.
func show_name(on: bool) -> void:
	if on != _named:
		_named = on
		_sync_label()


var _named := true
var _hover_on := false


func _sync_label() -> void:
	if me._label:
		me._label.visible = _named or _hover_on
		me._sub.visible = _hover_on or UiStyle.is_phone()


## Beschriftung über dem Gebäude (Wunsch Max, zwölfter Chat): erste Zeile = Name in Weiß, der Rest kleiner darunter.
## Bei Gebäuden mit Modell steht der Name gerade (zur Kamera) mitten auf dem Haupthaus.
func _set_label(t: String, y: float) -> void:
	var cut := t.find("\n")
	me._label.text = t if cut < 0 else t.substr(0, cut)
	me._sub.text = "" if cut < 0 else t.substr(cut + 1)
	if me.built and is_instance_valid(me.look):
		y = (me.look.get_child(0) as MeshInstance3D).mesh.get_aabb().end.y * 0.62
	me._label.position = Vector3(0, y, 0)
	_show_wares()
	_show_lack()


## 18.12. (Max: Wirtschaft effektiver): Engpass – fehlt eine Zutat, steht ihr Symbol rot über dem Dach, immer sichtbar.
var _lack: Node3D


func _show_lack() -> void:
	var gs := me.lacking.filter(func(g): return ResourceLoader.exists(WARE_ICON % g))
	if _lack == null:
		if gs.is_empty():
			return
		_lack = Node3D.new()
		me.add_child(_lack)
	for c in _lack.get_children():
		c.free()
	_lack.position = me._label.position + Vector3(0, 1.3, 0)
	for i in gs.size():
		var at := LookProp.CAM.x * (i - (gs.size() - 1) / 2.0) * 1.6
		var icon := Sprite3D.new()
		icon.texture = load(WARE_ICON % gs[i])
		icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		icon.fixed_size = true
		icon.pixel_size = 0.0013
		icon.no_depth_test = true
		icon.modulate = Color(1, 0.35, 0.25)
		icon.position = at
		_lack.add_child(icon)
		var x := Label3D.new()
		x.text = "!"
		x.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		x.fixed_size = true
		x.pixel_size = 0.0011
		x.font_size = 40
		x.outline_size = 10
		x.no_depth_test = true
		x.modulate = Color(1, 0.3, 0.2)
		x.position = at + LookProp.CAM.x * 0.45 + Vector3(0, 0.25, 0)
		_lack.add_child(x)


## 16.12. (Max): Was am Gebäude zum Abholen bereitliegt – Symbol je Ware (assets/ui/waren, game-icons.net) mit Anzahl,
## vor dem Gebäude zur Kamera hin. Höchstens 3 Waren; Zahl orange, wenn nichts mehr hinpasst.
var _wares: Node3D


func _show_wares() -> void:
	var gs := me.output.keys().filter(func(g): return me.output[g] >= 1.0 and ResourceLoader.exists(WARE_ICON % g))
	if _wares == null:
		if gs.is_empty():
			return
		_wares = Node3D.new()
		me.add_child(_wares)
	for c in _wares.get_children():
		c.free()
	var n := mini(gs.size(), 3)
	_wares.position = LookProp.CAM.z * 2.6 + Vector3(0, 0.4, 0)
	for i in n:
		var at := LookProp.CAM.x * (i - (n - 1) / 2.0) * 2.2
		var icon := Sprite3D.new()
		icon.texture = load(WARE_ICON % gs[i])
		icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		icon.fixed_size = true
		icon.pixel_size = 0.0011
		icon.no_depth_test = true
		icon.position = at - LookProp.CAM.x * 0.35
		_wares.add_child(icon)
		var num := Label3D.new()
		num.text = str(int(me.output[gs[i]]))
		num.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		num.fixed_size = true
		num.pixel_size = 0.0009
		num.font_size = 34
		num.outline_size = 9
		num.no_depth_test = true
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		num.modulate = Color(1, 0.65, 0.3) if me.output[gs[i]] >= me.output_cap() else Color(1, 1, 1, 0.95)
		num.position = at + LookProp.CAM.x * 0.2
		_wares.add_child(num)


const WARE_ICON := "res://assets/ui/waren/%s.svg"
