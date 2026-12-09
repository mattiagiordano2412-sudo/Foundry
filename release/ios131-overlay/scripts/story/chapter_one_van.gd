extends AnimatableBody3D
## Uses a native moving platform for the approach and roof contact.
const VAN := preload("res://assets/vehicles/work_van.glb")
const CRASH_CONTACT := preload("res://assets/audio/heavy_contact.wav")
const CONTACT_POINT := Vector3(0, .98, 2.19)
const START_RANGE := 24.0
const SPOT_RANGE := 42.0
const LANE_OFFSET := 2.0
const ROUTE_LENGTH := 62.0
const ROOF_AGENT_LAYER := 1 << 28
signal impact

var route := Curve3D.new()
var distance := 0.0
var speed := 0.0
var moving := false
var reached_junction := false
var visual: Node3D
var roof: Marker3D
var boarding := false
var boarded := false
var roof_ticks := 0
var world: Node3D
var agent: SandboxDummy
var cleared := false
var missed := false
var off_roof_time := 0.0
var miss_reason := ""

func install(island: Node3D, motel: Vector3) -> bool:
	var start := Vector2(motel.x, motel.z)
	var choice := choose_road(island.map_features, start)
	if choice.is_empty():
		return false
	var corridor: PackedVector2Array = choice.points
	var previous := Vector3.INF
	var length := 0.0
	route.bake_interval = .2
	for i in range(1, corridor.size()):
		var first := corridor[i - 1]
		var second := corridor[i]
		var along := first.direction_to(second)
		var metres := first.distance_to(second)
		if metres < .1:
			continue
		var samples := maxi(1, ceili(metres / 2.8))
		for step in range(0 if i == 1 else 1, samples + 1):
			var point := first.lerp(second, float(step) / samples)
			var on_lane := point - along.orthogonal() * LANE_OFFSET
			var base := Vector3(on_lane.x, island.road_height(on_lane, choice.width), on_lane.y)
			var below := PhysicsRayQueryParameters3D.create(base + Vector3.UP * 1.15, base - Vector3.UP * .7, 1)
			var hit := get_world_3d().direct_space_state.intersect_ray(below)
			if hit.is_empty():
				return false
			var ground: Vector3 = hit.position
			ground.y += .035
			if previous.is_finite():
				length += previous.distance_to(ground)
			route.add_point(ground)
			previous = ground
			if length >= ROUTE_LENGTH:
				break
		if length >= ROUTE_LENGTH:
			break
	if length < 34.0:
		return false
	collision_layer = 1
	collision_mask = 0
	sync_to_physics = false
	hull(Vector3(0, 1.18, -.03), Vector3(1.91, 2.10, 4.42))
	# A sloped collision spans the rear ladder rungs. The bottom is
	# raised so the player jumps onto it before walking up to the roof.
	var foot := Vector3(0, .34, -4.92)
	var top := Vector3(0, 2.53, -1.96)
	var climb := Basis(Vector3.RIGHT, -atan2(top.y - foot.y, top.z - foot.z))
	var ladder := CollisionShape3D.new()
	var ramp := BoxShape3D.new()
	ramp.size = Vector3(1.25, .085, foot.distance_to(top))
	ladder.shape = ramp
	ladder.transform = Transform3D(climb, foot.lerp(top, .5) - climb.y * .043)
	add_child(ladder)
	var deck := Vector3(0, 2.23, -1.16)
	var deck_angle := Basis(Vector3.RIGHT, -atan2(deck.y - top.y, deck.z - top.z))
	var landing := CollisionShape3D.new()
	var bridge := BoxShape3D.new()
	bridge.size = Vector3(1.25, .085, top.distance_to(deck))
	landing.shape = bridge
	landing.transform = Transform3D(deck_angle, top.lerp(deck, .5) - deck_angle.y * .043)
	add_child(landing)
	roof = Marker3D.new()
	roof.name = "BoardingRoof"
	roof.position = Vector3(0, 2.26, -.4)
	add_child(roof)
	visual = VAN.instantiate() as Node3D
	add_child(visual)
	for side: int in [-1, 1]:
		var label := Label3D.new()
		label.text = "TASK FORCE"
		label.font_size = 30
		label.pixel_size = .006
		label.outline_size = 8
		label.modulate = Color("#eed6b6")
		label.position = Vector3(side * 1.02, 1.43, -.35)
		label.rotation.y = side * PI * .5
		label.double_sided = false
		visual.add_child(label)
	for i in 9:
		var rung := MeshInstance3D.new()
		var step := BoxMesh.new()
		step.size = Vector3(1.26, .075, .095)
		rung.mesh = step
		rung.position = foot.lerp(top, float(i) / 8.)
		add_child(rung)
	# The roof rack gives both fighters a physical edge. The ladder
	# remains open at the back for an eventual dismount.
	for edge: Vector3 in [Vector3(-.92, 2.46, 0), Vector3(.92, 2.46, 0), Vector3(0, 2.46, 2.0)]:
		var dimensions := Vector3(.10, .45, 4.12) if not is_zero_approx(edge.x) else Vector3(1.9, .45, .11)
		hull(edge, dimensions)
		var bar := MeshInstance3D.new()
		var beam := BoxMesh.new()
		beam.size = Vector3(dimensions.x, .075, dimensions.z)
		bar.mesh = beam
		bar.position = edge + Vector3.UP * .17
		add_child(bar)
	# Keep the pursuing agent out of the boarding ramp. It uses a
	# mission-only rail; the player can always walk back down the ladder.
	var rail := StaticBody3D.new()
	rail.collision_layer = ROOF_AGENT_LAYER
	rail.collision_mask = 0
	var rail_shape := CollisionShape3D.new()
	var wall := BoxShape3D.new()
	wall.size = Vector3(1.9, .85, .12)
	rail_shape.shape = wall
	rail_shape.position = Vector3(0, 2.64, -1.32)
	rail.add_child(rail_shape)
	add_child(rail)
	update_pose()
	return true

