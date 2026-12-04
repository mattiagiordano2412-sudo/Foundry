class_name DummySpawner
extends Node3D

signal spawned(enemy: SandboxDummy)
var enemies: Array[SandboxDummy] = []
var hero: SandboxHero
var tuning: SandboxTuning
var infinite := false
var physical := true
var can_recover := true
var next_id := 1
var bounds := Rect2(-24, -24, 48, 48)
var intelligence: EnemyWorld
var placement := CapsuleShape3D.new()
var query := PhysicsShapeQueryParameters3D.new()

func setup(player: SandboxHero, settings: SandboxTuning, environment: EnemyWorld) -> void:
	hero = player
	tuning = settings
	intelligence = environment
	placement.height = 1.70
	placement.radius = 0.39
	query.shape = placement
	query.collision_mask = 1 | 2 | 8

func spawn(number: int, archetype: StringName = &"training", team: StringName = &"",
		origin := Vector3.INF, direction := Vector3.ZERO) -> int:
	var center := hero.global_position if origin==Vector3.INF else origin
	var heading := hero.global_basis.z if direction==Vector3.ZERO else direction
	var profile: EnemyProfile = intelligence.profiles.get(archetype,intelligence.profiles[&"training"])
	var slots := find_slots(mini(number,tuning.max_enemies-enemies.size()),center,heading)
	for point in slots:
		spawn_at(point,heading,profile,team)
	return slots.size()

func spawn_all_types() -> int:
	var profiles := intelligence.profiles.values()
	if profiles.is_empty() or profiles.size()+enemies.size()>tuning.max_enemies:
		return 0
	var height := 1.70
	for profile: EnemyProfile in profiles:
		height = maxf(height,1.69*profile.size)
	var center := hero.global_position
	var heading := hero.global_basis.z
	placement.height = height
	var slots := find_slots(profiles.size(),center,heading)
	if slots.size()<profiles.size():
		slots.append_array(find_slots(profiles.size()-slots.size(),center,-heading,slots))
	placement.height = 1.70
	if slots.size()!=profiles.size():
		return 0
	for i in profiles.size():
		spawn_at(slots[i],heading,profiles[i],&"")
	return slots.size()

func spawn_task_force() -> Array[SandboxDummy]:
	var squad: Array[SandboxDummy] = []
	var roster := TaskForceEncounter.ROSTER
	if enemies.size() + roster.size() > tuning.max_enemies:
		return squad
	var heading := hero.global_basis.z
	var center := hero.global_position + heading * 3.2
	var prior_height := placement.height
	placement.height = 1.90
	var slots := find_slots(roster.size(), center, heading)
	placement.height = prior_height
	if slots.size() == roster.size():
		for i in roster.size():
			squad.append(spawn_at(slots[i], heading, intelligence.profiles[roster[i]], &"task_force"))
	return squad

func find_slots(number: int, center: Vector3, heading: Vector3,
		reserved := PackedVector3Array()) -> PackedVector3Array:
	var slots := PackedVector3Array()
	var space := get_world_3d().direct_space_state
	for row in range(8):
		for step in range(13):
			if slots.size()>=number:
				return slots
			var offset := 0.0 if step == 0 else ceilf(step/2.0) * (1 if step%2==1 else -1)
			var candidate := center+heading*(1.22+row*1.14)+heading.cross(Vector3.UP)*offset*1.09
			if not bounds.has_point(Vector2(candidate.x,candidate.z)):
				continue
			var from := Vector3(candidate.x, maxf(3.0,center.y+1.5), candidate.z)
			var floor := space.intersect_ray(
				PhysicsRayQueryParameters3D.create(from,from-Vector3.UP*5.0,1))
			if floor.is_empty() or floor.normal.y < 0.88 or absf(floor.position.y-center.y)>0.42:
				continue
			candidate = floor.position+Vector3.UP*0.022
			if too_close(candidate,reserved):
				continue
			query.transform.origin = candidate + Vector3.UP*(placement.height*.5+.03)
			if not space.intersect_shape(query,1).is_empty():
				continue
			slots.append(candidate)
	return slots

func spawn_at(point: Vector3, heading: Vector3, profile: EnemyProfile, team: StringName) -> SandboxDummy:
	var enemy := SandboxDummy.new()
	enemy.name = "Dummy_%03d" % next_id
	enemy.position = to_local(point)
	enemy.rotation.y = atan2(heading.x,heading.z)+PI
	add_child(enemy)
	enemy.setup(next_id,tuning.low_power,profile,intelligence,team)
	enemy.infinite = infinite
	enemy.physical = physical
	enemy.can_recover = can_recover
	enemies.append(enemy)
	next_id += 1
	spawned.emit(enemy)
	return enemy

func too_close(point: Vector3, reserved := PackedVector3Array()) -> bool:
	if hero.global_position.distance_squared_to(point) < 0.90:
		return true
	for enemy in enemies:
		var other := enemy.ragdoll.bodies[0].global_position if enemy.ragdoll.running else enemy.global_position
		if other.distance_squared_to(point)<0.80:
			return true
	for other in reserved:
		if other.distance_squared_to(point)<0.80:
			return true
	return false

func apply_options() -> void:
	for enemy in enemies:
		enemy.infinite = infinite
		enemy.physical = physical
		enemy.can_recover = can_recover

func despawn(enemy: SandboxDummy) -> void:
	if enemies.has(enemy):
		enemies.erase(enemy)
		intelligence.remove(enemy)
		remove_child(enemy)
		enemy.queue_free()

func clear() -> void:
	while not enemies.is_empty():
		despawn(enemies.back())

func rivals(count: int) -> int:
	var total := 0
	var split := maxi(1,count/2)
	var lineup := [&"brawler",&"brute",&"runner",&"guard",&"gunner",&"coward"]
	var origin := hero.global_position+hero.global_basis.z*4.4
	var right := hero.global_basis.x
	for team in [&"red",&"blue"]:
		var side := 1.0 if team==&"red" else -1.0
		var members := split+int(team==&"red" and count%2!=0)
		for i in members:
			var line := hero.global_basis.z*float(i/2)*1.25
			var anchor := origin+right*(3.25+float(i%2)*2.1)*side+line
			total += spawn(1,lineup[i%lineup.size()],team,anchor,right*side)
	return total


func mixed(count: int) -> int:
	var total := 0
	var lineup := [&"brawler",&"brute",&"runner",&"guard",&"gunner",&"coward",&"guard_armed"]
	for i in count:
		total += spawn(1,lineup[i%lineup.size()])
	return total
