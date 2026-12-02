class_name EnemyNavigation
extends RefCounted

var waypoints := PackedVector3Array()
var destination := Vector3.ZERO
var last_destination := Vector3(INF,0,0)
var current_point := 0
var remaining := 0.0
var blocked_for := 0.0
var last_finished := Vector3.INF

func reset() -> void:
	waypoints.clear()
	last_destination = Vector3(INF,0,0)
	blocked_for = 0.0
	last_finished = Vector3.INF
	remaining = 0.0

func steer(actor: CharacterBody3D, world: EnemyWorld, point: Vector3, speed: float, delta: float) -> Vector3:
	destination = point
	remaining = maxf(remaining-delta,0)
	if actor.get_real_velocity().length_squared()<.12 and speed>.45:
		blocked_for += delta
	else:
		blocked_for = maxf(0,blocked_for-2*delta)
	var moved_goal := point.distance_squared_to(last_destination)>.34
	if remaining<=0 and (waypoints.is_empty() or moved_goal or blocked_for>.52):
		waypoints = world.route(actor.global_position,point)
		last_destination = point
		current_point = 0
		remaining = .30+float(actor.get_instance_id()%7)*.024
		blocked_for = 0
	while current_point<waypoints.size() and planar(waypoints[current_point]-actor.global_position).length_squared()<.145:
		current_point += 1
	if current_point>=waypoints.size():
		if not waypoints.is_empty():
			last_finished = waypoints[waypoints.size()-1]
		return Vector3.ZERO
	var step := planar(waypoints[current_point]-actor.global_position)
	var direction := step.normalized()
	var separation := Vector3.ZERO
	for other in world.enemies:
		if other==actor or other.get_meta(&"unavailable",false):
			continue
		var away := planar(actor.global_position-other.global_position)
		var gap := away.length_squared()
		if gap>.004 and gap<1.10:
			separation += away.normalized()*(1.0-sqrt(gap)/1.05)
	var lateral := separation - direction*separation.dot(direction)
	var bend := .55 if current_point+1<waypoints.size() and step.length_squared()<1.25 else .84
	direction = (direction+lateral.limit_length(.68)*bend).normalized()
	var front_brake := 1.0+minf(separation.dot(direction),0.0)*.43
	return direction*speed*clampf(front_brake,.45,1.0)*smoothstep(.03,.58,planar(point-actor.global_position).length())

func arrived_near(position: Vector3, goal: Vector3) -> bool:
	return current_point>=waypoints.size() and last_destination.distance_squared_to(goal)<.40 and 		planar(last_finished-position).length_squared()<.25 and planar(last_finished-goal).length_squared()<2.56

static func planar(vector: Vector3) -> Vector3:
	return Vector3(vector.x,0,vector.z)
