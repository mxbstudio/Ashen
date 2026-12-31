## Chronik auf dem Bildschirm: die Seite (chronicle_page.gd) mit „Share“ und den Knöpfen des Aufrufers. Hochformat: Knöpfe
## darunter, Breitbild: daneben. Tippen auf die Seite überspringt das Einblenden.
extends Control

const TIME := 7.0                  # s, bis alles erzählt ist

var _run := {}
var _page: ChroniclePage
var _bar: BoxContainer
var _note: Label
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	visible = false
	var bg := ColorRect.new()
	bg.color = ChroniclePage.GROUND
	bg.set_anchors_preset(PRESET_FULL_RECT)
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bg)
	resized.connect(_layout)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and _tween:
		_tween.kill()
		_page.t = 1.0


## buttons = [[Text, Aufruf, wichtigster?], …]; note = Zeile darüber; tell = Nacht für Nacht erzählen
func open(run: Dictionary, buttons: Array, note := "", tell := false) -> void:
	_run = run
	for c in [_page, _bar, _note]:
		if c:
			c.queue_free()
	_page = ChroniclePage.new()
	add_child(_page)
	_page.show_run(run)
	_note = UiStyle.label(note, 16, UiStyle.EMBER)
	add_child(_note)
	_bar = BoxContainer.new()
	_bar.add_theme_constant_override("separation", 14)
	add_child(_bar)
	for b in [["Share", _share, false]] + buttons:
		var k := UiStyle.button(b[0], UiStyle.EMBER, 22, Vector2.ZERO, b[2])
		k.pressed.connect(func(): Sfx.play("pickup"); b[1].call())
		k.size_flags_horizontal = SIZE_EXPAND_FILL
		k.size_flags_vertical = SIZE_EXPAND_FILL
		k.size_flags_stretch_ratio = 1.4 if b[2] else 1.0
		_bar.add_child(k)
	visible = true
	_layout()
	if _tween:
		_tween.kill()
	_page.t = 0.0 if tell else 1.0
	if tell:
		_tween = create_tween()
		_tween.tween_property(_page, "t", 1.0, TIME)


func _layout() -> void:
	if _page == null or not visible:
		return
	var top := UiStyle.safe_top(get_viewport())
	var h := size.y - top
	var tall := size.y > size.x * 1.2
	var bar := clampf(size.x * 0.13, 56.0, 110.0)
	var k := minf(size.x / ChroniclePage.W, (h - bar * 1.75) / ChroniclePage.H) if tall else h * 0.98 / ChroniclePage.H
	_page.scale = Vector2.ONE * k
	var pw := ChroniclePage.W * k
	_bar.vertical = not tall
	if tall:
		var free := h - ChroniclePage.H * k - bar * 1.75
		_page.position = Vector2((size.x - pw) * 0.5, top + free * 0.3)
		_note.position = Vector2(0, size.y - bar * 1.68 - free * 0.35)
		_note.size = Vector2(size.x, bar * 0.4)
		_bar.position = Vector2(size.x * 0.05, size.y - bar * 1.2 - free * 0.35)
		_bar.size = Vector2(size.x * 0.9, bar)
	else:
		var w := minf(size.x * 0.24, 320.0)
		_page.position = Vector2((size.x - pw - w - 40.0) * 0.5, top + h * 0.01)
		_bar.size = Vector2(w, 76.0 * _bar.get_child_count())
		_bar.position = Vector2(_page.position.x + pw + 40.0, (size.y - _bar.size.y) * 0.5)
		_note.position = _bar.position - Vector2(0, 70)
		_note.size = Vector2(w, 56)


# --- Teilen ----------------------------------------------------------------------------------------------------------

func _share() -> void:
	var sv := SubViewport.new()
	sv.size = Vector2i(ChroniclePage.W, ChroniclePage.H)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var bg := ColorRect.new()
	bg.color = ChroniclePage.GROUND
	bg.size = sv.size
	sv.add_child(bg)
	var p := ChroniclePage.new()
	sv.add_child(p)
	p.show_run(_run)
	add_child(sv)
	for i in 2:
		await RenderingServer.frame_post_draw
	var jpg := sv.get_texture().get_image().save_jpg_to_buffer(0.92)
	sv.queue_free()
	var file := "ashen_%s.jpg" % str(_run["title"]).to_lower().replace(" ", "_")
	if OS.has_feature("web"):
		JavaScriptBridge.eval(WEB % [Marshalls.raw_to_base64(jpg), file, file], true)
	elif OS.has_feature("android"):
		_say(_share_android(jpg, file))
	else:
		var at := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join(file)
		var f := FileAccess.open(at, FileAccess.WRITE)
		if f:
			f.store_buffer(jpg)
			f.close()
		_say("Saved to " + at if f else "Could not save the picture")


func _say(t: String) -> void:
	_note.text = t


## Browser: Teilen-Menü des Geräts, sonst Herunterladen
const WEB := """(function(){
	var s=atob('%s'),b=new Uint8Array(s.length);for(var i=0;i<s.length;i++)b[i]=s.charCodeAt(i);
	var f=new File([b],'%s',{type:'image/jpeg'});
	function save(){var a=document.createElement('a');a.href=URL.createObjectURL(f);a.download='%s';document.body.appendChild(a);a.click();a.remove();}
	if(navigator.maxTouchPoints>0&&navigator.canShare&&navigator.canShare({files:[f]}))
		navigator.share({files:[f]}).catch(function(e){if(e.name!='AbortError')save();});
	else save();
})()"""


## App: Bild in die Galerie legen (Ordner Pictures/Ashen, ab Android 10 ohne Erlaubnis), dann das Teilen-Menü öffnen
func _share_android(jpg: PackedByteArray, file: String) -> String:
	var rt = Engine.get_singleton("AndroidRuntime")
	if rt == null or JavaClassWrapper.wrap("android.os.Build$VERSION").SDK_INT < 29:
		return "Sharing needs Android 10 or newer"
	var activity = rt.getActivity()
	var values = JavaClassWrapper.wrap("android.content.ContentValues").ContentValues()
	values.put("_display_name", file)
	values.put("mime_type", "image/jpeg")
	values.put("relative_path", "Pictures/Ashen")
	var store = activity.getContentResolver()
	var uri = store.insert(JavaClassWrapper.wrap("android.provider.MediaStore$Images$Media").getContentUri("external_primary"), values)
	if uri == null:
		return "Could not save the picture"
	var out = store.openOutputStream(uri)
	out.write(jpg)
	out.close()
	var Intent = JavaClassWrapper.wrap("android.content.Intent")
	var list = JavaClassWrapper.wrap("java.util.ArrayList").ArrayList()
	list.add(uri)
	var send = Intent.Intent()
	send.setAction("android.intent.action.SEND_MULTIPLE")   # als Liste: eindeutige Java-Methode
	send.setType("image/jpeg")
	send.putParcelableArrayListExtra("android.intent.extra.STREAM", list)
	send.addFlags(1)   # FLAG_GRANT_READ_URI_PERMISSION
	activity.startActivity(send)
	return "Saved to your gallery (Pictures/Ashen)"