func hull(at: Vector3, dimensions: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collider.shape = shape
	collider.position = at
	add_child(collider)

func near_rear(player: Vector3) -> bool:
	var local := to_local(player)
	return absf(local.x) < 2.0 and local.z > -6.70 and local.z < -1.7 and local.y < 1.75

func supported_on_roof(hero: CharacterBody3D, riding := false) -> bool:
	var at := to_local(hero.global_position)
	if not hero.is_on_floor() or at.y < 2.03 or at.y > (2.90 if riding else 2.39):
		return false
	if absf(at.x) > (1.12 if riding else .99) or at.z < (-2.35 if riding else -1.85) or at.z > 2.13:
		return false
	var origin := hero.global_position + Vector3.UP * .12
	var ray := PhysicsRayQueryParameters3D.create(origin, origin - Vector3.UP * .55, 1, [hero.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).get("collider") == self

static func choose_road(features: Array, from: Vector2) -> Dictionary:
	var best := INF
	var choice := {}
	for feature: Dictionary in features:
		if feature.get("kind") != "roads":
			continue
		var width: float = feature.get("width", 0.0)
		if width < 9.0:
			continue
		var points: PackedVector2Array = feature.get("points", PackedVector2Array())
		var left := 0.0
		for i in range(points.size() - 2, -1, -1):
			var closest := Geometry2D.get_closest_point_to_segment(from, points[i], points[i + 1])
			var onward := closest.distance_to(points[i + 1]) + left
			left += points[i].distance_to(points[i + 1])
			if onward < ROUTE_LENGTH:
				continue
			var distance_squared := from.distance_squared_to(closest)
			if distance_squared < best and distance_squared < 44.0 * 44.0:
				best = distance_squared
				var corridor: PackedVector2Array = points.slice(i + 1)
				corridor.insert(0, closest)
				choice = {"points": corridor, "width": width}
	return choice

func advance(delta: float, player: Vector3, hero: CharacterBody3D, on_foot: bool, requested: bool) -> void:
	if reached_junction:
		return
	if missed:
		if not requested or not on_foot or not near_rear(player):
			return
		reset_fight()
		boarding = true
	if not boarded:
		if requested and on_foot and near_rear(player):
			boarding = true
		if not on_foot or global_position.distance_to(player) > 9.0:
			boarding = false
		roof_ticks = roof_ticks + 1 if on_foot and supported_on_roof(hero) else 0
		if roof_ticks >= 3:
			boarded = true
			spawn_agent()
	elif not cleared:
		off_roof_time = 0.0 if on_foot and supported_on_roof(hero, true) else off_roof_time + delta
		var agent_fell := is_instance_valid(agent) and not cleared and to_local(agent.global_position).y < 1.0
		if off_roof_time > .85 or agent_fell:
			miss_reason = "agent" if agent_fell else "player"
			reset_fight()
			missed = true
			speed = 0.0
			return
	if not moving and global_position.distance_to(player) < START_RANGE:
		moving = true
	if not moving or reached_junction:
		return
	var end := route.get_baked_length()
	var stop_at := end if boarded and cleared else end - 9.0
	var remain := stop_at - distance
	var separation := global_position.distance_to(player)
	var pace := (3.3 if separation < 16.0 else 0.0) if cleared else (1.05 if boarded else (.55 if boarding else (0.0 if separation > 13.0 else 1.65)))
	if boarded and not cleared and off_roof_time > .20:
		pace = 0.0
	speed = move_toward(speed, pace if cleared else minf(pace, maxf(.45, remain * 1.15)), delta * 7.0)
	distance = minf(distance + speed * delta, stop_at)
	reached_junction = distance >= end - .02
	update_pose()
	# Only the render mesh braces for the hit. The player stays on the native deck.
	var warning := (1.0 - smoothstep(.35, 2.45, end - distance)) if cleared else 0.0
	visual.rotation = Vector3(.045, 0, -.018) * warning
	if reached_junction:
		speed = 0.0
		play_crash()
		impact.emit()

func play_crash() -> void:
	var recoil := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	recoil.tween_property(visual, "rotation", Vector3(.173, .043, -.056), .075).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	recoil.parallel().tween_property(visual, "position:z", -.14, .075)
	recoil.tween_property(visual, "rotation", Vector3(-.064, -.021, .034), .19).set_trans(Tween.TRANS_SINE)
	recoil.parallel().tween_property(visual, "position:z", -.055, .19)
	recoil.tween_property(visual, "rotation", Vector3(.041, .019, -.016), .42).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	recoil.parallel().tween_property(visual, "position:z", -.09, .42)
	if world.settings.sound:
		var thud := AudioStreamPlayer3D.new()
		thud.stream = CRASH_CONTACT
		thud.position = CONTACT_POINT
		thud.pitch_scale = .68
		thud.unit_size = 8.0
		thud.max_distance = 42.0
		add_child(thud)
		thud.finished.connect(thud.queue_free)
		thud.play()
	var low_power: bool = world.settings.low_power
	var spark := StandardMaterial3D.new()
	spark.albedo_color = Color("#ffd19a")
	spark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var shard := BoxMesh.new()
	shard.material = spark
	shard.size = Vector3(.034, .034, .38)
	for index in (4 if low_power else 7):
		var side := -1.0 if index % 2 == 0 else 1.0
		var fan := Vector3(side * (.84 + index * .13), .52 + (index % 3) * .34, -.62)
		var streak := MeshInstance3D.new()
		streak.mesh = shard
		streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		streak.position = CONTACT_POINT + Vector3(side * (.80 + index * .04), .19, -.04)
		add_child(streak)
		streak.look_at(to_global(streak.position + fan))
		var spray := streak.create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		spray.tween_property(streak, "position", streak.position + fan, .22 + index * .016)
		spray.tween_property(streak, "scale", Vector3.ONE * .08, .24 + index * .016)
		spray.chain().tween_callback(streak.queue_free)
	var puff := SphereMesh.new()
	puff.radial_segments = 6
	puff.rings = 3
	for index in (3 if low_power else 5):
		var dust := StandardMaterial3D.new()
		dust.albedo_color = Color(.78, .68, .55, .50)
		dust.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dust.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var cloud := MeshInstance3D.new()
		cloud.mesh = puff
		cloud.material_override = dust
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var side := -1.0 if index % 2 == 0 else 1.0
		cloud.position = Vector3(side * (.68 + index * .16), .24 + index * .13, 2.08)
		cloud.scale = Vector3.ONE * .38
		add_child(cloud)
		var drift := cloud.create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		var span := .44 + index * .055
		drift.tween_property(cloud, "position", cloud.position + Vector3(side * 1.17, .65, -.73), span)
		drift.tween_property(cloud, "scale", Vector3(1.08, .64, .79), span)
		drift.tween_property(dust, "albedo_color:a", 0.0, span)
		drift.chain().tween_callback(cloud.queue_free)

func spawn_agent() -> void:
	var profile: EnemyProfile = world.intelligence.profiles[&"task_standard"]
	agent = world.spawner.spawn_at(to_global(Vector3(0, 2.26, 1.46)), global_basis.z, profile, &"task_force")
	agent.physical = false
	agent.collision_mask |= ROOF_AGENT_LAYER
	agent.neutralized.connect(agent_down, CONNECT_ONE_SHOT)

func agent_down(_enemy: SandboxDummy) -> void:
	cleared = true

func reset_fight() -> void:
	if is_instance_valid(agent):
		world.spawner.despawn(agent)
	agent = null
	cleared = false
	missed = false
	boarded = false
	boarding = false
	roof_ticks = 0
	off_roof_time = 0.0

func update_pose() -> void:
	global_position = route.sample_baked(distance)
	var end := route.get_baked_length()
	var behind := route.sample_baked(maxf(0.0, distance - .55))
	var ahead := route.sample_baked(minf(end, distance + .55))
	var heading := (ahead - behind).slide(Vector3.UP)
	if heading.length_squared() > .0001:
		rotation.y = atan2(heading.x, heading.z)
