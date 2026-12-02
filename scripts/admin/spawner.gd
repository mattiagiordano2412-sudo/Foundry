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
	var total := 0
	var center := hero.global_position if origin==Vector3.INF else origin
	var heading := hero.global_basis.z if direction==Vector3.ZERO else direction
	var profile: EnemyProfile = intelligence.profiles.get(archetype,intelligence.profiles[&"training"])
	if enemies.size() >= tuning.max_enemies:
		return 0
	for row in range(8):
		for step in range(13):
			if total >= number or enemies.size() >= tuning.max_enemies:
				return total
			var offset := 0.0 if step == 0 else ceilf(step/2.0) * (1 if step%2==1 else -1)
			var candidate := center+heading*(1.22+row*1.14)+heading.cross(Vector3.UP)*offset*1.09
			if absf(candidate.x) > 24 or absf(candidate.z) > 24:
				continue
			var from := Vector3(candidate.x, maxf(3.0,center.y+1.5), candidate.z)
			var floor := get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(from,from-Vector3.UP*5.0,1))
			if floor.is_empty() or floor.normal.y < 0.88 or absf(floor.position.y-center.y)>0.42:
				continue
			candidate = floor.position+Vector3.UP*0.022
			if too_close(candidate):
				continue
			query.transform.origin = candidate + Vector3.UP*0.88
			if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
				continue
			var enemy := SandboxDummy.new()
			enemy.name = "Dummy_%03d" % next_id
			enemy.position = to_local(candidate)
			enemy.rotation.y = atan2(heading.x,heading.z)+PI
			add_child(enemy)
			enemy.setup(next_id,tuning.low_power,profile,intelligence,team)
			enemy.infinite = infinite
			enemy.physical = physical
			enemy.can_recover = can_recover
			enemies.append(enemy)
			spawned.emit(enemy)
			next_id += 1
			total += 1
	return total

func too_close(point: Vector3) -> bool:
	if hero.global_position.distance_squared_to(point) < 0.90:
		return true
	for enemy in enemies:
		var other := enemy.ragdoll.bodies[0].global_position if enemy.ragdoll.running else enemy.global_position
		if other.distance_squared_to(point)<0.80:
			return true
	return false

func apply_options() -> void:
	for enemy in enemies:
		enemy.infinite = infinite
		enemy.physical = physical
		enemy.can_recover = can_recover

func clear() -> void:
	for enemy in enemies:
		intelligence.remove(enemy)
		remove_child(enemy)
		enemy.queue_free()
	enemies.clear()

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
