## Baut den Helden „Wächter“ aus Max' Bild-zu-3D-Modell (18.12., quelle/waechter_weiss.glb, weiß, ohne Skelett):
## Bodenplatte weg, auf 1,83 m (Größe im Bild) skalieren, glatte Normalen, an das Skelett der UAL-Puppe binden
## (Arme hängen im Modell → Bindehaltung = Puppe mit gesenkten Armen), Max' Vorder-/Rückbild als UV/UV2 projizieren.
## Ergebnis: assets/look/figur/waechter.res (Mesh) + waechter_skin.res. Aufruf:
##   godot --headless --path . -s tools/figur/waechter_bauen.gd
extends SceneTree

const SRC := "res://tools/figur/quelle/waechter_weiss.glb"
const HEIGHT := 1.83        # m, wie die Figur im Bild (moench_vorne.jpg: 935 px)
const PX := 511.0           # Bildpunkte je Meter
const FOOT := 982.0         # Bildzeile der Fußsohlen
const ARM := 1.13           # A-Haltung: Arme so weit gesenkt (rad)
const HIP := 0.95           # darunter: Kutte (Becken + Oberschenkel gemischt)
const ANKLE := 0.13         # darunter: Füße

var sk: Skeleton3D
var pose := {}              # Knochen → globale Bindehaltung (Puppe, Arme gesenkt)


