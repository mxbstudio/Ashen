## Was die Teile eines Builds tun (Grundlage; je Build eine Unterklasse, erzeugt von builds.gd).
class_name BuildPower
extends Node

var id := ""
var builds: Builds
var hero: Node3D


func struck(_e: Node3D) -> void:
	pass


func on_kill(_e: Node3D, _burning: bool) -> void:
	pass


## Alles Liegengebliebene wegräumen (Vision).
func clear() -> void:
	pass


## Mittlerer Treffer des Helden: daran misst sich aller Schaden der Builds, dazu 10 % je Vertiefung.
func hit(k: float) -> float:
	return hero.runes.avg * k * (1.0 + 0.1 * builds.depth(id))


func near(at: Vector3, r: float) -> Array:
	return hero.runes._near(at, r)


func world() -> Node:
	return hero.get_parent()
