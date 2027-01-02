## Ladetest (19.12.): lädt Skripte mit allen Autoloads und meldet Parse-Fehler – viel schneller als die ganze Simulation.
## FILES="res://scripts/a.gd res://scripts/b.gd" (leer = alle Skripte unter res://scripts).
## Aufruf: ~/gd/godot --headless res://tools/pruefen/check.tscn
extends Node


func _ready() -> void:
	var files := OS.get_environment("FILES").split(" ", false)
	if files.is_empty():
		files = _all("res://scripts")
	var bad := 0
	for p in files:
		var s = load(p)
		if s == null or (s is GDScript and not s.can_instantiate()):
			print("FAIL ", p)
			bad += 1
	print("CHECK fertig: %d Dateien, %d Fehler" % [files.size(), bad])
	get_tree().quit()


func _all(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_all(dir + "/" + d))
	return out
