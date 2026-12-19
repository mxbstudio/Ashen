## Hilfen rund um die Zonen draußen: Ist eine Zone hell? Wie heißt sie? Sollen alle heimkommen?
class_name Zones
extends RefCounted

const CAMP_MIN_Z := -10.5          # Hütten arbeiten nur hinter der Mauer (südlich davon)


## Arbeitsort einer Holzfäller-/Sammlerhütte: "b:<Nummer des Gebäudes>".
static func hut_id(b: Node3D) -> String:
	return "b:%d" % b.get_instance_id()


static func hut_of(tree: SceneTree, zone_id: String) -> Node3D:
	for b in tree.get_nodes_in_group("buildings"):
		if hut_id(b) == zone_id:
			return b if b.built else null
	return null


## Gehört diese Fundstelle (Pilze/Fels) zum Arbeitsort?
static func node_in_zone(tree: SceneTree, zone_id: String, r: Node3D) -> bool:
	if zone_id.begins_with("b:"):
		var p := r.global_position
		return p.z >= CAMP_MIN_Z and p.distance_to(center(tree, zone_id)) <= Config.hut_radius
	return r.zone_id == zone_id


## Zone sicher zum Arbeiten: der Hain und die Hütten im Lager (Fackelpfähle draußen gestrichen, 19.12.).
static func is_lit(tree: SceneTree, zone_id: String) -> bool:
	if zone_id == "hain":
		return true   # der Hain hinter dem Lager ist sicher
	if zone_id.begins_with("b:"):
		return hut_of(tree, zone_id) != null   # Holzfäller-/Sammlerhütte im Lager
	return false


## Mittelpunkt der Zone (Fackelplatz).
static func center(tree: SceneTree, zone_id: String) -> Vector3:
	if zone_id == "hain":
		return ZoneDefs.GROVE["center"]
	if zone_id.begins_with("b:"):
		var h := hut_of(tree, zone_id)
		return h.global_position if h else Vector3.ZERO
	for z in ZoneDefs.ZONES:
		if z["id"] == zone_id:
			return z["center"]
	return Vector3.ZERO


static func zone_name(zone_id: String) -> String:
	if zone_id.begins_with("b:"):
		return "at the hut"
	for z in ZoneDefs.all_zones():
		if z["id"] == zone_id:
			return z["name"]
	return zone_id


## Belagerung droht oder läuft -> alle Bewohner bleiben in der Festung.
static func recalled(tree: SceneTree) -> bool:
	var s := tree.get_first_node_in_group("siege")
	return s != null and (s.active or s.omen_active())


## Nächster Baum mit Holz, der zu dieser Zone gehört (-1 = keiner): in den Zonen draußen im Umkreis der Mitte,
## im Hain überall südlich von ZoneDefs.GROVE_MIN_Z.
static func nearest_tree(tree: SceneTree, zone_id: String, slack := 0.0) -> int:
	var forest := tree.get_first_node_in_group("forest")
	if forest == null or zone_id == "":
		return -1
	if zone_id == "hain":
		return forest.nearest(ZoneDefs.GROVE["center"], 32.0 + slack, ZoneDefs.GROVE_MIN_Z)
	if zone_id.begins_with("b:"):
		return forest.nearest(center(tree, zone_id), Config.hut_radius + slack, CAMP_MIN_Z)
	return forest.nearest(center(tree, zone_id), Config.zone_radius - 1.5 + slack)


## Gehört dieser Baum (noch) zur Zone?
static func tree_in_zone(tree: SceneTree, zone_id: String, i: int) -> bool:
	var forest := tree.get_first_node_in_group("forest")
	if forest == null or not forest.has_wood(i):
		return false
	var p: Vector3 = forest.tree_pos(i)
	if zone_id == "hain":
		return p.z >= ZoneDefs.GROVE_MIN_Z
	if zone_id.begins_with("b:"):
		return p.z >= CAMP_MIN_Z and p.distance_to(center(tree, zone_id)) <= Config.hut_radius + 0.5
	return p.distance_to(center(tree, zone_id)) <= Config.zone_radius - 1.0
