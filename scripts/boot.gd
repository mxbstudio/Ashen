## Update ohne Installation (23.12., Max): Der Update-Knopf (ui/update_button.gd) legt neue Spieldaten als
## user://update/Aschen-<Build>-<Hülle>.pck ab. Boot ist das erste Autoload und legt sie über die Daten der App, bevor
## irgendein anderes Skript geladen ist. Deshalb darf dieses Skript kein anderes Skript des Spiels benutzen.
## Hülle = Prüfsumme über alles, was so nicht austauschbar ist (Godot, project.godot, dieses Skript, Schrift; siehe
## web-export.yml). Passt sie nicht oder ist die App selbst neuer, gelten die Daten der App.
## Startet ein Update zweimal nicht bis ins Spiel (confirm), wird es gelöscht und die App läuft mit ihren eigenen Daten.
extends Node

const DIR := "user://update/"
const TRIES := DIR + "tries"

var build := 0       # laufender Build (0 = kein Build der App)
var shell := ""      # nur in der Android-App gesetzt (2. Zeile von build_info.txt)


func _init() -> void:
	if not FileAccess.file_exists("res://build_info.txt"):
		return
	var info := FileAccess.get_file_as_string("res://build_info.txt")
	shell = info.get_slice("\n", 1).strip_edges() if "\n" in info else ""
	if shell == "":
		return
	var own := info.get_slice(" ", 0).trim_prefix("#").to_int()
	build = own
	DirAccess.make_dir_recursive_absolute(DIR)
	var pack := ""
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with("-%s.pck" % shell) and f.get_slice("-", 1).to_int() > build:
			build = f.get_slice("-", 1).to_int()
			pack = f
	var tries := FileAccess.get_file_as_string(TRIES).to_int() if FileAccess.file_exists(TRIES) else 0
	if pack != "" and tries < 2:
		var t := FileAccess.open(TRIES, FileAccess.WRITE)
		t.store_string(str(tries + 1))
		t.close()
		if ProjectSettings.load_resource_pack(DIR + pack):
			_clean(pack)
			return
	build = own
	_clean("")


## Das Spiel läuft (main.gd, einige Sekunden nach dem Start): Update ist in Ordnung.
func confirm() -> void:
	if FileAccess.file_exists(TRIES):
		DirAccess.remove_absolute(TRIES)


func _clean(keep: String) -> void:
	for f in DirAccess.get_files_at(DIR):
		if f != keep and (keep == "" or DIR + f != TRIES):
			DirAccess.remove_absolute(DIR + f)
