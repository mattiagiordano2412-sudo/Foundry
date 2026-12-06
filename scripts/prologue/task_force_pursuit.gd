class_name TaskForcePursuit
extends RefCounted

enum State { CLEAR, SIGHTED, SEARCHING }

const SEARCH_SECONDS := 6.0
const SIGHT_RANGE := 57.0

var state := State.CLEAR
var level := 0
var search_left := 0.0
var elapsed := 0.0
var last_seen := Vector3.ZERO
var pursuers: Array[PrologueCar] = []
var distances := PackedFloat32Array()
var cursors := PackedFloat32Array()
var velocities := PackedFloat32Array()
var lane_offsets := PackedFloat32Array()
var last_positions := PackedVector3Array()
var land: Node3D
var closest_gap := INF
var contact_events := 0
var moving_contacts := 0
var alongside_seconds := 0.0
var crossing_clock := -1.0
var crossing_events := 0
var crossing_min_lane := INF
var crossing_closest := INF
var radio_calls := 0
var contact_pause := 0.0
var route_memory := -100.0
var pressure_progress := 0.0
var siren: AudioStreamWAV
var visibility_ray := PhysicsRayQueryParameters3D.new()
const GradePose := preload("res://scripts/prologue/road_grade_pose.gd")
var grade_pose := GradePose.new()
var grade_exclusions: Array[RID] = []
const RoadIndex := preload("res://scripts/prologue/pursuit_road_index.gd")
var road_index := RoadIndex.new()
var road_hints := PackedInt32Array()
var target_road_point := Vector2.INF
var target_road_index := 0
var road := PackedVector2Array():
	set(value):
		road = value
		road_index.set_points(road)
		distances.resize(road.size())
		for i in range(1,road.size()):
			distances[i]=distances[i-1]+road[i-1].distance_to(road[i])
		road_hints.fill(0)
		target_road_point = Vector2.INF


func start(vehicles: Array[PrologueCar], point: Vector3, alarm: AudioStreamWAV, terrain: Node3D = null) -> void:
	state = State.SIGHTED
	level = 3
	search_left = SEARCH_SECONDS
	last_seen = point
	pursuers = vehicles
	siren = alarm
	land=terrain
	cursors.resize(pursuers.size())
	velocities.resize(pursuers.size())
	lane_offsets.resize(pursuers.size())
	last_positions.resize(pursuers.size())
	velocities.fill(0.0)
	road_hints.resize(pursuers.size())
	road_hints.fill(0)
	target_road_point = Vector2.INF
	target_road_index = 0
	visibility_ray.collision_mask = 1
	visibility_ray.hit_from_inside = true
	for i in pursuers.size():
		var p := pursuers[i].global_position
		last_positions[i]=p
		cursors[i]=measure(Vector2(p.x,p.z))
		lane_offsets[i]=-1.45 if i==0 else 2.92


func tick(delta: float, target: SandboxVehicle, world: EnemyWorld) -> void:
	if state == State.CLEAR:
		return
	elapsed += delta
	contact_pause = maxf(0.0,contact_pause-delta)
	var current := Vector2(target.global_position.x,target.global_position.z)
	var progress := measure(current)
	pressure_progress=maxf(pressure_progress,progress)
	if can_see(target, world):
		last_seen = target.global_position
		search_left = SEARCH_SECONDS
		state = State.SIGHTED
		level = 3
	else:
		state = State.SEARCHING
		search_left = maxf(0.0, search_left - delta)
		level = ceili(search_left * 3.0 / SEARCH_SECONDS)
		# This is a story chase. A lost line of sight changes to search,
		# never erases the pursuit while the relay crews are still ahead.
		level=maxi(1,level)
		if search_left<=.0 and progress>route_memory+23.0 and road.size()>1:
			var candidate:=sample(progress)
			if candidate.distance_squared_to(current)<100.0:
				last_seen=target.global_position
				route_memory=progress
				radio_calls+=1
	if road.size()>1:
		var target_on_map := Vector2(last_seen.x,last_seen.z)
		# Both patrols share exactly the same road point; during SEARCHING it
		# is unchanged until the player is spotted again.
		if target_on_map!=target_road_point:
			target_road_point = target_on_map
			target_road_index = road_index.closest(target_on_map,target_road_index)
	grade_exclusions.assign([target.get_rid()])
	for car in pursuers: grade_exclusions.append(car.get_rid())
	for i in pursuers.size():
		drive_pursuer(i,target,delta,progress)
		pursuers[i].alarm(pursuers[i].integrity>0.0,elapsed+i*.12,siren)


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


