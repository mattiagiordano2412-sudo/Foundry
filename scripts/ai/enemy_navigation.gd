class_name EnemyNavigation
extends RefCounted

var waypoints := PackedVector3Array()
var destination := Vector3.ZERO
var last_destination := Vector3(INF,0,0)
var current_point := 0
var remaining := 0.0
var blocked_for := 0.0

func reset() -> void:
	waypoints.clear()
	last_destination = Vector3(INF,0,0)
	blocked_for = 0.0
	remaining = 0.0

func steer(actor: CharacterBody3D, world: EnemyWorld, point: Vector3, speed: float, delta: float) -> Vector3:
	destination = point
	remaining = maxf(remaining-delta,0)
	if actor.get_real_velocity().length_squared()<.12 and speed>.45:
		blocked_for += delta
	else:
		blocked_for = maxf(0,blocked_for-2*delta)
	if remaining<=0 and (waypoints.is_empty() or point.distance_squared_to(last_destination)>.31 or blocked_for>.45):
		waypoints = world.route(actor.global_position,point)
		last_destination = point
		current_point = 0
		remaining = .36
		blocked_for = 0
	while current_point<waypoints.size() and planar(waypoints[current_point]-actor.global_position).length_squared()<.095:
		current_point += 1
	if current_point>=waypoints.size():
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
	direction = (direction+separation.limit_length(.85)*1.15).limit_length()
	return direction*speed*smoothstep(.03,.58,planar(point-actor.global_position).length())

static func planar(vector: Vector3) -> Vector3:
	return Vector3(vector.x,0,vector.z)
