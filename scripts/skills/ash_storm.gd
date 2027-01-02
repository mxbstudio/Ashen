## Aschesturm (20. Chat): Wirbel aus Glut und Asche. Schadet allen Gegnern darin über Zeit, verlangsamt sie,
## und Brand springt im Sturm von einem Gegner auf die anderen über. Mit „Wanderwirbel“ folgt er dem Helden.
extends Node3D

var combat: Node
var radius := 3.0
var time_left := 3.0
var dps := 6.0
var follow: Node3D = null          # Wanderwirbel: folgt dem Helden
var ctx := {}
var _tick := 0.0
var _mats: Array[ShaderMaterial] = []
var _total := 3.0


func _ready() -> void:
	add_to_group("ash_storms")
	_total = time_left
	var storm := preload("res://shaders/asche_sturm.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var low := AshFx.material(storm)
	low.set_shader_parameter("ground", true)
	var disc := AshFx.node(self, plane, low)   # Strudel am Boden: so weit reicht der Schaden
	disc.scale = Vector3(radius * 2.0, 1.0, radius * 2.0)
	disc.position.y = 0.05
	var high := AshFx.material(storm, 1)
	var h := clampf(radius * 1.5, 3.2, 5.5)
	AshFx.node(self, AshFx.funnel(), high).scale = Vector3(radius, h, radius)
	_mats = [low, high, AshFx.flakes(self, 70, Vector3(radius, h, radius), false)]
	ImpactFx.shockwave(get_parent(), global_position + Vector3(0, 0.2, 0), 0.5)


func _process(delta: float) -> void:
	time_left -= delta
	if follow and is_instance_valid(follow):
		global_position = global_position.lerp(Vector3(follow.global_position.x, 0, follow.global_position.z), minf(1.0, delta * 6.0))
	var form := clampf(time_left / 0.45, 0.0, 1.0) * clampf((_total - time_left) / 0.3, 0.0, 1.0)
	for m in _mats:
		m.set_shader_parameter("form", form)
	if time_left <= 0.0 or combat == null or not is_instance_valid(combat):
		queue_free()
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	Lights.cold_flash(global_position, radius * 1.2, AshFx.EMBER, 0.9)
	var inside := []
	var burn_dps := 0.0
	for e in combat.enemies():
		var d := Vector2(e.global_position.x - global_position.x, e.global_position.z - global_position.z).length()
		if d <= radius + e.hit_radius:
			inside.append(e)
			if e.is_burning():
				burn_dps = maxf(burn_dps, 3.0)
	for e in inside:
		if not is_instance_valid(e) or not e.is_alive():
			continue
		combat.hit(e, dps * 0.5, ctx)
		if is_instance_valid(e) and e.is_alive():
			if e.has_method("slow"):
				e.slow(Config.ashstorm_slow)
			if burn_dps > 0.0 and not e.is_burning():
				e.ignite(burn_dps, Config.ember_burn_time)   # Brand springt über