func measure(point: Vector2) -> float:
	if road.size()<2:
		return 0.0
	var hint:=road_index.closest(point,target_road_index)
	var best:=INF
	var value:=distances[hint]
	for i in range(maxi(0,hint-2),mini(road.size()-1,hint+3)):
		var ab:=road[i+1]-road[i]
		var span2:=ab.length_squared()
		if span2<.00001:
			continue
		var t:=clampf((point-road[i]).dot(ab)/span2,0.0,1.0)
		var d:=point.distance_squared_to(road[i]+ab*t)
		if d<best:
			best=d
			value=lerpf(distances[i],distances[i+1],t)
	return value

func sample(metres: float) -> Vector2:
	if road.size()<2:
		return Vector2.ZERO
	var low:=0
	var high:=road.size()-1
	metres=clampf(metres,0.0,distances[-1])
	while high-low>1:
		var middle: int=(low+high)/2
		if distances[middle]>metres:
			high=middle
		else:
			low=middle
	return road[low].lerp(road[high],(metres-distances[low])/maxf(.001,distances[high]-distances[low]))

func drive_pursuer(index: int, target: SandboxVehicle, delta: float, progress: float) -> void:
	var car:=pursuers[index]
	if car.integrity<=0.0 or not is_instance_valid(land) or road.size()<2:
		return
	var actual:=car.global_position
	var gap:=Vector2(actual.x-target.global_position.x,actual.z-target.global_position.z).length()
	closest_gap=minf(closest_gap,gap)
	# If gameplay/debug has physically displaced a truck off the authored
	# corridor, it does not jump back under the player or reset its pose.
	if actual.distance_squared_to(last_positions[index])>12.25:
		var q:=Vector2(actual.x,actual.z)
		var mark:=measure(q)
		if q.distance_squared_to(sample(mark))>64.0:
			return
		cursors[index]=mark
		velocities[index]=0.
	var chase_goal:=maxf(measure(Vector2(last_seen.x,last_seen.z)),pressure_progress-(18.0 if state==State.SEARCHING else 0.0))
	var pressing := progress-cursors[index]<18.0 and gap<23.0
	# A real approach rather than guaranteed trailing clearance at speed.
	var surge:=smoothstep(.08,.43,.5+.5*sin(elapsed*.94))
	var gap_goal:=lerpf(5.1,2.4,surge) if index==0 else lerpf(8.7,3.6,surge)
	if index==0 and gap<8.5 and absf(target.speed)>4.:
		alongside_seconds+=delta
	var stalled:=absf(target.speed)<1.9 and pressing and elapsed>3.10 and index==0
	if stalled:
		gap_goal=2.58
	var intercept:=index==1 and progress<cursors[index]+2.5
	if index==1 and crossing_clock<0. and intercept and gap<23.0 and gap>12.0 and absf(target.speed)>4.4:
		crossing_clock=0.
		crossing_events+=1
	var crossing:=index==1 and crossing_clock>=0. and crossing_clock<2.10
	if crossing:
		crossing_clock+=delta
		crossing_closest=minf(crossing_closest,gap)
	var desired:=chase_goal-gap_goal
	if intercept and gap<27.5:
		# Ease the parked unit forward on the far shoulder before it joins.
		# The middle lane remains available throughout the story beat.
		desired=maxf(desired,minf(progress+9.0,cursors[index]+11.0))
	var gain:=maxf(0.0,desired-cursors[index])
	var speed_request:=minf(20.1 if index==0 else 18.3,maxf(0.0,absf(target.speed)+gain*.48))
	speed_request=minf(speed_request,gain*(1.72 if stalled else 2.85))
	if intercept:
		speed_request=minf(speed_request,7.8)
	if crossing:
		speed_request=maxf(speed_request,lerpf(4.4,6.65,smoothstep(.15,1.42,crossing_clock)))
	velocities[index]=move_toward(velocities[index],speed_request,(5.2 if speed_request>velocities[index] else 11.6)*delta)
	var next:=minf(cursors[index]+velocities[index]*delta,distances[-1])
	var spine:=sample(next)
	var ahead:=sample(next+1.6)-sample(next-1.1)
	if ahead.length_squared()<.00001:
		return
	var tangent:=ahead.normalized()
	var swerve:=(.46+.36*sin(elapsed*.95+float(index)*1.8)) if pressing else 0.0
	var lane_target:=(-1.38-swerve-surge*.34) if index==0 else (2.55 if intercept else (1.47+swerve))
	if intercept and gap<11. and absf(target.speed)>4.:
		lane_target=1.94
	if crossing:
		lane_target=lerpf(2.61,-2.16,smoothstep(.16,1.66,crossing_clock))
	if stalled:
		var player_line:=Vector2(target.global_position.x,target.global_position.z)-sample(progress)
		lane_target=clampf(player_line.dot(tangent.orthogonal())-.30,-2.75,2.75)
	lane_offsets[index]=move_toward(lane_offsets[index],lane_target,delta*(3.25 if crossing else 1.93 if stalled else 1.12))
	if crossing: crossing_min_lane=minf(crossing_min_lane,lane_offsets[index])
	var at_road:=spine+tangent.orthogonal()*lane_offsets[index]
	var in_world:Vector3=land.at(at_road)+Vector3.UP*.075
	var next_gap:=Vector2(in_world.x-target.global_position.x,in_world.z-target.global_position.z).length()
	var colliding:=next_gap<2.66 and absf(in_world.y-target.global_position.y)<1.45
	if colliding:
		next=cursors[index]
		velocities[index]=move_toward(velocities[index],0.,9.2*delta)
	elif in_world.distance_squared_to(actual)<12.0:
		car.global_position=in_world
		cursors[index]=next
	var travel_now:=Vector2(car.global_position.x-actual.x,car.global_position.z-actual.z)
	var bearing:=travel_now.normalized().lerp(tangent,.42).normalized() if crossing and travel_now.length()>.012 else tangent
	var wanted_yaw:=atan2(bearing.x,bearing.y)
	var turn:=angle_difference(car.rotation.y,wanted_yaw)
	car.rotation.y=lerp_angle(car.rotation.y,wanted_yaw,1.0-exp(-8.1*delta))
	car.speed=velocities[index]
	car.steer=clampf(turn*.52,-.30,.30)
	var ease:=tangent.orthogonal()
	var dz:float=(land.ground(at_road+tangent*.7)-land.ground(at_road-tangent*.7))/1.4
	var dx:float=(land.ground(at_road+ease*.64)-land.ground(at_road-ease*.64))/1.28
	var fall:Vector2=-tangent*dz-ease*dx
	var grade:=Vector3(fall.x,1.,fall.y).normalized()
	car.update_visual(delta,turn*2.7,.78 if speed_request>car.speed else .16,colliding or gain<.25,grade)
	grade_pose.fit(car,land,grade_exclusions)
	last_positions[index]=car.global_position
	if index==0 and next_gap<4.02 and absf(target.speed)<4.0 and elapsed>4.0 and contact_pause<=.0 and pressing:
		var separation:Vector3=(target.global_position-car.global_position)*Vector3(1.,0.,1.)
		target.velocity += separation.normalized()*1.42
		contact_pause=2.2
		contact_events+=1

	elif gap<4.45 and next_gap<4.15 and absf(target.speed)>=4.0 and elapsed>4.0 and contact_pause<=.0 and pressing:
		var side:=Vector3(tangent.y,0,-tangent.x)
		var separation:=target.global_position-car.global_position
		var yaw_sign:=signf(side.dot(separation))
		# Bounded contact reaction: brief lateral pressure, no control loss.
		target.velocity += side*yaw_sign*.86-Vector3(tangent.x,0,tangent.y)*.45
		contact_pause=2.65
		contact_events+=1
		moving_contacts+=1
