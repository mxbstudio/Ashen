## Trupp (24. Chat, Wunsch Max): Belagerer erscheinen nicht mehr direkt vor dem Tor, sondern sammeln sich weit draußen
## im Dunkeln (etwa am Bildschirmrand) und rücken als geschlossener Trupp an. Erst kurz vor dem Ziel – oder sobald einer
## von ihnen getroffen wird – lösen sie die Reihen und stürmen los (dann gilt wieder das gewohnte Verhalten).
## Aufstellung: Schildträger vorn, Brecher in der Mitte, Schleuderer hinten.
## Wird von siege.gd erzeugt und jeden Frame mit step() bewegt; die Gegner fragen slot() nach ihrem Platz.
extends RefCounted

var members: Array = []
var center := Vector3.ZERO       # Mitte der vorderen Reihe
var goal := Vector3.ZERO         # dorthin marschiert der Trupp
var charge_dist := 12.0          # so nah am Ziel: Reihen lösen, losstürmen
var heading := Vector3(0, 0, 1)  # Marschrichtung
var vel := Vector3.ZERO          # Marschtempo (Vektor) – die Gegner laufen mit
var charging := false
var age := 0.0
var per_row_fix := 0             # 27. Chat: Belagerungszug – feste Breite (0 = wie bisher 3 oder 4)
var row_gap := 0.8               # Abstand zwischen den Reihen
var column := false              # 27. Chat: langer Zug (darf länger marschieren)


func add(e: Node3D) -> void:
	members.append(e)
	e.squad = self


## Reihen bilden und alle auf ihre Plätze stellen (nach dem Erscheinen aller Mitglieder).
func arrange() -> void:
	var to := goal - center
	to.y = 0.0
	if to.length() > 0.1:
		heading = to.normalized()
	var order := members.duplicate()
	order.sort_custom(func(a, b): return _rank(a) < _rank(b))
	var per_row := per_row_fix if per_row_fix > 0 else (4 if order.size() > 6 else 3)
	var spacing := 1.7 if column else 1.9
	var back := 0.0
	var i := 0
	while i < order.size():
		var row := order.slice(i, mini(i + per_row, order.size()))
		var row_depth := 0.0
		for e in row:
			row_depth = maxf(row_depth, e.hit_radius)
		var w := (row.size() - 1) * spacing
		for j in row.size():
			var e: Node3D = row[j]
			e.squad_offset = Vector3(-w / 2.0 + j * spacing + randf_range(-0.25, 0.25), 0, back + row_depth)
			e.global_position = slot(e)
		back += row_depth * 2.0 + row_gap
		i += per_row


## Schildträger vorn, dann die Masse, Brecher in der Mitte, Schleuderer ganz hinten.
func _rank(e: Node3D) -> int:
	var p: String = e.get_script().resource_path if e.get_script() else ""
	if p.ends_with("shieldbearer.gd"):
		return 0
	if p.ends_with("breaker.gd"):
		return 2
	if p.ends_with("slinger.gd"):
		return 3
	return 1


## Wo steht dieses Mitglied gerade in der Aufstellung?
func slot(e: Node3D) -> Vector3:
	var right := Vector3(-heading.z, 0, heading.x)
	var o: Vector3 = e.squad_offset
	return center + right * o.x - heading * o.z


func step(delta: float) -> void:
	if charging:
		return
	age += delta
	var alive := []
	for e in members:
		if is_instance_valid(e) and e.is_alive() and not e.is_converted() and e.squad == self:
			alive.append(e)
	if alive.is_empty():
		charging = true
		return
	var spd := INF
	for e in alive.duplicate():
		# Getroffen oder gereizt (der Held, ein Turm, eine Falle …): die Reihen lösen sich, alle stürmen los
		if e.hp < e.max_hp - 0.01 or e.get("_provoked_t") > 0.0:
			if column:
				e.squad = null   # 27. Chat: im langen Zug stürmt nur, wer getroffen wurde – der Zug marschiert weiter
				continue
			charge()
			return
		spd = minf(spd, e.speed)
	if spd == INF:
		charging = true
		return
	var to := goal - center
	to.y = 0.0
	if column:
		# 27. Chat: langer Zug – jede Reihe löst sich erst, wenn sie selbst nah genug am Tor ist; der Rest marschiert weiter
		if age > Config.siege_march_max * 3.0:
			charge()
			return
		for e in alive:
			if e.squad == self and (slot(e) - goal).length() <= charge_dist:
				e.squad = null
		if to.length() > charge_dist:
			heading = heading.lerp(to.normalized(), clampf(delta * 1.5, 0.0, 1.0)).normalized()
		vel = heading * spd * Config.siege_march_speed
		center += vel * delta
		return
	if to.length() <= charge_dist or age > Config.siege_march_max:
		charge()
		return
	heading = heading.lerp(to.normalized(), clampf(delta * 1.5, 0.0, 1.0)).normalized()
	vel = heading * spd * Config.siege_march_speed
	center += vel * delta


func charge() -> void:
	if charging:
		return
	charging = true
	vel = Vector3.ZERO
	for e in members:
		if is_instance_valid(e) and e.get("squad") == self:
			e.squad = null