func _init() -> void:
	var pup := (load("res://assets/look/figur/puppe.glb") as PackedScene).instantiate()
	sk = pup.find_children("*", "Skeleton3D", true, false)[0]
	_bind_pose()
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(ProjectSettings.globalize_path(SRC), st)
	var a: Array = st.get_meshes()[0].mesh.get_surface_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	# Bodenplatte: Dreiecke ganz unten
	var lo := INF
	var hi := -INF
	for p in v:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	var keep := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		if (v[idx[t]].y + v[idx[t + 1]].y + v[idx[t + 2]].y) / 3.0 > lo + 0.02:
			keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
	idx = keep
	var foot := INF
	for i in idx:
		foot = minf(foot, v[i].y)
	var s := HEIGHT / (hi - foot)
	var cx := 0.0
	var cz := 0.0
	var nc := 0
	for p in v:   # Mitte aus dem Rumpf (Höhe 1,0–1,3 m)
		var y := (p.y - foot) * s
		if y > 1.0 and y < 1.3:
			cx += p.x
			cz += p.z
			nc += 1
	cx /= nc
	cz /= nc
	var hip_z: float = pose["spine_02"].origin.z
	for i in v.size():
		v[i] = Vector3((v[i].x - cx) * s, (v[i].y - foot) * s, (v[i].z - cz) * s + hip_z)
	# Indizes verdichten (Plattenpunkte fallen weg)
	var remap := {}
	var nv := PackedVector3Array()
	for t in idx.size():
		if not remap.has(idx[t]):
			remap[idx[t]] = nv.size()
			nv.append(v[idx[t]])
		idx[t] = remap[idx[t]]
	v = nv
	var n := _normals(v, idx)
	var skin := Skin.new()
	var bones := ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "clavicle_r",
			"upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r",
			"thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]
	for b in bones:
		skin.add_named_bind(b, pose[b].affine_inverse())
	var seg := {}
	for b in bones:
		seg[b] = _segment(b)
	var bo := PackedInt32Array()
	var we := PackedFloat32Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var w_all := []
	for i in v.size():
		w_all.append(_weights(v[i], bones, seg))
	w_all = _smooth(w_all, idx, v.size(), 8)
	for i in v.size():
		var w: Dictionary = w_all[i]
		var top: Array = w.keys()
		top.sort_custom(func(x, y): return w[x] > w[y])
		top = top.slice(0, 4)
		var sum := 0.0
		for b in top:
			sum += w[b]
		for k in 4:
			bo.append(bones.find(top[k]) if k < top.size() else 0)
			we.append(w[top[k]] / sum if k < top.size() else 0.0)
		var y := (FOOT - v[i].y * PX) / 1024.0
		uv.append(Vector2(0.5 + v[i].x * PX / 1024.0, y))
		uv2.append(Vector2(0.5 - v[i].x * PX / 1024.0, y))
		col.append(Color(smoothstep(-0.3, 0.3, n[i].z), 0, 0))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_BONES] = bo
	arr[Mesh.ARRAY_WEIGHTS] = we
	arr[Mesh.ARRAY_INDEX] = idx
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(25.0, 60.0, [])
	var mesh := im.get_mesh()
	print("Punkte ", v.size(), ", Dreiecke ", idx.size() / 3, ", Höhe ", HEIGHT)
	ResourceSaver.save(mesh, "res://assets/look/figur/waechter.res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(skin, "res://assets/look/figur/waechter_skin.res")
	pup.free()
	quit()


## Puppe in Ruhehaltung, Armketten um die Schulter gesenkt (wie das Modell).
func _bind_pose() -> void:
	for i in sk.get_bone_count():
		var b := sk.get_bone_name(i)
		var g := sk.get_bone_global_rest(i)
		var side := _side(i)
		if side != 0:
			var sh := sk.get_bone_global_rest(sk.find_bone("upperarm_l" if side > 0 else "upperarm_r")).origin
			var r := Transform3D(Basis(Vector3.BACK, -ARM * side), Vector3.ZERO)
			g = Transform3D(Basis.IDENTITY, sh) * r * Transform3D(Basis.IDENTITY, -sh) * g
		pose[b] = g


func _side(bone: int) -> int:
	var b := bone
	while b >= 0:
		var n := sk.get_bone_name(b)
		if n == "upperarm_l":
			return 1
		if n == "upperarm_r":
			return -1
		b = sk.get_bone_parent(b)
	return 0


## Knochen als Strecke: vom Gelenk zum Kind-Gelenk (Kopf/Hand/Fuß: kurzes Stück weiter).
func _segment(b: String) -> Array:
	var child := {"pelvis": "spine_01", "spine_01": "spine_02", "spine_02": "spine_03", "spine_03": "neck_01",
			"neck_01": "Head", "clavicle_l": "upperarm_l", "clavicle_r": "upperarm_r", "upperarm_l": "lowerarm_l",
			"lowerarm_l": "hand_l", "upperarm_r": "lowerarm_r", "lowerarm_r": "hand_r", "thigh_l": "calf_l",
			"calf_l": "foot_l", "thigh_r": "calf_r", "calf_r": "foot_r", "foot_l": "ball_l", "foot_r": "ball_r"}
	var p0: Vector3 = pose[b].origin
	if child.has(b):
		return [p0, pose[child[b]].origin]
	if b == "Head":
		return [p0, p0 + Vector3(0, 0.22, 0)]
	var lo: Vector3 = pose["lowerarm_" + b.right(1)].origin   # Hand: in Armrichtung weiter
	return [p0, p0 + (p0 - lo).normalized() * 0.14]


static func _dist(p: Vector3, s: Array) -> float:
	var a: Vector3 = s[0]
	var d: Vector3 = s[1] - a
	var t := clampf((p - a).dot(d) / maxf(d.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + d * t)


## Gewichte eines Punkts: Kutte unterhalb der Hüfte = Becken/Oberschenkel nach Seite und Höhe (sonst reißt sie
## zwischen den Beinen auf), Füße = Unterschenkel/Fuß, sonst nächste Knochen (Arme nur, wenn deutlich näher).
func _weights(p: Vector3, bones: Array, seg: Dictionary) -> Dictionary:
	var d := {}
	for b in bones:
		d[b] = _dist(p, seg[b])
	var arm := INF
	var body := INF
	for b in bones:
		if b.contains("arm_") or b.begins_with("hand"):
			arm = minf(arm, d[b])
		elif not b.begins_with("thigh") and not b.begins_with("calf") and not b.begins_with("foot"):
			body = minf(body, d[b])
	var w := {}
	if arm < 0.13 and arm < body * 0.8:
		for b in bones:
			if b.contains("arm_") or b.begins_with("hand") or b.begins_with("clavicle"):
				w[b] = 1.0 / pow(maxf(d[b], 0.01), 6.0)
		return w
	if p.y < ANKLE:
		var sd := "l" if p.x > 0.0 else "r"
		return {"foot_" + sd: 0.6, "calf_" + sd: 0.4}
	if p.y < HIP:
		var t := clampf((HIP - p.y) / (HIP - ANKLE), 0.0, 1.0)
		var leg := t * 0.85
		var side := clampf(p.x * 5.0, -1.0, 1.0)
		var mid := leg * 0.5 * (1.0 - absf(side))
		var calf := clampf((t - 0.6) * 1.5, 0.0, 0.5) * (1.0 - absf(side) * 0.0)
		return {"pelvis": 1.0 - leg + 0.001, "thigh_l": (leg * maxf(side, 0.0) + mid) * (1.0 - calf) + 0.001,
				"thigh_r": (leg * maxf(-side, 0.0) + mid) * (1.0 - calf) + 0.001,
				"calf_l": calf * leg * maxf(side, 0.0) + 0.0001, "calf_r": calf * leg * maxf(-side, 0.0) + 0.0001}
	for b in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "clavicle_r"]:
		w[b] = 1.0 / pow(maxf(d[b], 0.01), 6.0)
	return w


## Gewichte über Nachbarpunkte glätten (weiche Übergänge an Schultern und Hüfte).
func _smooth(w_all: Array, idx: PackedInt32Array, n: int, rounds: int) -> Array:
	for i in n:   # normieren
		var s := 0.0
		for b in w_all[i]:
			s += w_all[i][b]
		for b in w_all[i]:
			w_all[i][b] /= s
	var nb := []
	nb.resize(n)
	for i in n:
		nb[i] = {}
	for t in range(0, idx.size(), 3):
		for k in 3:
			nb[idx[t + k]][idx[t + (k + 1) % 3]] = true
			nb[idx[t + (k + 1) % 3]][idx[t + k]] = true
	for r in rounds:
		var out := []
		for i in n:
			var acc: Dictionary = w_all[i].duplicate()
			for j in nb[i]:
				for b in w_all[j]:
					acc[b] = acc.get(b, 0.0) + w_all[j][b]
			var s := 0.0
			for b in acc:
				s += acc[b]
			for b in acc:
				acc[b] /= s
			out.append(acc)
		w_all = out
	return w_all


static func _normals(v: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var n := PackedVector3Array()
	n.resize(v.size())
	for t in range(0, idx.size(), 3):
		var f := (v[idx[t + 2]] - v[idx[t]]).cross(v[idx[t + 1]] - v[idx[t]])
		for k in 3:
			n[idx[t + k]] += f
	var out := 0.0   # zeigen die Normalen nach außen? (sonst Wicklung andersherum)
	for i in n.size():
		n[i] = n[i].normalized()
		out += n[i].dot(Vector3(v[i].x, 0, v[i].z - 0.0))
	if out < 0.0:
		for i in n.size():
			n[i] = -n[i]
	return n
