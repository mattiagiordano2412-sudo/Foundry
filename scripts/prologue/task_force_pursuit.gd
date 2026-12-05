class_name TaskForcePursuit
extends RefCounted

enum State { CLEAR, SIGHTED, SEARCHING }

const SEARCH_SECONDS := 6.0
const SIGHT_RANGE := 37.0

var state := State.CLEAR
var level := 0
var search_left := 0.0
var elapsed := 0.0
var last_seen := Vector3.ZERO
var pursuers: Array[PrologueCar] = []
var paths: Array[EnemyNavigation] = []
var siren: AudioStreamWAV
var visibility_ray := PhysicsRayQueryParameters3D.new()
const RoadIndex := preload("res://scripts/prologue/pursuit_road_index.gd")
var road_index := RoadIndex.new()
var road_hints := PackedInt32Array()
var target_road_point := Vector2.INF
var target_road_index := 0
var road := PackedVector2Array():
	set(value):
		road = value
		road_index.set_points(road)
		road_hints.fill(0)
		target_road_point = Vector2.INF


func start(vehicles: Array[PrologueCar], point: Vector3, alarm: AudioStreamWAV) -> void:
	state = State.SIGHTED
	level = 3
	search_left = SEARCH_SECONDS
	last_seen = point
	pursuers = vehicles
	siren = alarm
	paths.clear()
	road_hints.resize(pursuers.size())
	road_hints.fill(0)
	target_road_point = Vector2.INF
	target_road_index = 0
	visibility_ray.collision_mask = 1
	visibility_ray.hit_from_inside = true
	for car in pursuers:
		paths.append(EnemyNavigation.new())


func tick(delta: float, target: SandboxVehicle, world: EnemyWorld) -> void:
	if state == State.CLEAR:
		return
	elapsed += delta
	if can_see(target, world):
		last_seen = target.global_position
		search_left = SEARCH_SECONDS
		state = State.SIGHTED
		level = 3
	else:
		state = State.SEARCHING
		search_left = maxf(0.0, search_left - delta)
		level = ceili(search_left * 3.0 / SEARCH_SECONDS)
		if level == 0:
			state = State.CLEAR
	if road.size()>1:
		var target_on_map := Vector2(last_seen.x,last_seen.z)
		# Both patrols share exactly the same road point; during SEARCHING it
		# is unchanged until the player is spotted again.
		if target_on_map!=target_road_point:
			target_road_point = target_on_map
			target_road_index = road_index.closest(target_on_map,target_road_index)
	for i in pursuers.size():
		var car := pursuers[i]
		var car_point := -1
		if road.size()>1 and car.integrity>0.0 and state!=State.CLEAR:
			car_point = road_index.closest(Vector2(car.global_position.x,car.global_position.z),road_hints[i])
			road_hints[i] = car_point
		drive_pursuer(car,paths[i],last_seen,world,delta,car_point,target_road_index)
		car.alarm(state != State.CLEAR, elapsed + i * .12, siren)


func can_see(target: SandboxVehicle, world: EnemyWorld) -> bool:
	var destination := target.global_position + Vector3.UP * .92
	var exclude: Array[RID] = [target.get_rid()]
	for car in pursuers:
		exclude.append(car.get_rid())
	visibility_ray.exclude = exclude
	for car in pursuers:
		if car.integrity <= 0.0:
			continue
		var origin := car.global_position + Vector3.UP * 1.20
		var offset := destination - origin
		var approach := car.global_basis.z.dot(offset.normalized())
		var distance := offset.length_squared()
		if distance <= SIGHT_RANGE * SIGHT_RANGE and (distance < 36.0 or approach > -.24) and clear_line(origin, destination, world):
			return true
	return false


func clear_line(origin: Vector3, destination: Vector3, world: EnemyWorld) -> bool:
	visibility_ray.from = origin
	visibility_ray.to = destination
	return world.get_world_3d().direct_space_state.intersect_ray(visibility_ray).is_empty()


func drive_pursuer(car: PrologueCar, path: EnemyNavigation, point: Vector3, world: EnemyWorld, delta: float,current: int,target: int) -> void:
	if car.integrity <= 0.0 or state == State.CLEAR:
		car.drive(delta, Vector2.ZERO, true)
		return
	var distance := EnemyNavigation.planar(point - car.global_position).length()
	var heading := EnemyNavigation.planar(point - car.global_position)
	if current>=0:
		if absi(target-current)>3:
			var follow := clampi(current+(4 if target>current else -4),0,road.size()-1)
			var next := road[follow]
			heading = Vector3(next.x-car.global_position.x,0,next.y-car.global_position.z)
	elif not clear_line(car.global_position + Vector3.UP * .85, point + Vector3.UP * .85, world):
		heading = path.steer(car, world, point, 7.5, delta)
	var angle := 0.0
	if heading.length_squared() > .36:
		angle = angle_difference(car.rotation.y, atan2(heading.x, heading.z))
	var steering := clampf(angle * 1.30, -1.0, 1.0)
	var throttle := (1.0 - .52 * smoothstep(.34, 1.7, absf(angle))) * smoothstep(1.7, 5.4, distance)
	car.drive(delta, Vector2(-steering, -throttle), distance < 1.7)
