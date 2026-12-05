extends Node3D
## Lightweight ambient population for free roam. Contacts and proximity are
## separate from enemy AI, damage, admin spawning and mission progression.

const Catalog := preload("res://scripts/civilians/catalog.gd")
const Routes := preload("res://scripts/civilians/routes.gd")
const Pedestrian := preload("res://scripts/civilians/pedestrian.gd")

signal observed(id: int, kind: StringName, response: StringName, direct: bool)

static var memory := {}
var active := {}
var baked := {}
var posted: Array[Dictionary] = []
var hero: SandboxHero
var fleet: Node
var terrain: Node3D
var wards: Array[Dictionary]
var routes := Routes.new()
var maximum := 18
var low_power := false
var high_water := 0
var considered := {}
var scan_time := 0.0
var interaction_time := 0.0
var warm := true

func install(map_id: StringName, player: SandboxHero, vehicles: Node, ground: Node3D, mobile: bool, hood := false) -> void:
	name = "CivilianPopulation"
	hero = player
	fleet = vehicles
	terrain = ground
	low_power = mobile
	maximum = 16 if mobile else 24
	wards = Catalog.zones(map_id,hood)
	hero.collision_mask |= Pedestrian.LAYER
	if fleet:
		fleet.walking_collision_mask = hero.collision_mask
		for car: SandboxVehicle in fleet.cars:
			car.pedestrian_signals = true
			car.pedestrian_sound = get_parent().get_parent().settings.sound
			car.civilian_notice.connect(queue_notice)
	process_physics_priority = 6

func _exit_tree() -> void:
	for ped in active.values():
		if is_instance_valid(ped):
			memory[ped.identity.id] = ped.remember()

func queue_notice(kind: StringName, position_in_world: Vector3, actor: SandboxVehicle, strength: float) -> void:
	if posted.size()<12:
		posted.append({"kind":kind,"position":position_in_world,"actor":actor,"strength":strength})

func _physics_process(delta: float) -> void:
	if not is_instance_valid(hero):
		return
	scan_time -= delta
	interaction_time -= delta
	var car: SandboxVehicle = fleet.active if fleet else null
	var subject: Node3D = car if car else hero
	var camera := get_viewport().get_camera_3d()
	if scan_time<=0.0:
		scan_time = .36 if low_power else .26
		var parked: Array[RID] = []
		if fleet:
			for vehicle: SandboxVehicle in fleet.cars:
				parked.append(vehicle.get_rid())
		routes.setup(get_world_3d().direct_space_state,terrain,parked)
		stream(subject.global_position,camera)
		warm = false
	if interaction_time<=0.0 or not posted.is_empty():
		interaction_time = .15 if low_power else .115
		interact(subject,car)
		posted.clear()

func stream(origin: Vector3, camera: Camera3D) -> void:
	var range_in := 103.0 if low_power else 125.0
	var range_out := range_in+36.0
	for id in active.keys():
		var ped: Pedestrian = active[id]
		var distance := ped.global_position.distance_to(origin)
		ped.reduced = low_power or distance>23.0
		ped.appearance.shadows(distance<(16.0 if low_power else 30.0))
		var gone := distance>range_out and concealed(camera,ped.global_position)
		if gone:
			memory[id] = ped.remember()
			active.erase(id)
			ped.queue_free()
	var nearby: Array[Dictionary] = []
	for ward in wards:
		var corridor: PackedVector2Array = ward.route
		var point := Vector2(origin.x,origin.z)
		var distance := Geometry2D.get_closest_point_to_segment(point,corridor[0],corridor[1]).distance_to(point)
		if distance<range_in:
			nearby.append({"ward":ward,"distance":distance})
	nearby.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.distance<b.distance)
	var baked_this_scan := false
	var allowed := maximum-active.size()
	var budget := allowed if warm else mini(allowed,3)
	for entry in nearby:
		if budget<=0:
			break
		var ward: Dictionary = entry.ward
		var group: int = ward.key
		if not baked.has(group):
			if baked_this_scan:
				continue
			baked[group] = routes.build(ward)
			baked_this_scan = true
		var plans: Dictionary = baked[group]
		var people: Array = ward.people
		for i in people.size():
			var person: Dictionary = people[(i+group*3)%people.size()]
			var id: int = person.id
			if active.has(id) or not plans.has(id):
				continue
			var way: PackedVector3Array = plans[id]
			var record: Dictionary = memory.get(id,{})
			var candidate := staging(person,way,record,camera,origin)
			if candidate.is_empty():
				continue
			var ped := Pedestrian.new()
			ped.reduced = low_power
			ped.setup(person,way,candidate)
			ped.reacted.connect(func(who,kind,answer,direct): observed.emit(who,kind,answer,direct))
			add_child(ped)
			active[id] = ped
			considered[id] = true
			budget -= 1
			if budget<=0:
				break
	high_water = maxi(high_water,active.size())

func staging(person: Dictionary, way: PackedVector3Array, record: Dictionary, camera: Camera3D, origin: Vector3) -> Dictionary:
	for attempt in range(-1,way.size()-1):
		if attempt<0:
			if record.is_empty():
				continue
		var cursor: int = (int(person.id)*7+maxi(attempt,0))%(way.size()-1)
		var spot: Vector3 = record.position if attempt<0 else way[cursor]+Vector3.UP*.035
		if spot.distance_to(origin)<2.8 or (not warm and not concealed(camera,spot)):
			continue
		var near_other := false
		for other: Pedestrian in active.values():
			if other.global_position.distance_squared_to(spot)<1.70:
				near_other = true
				break
		if not near_other:
			if attempt<0:
				return record
			var forward := -1 if int(person.id)%2 else 1
			return {"position":spot,"next":clampi(cursor+forward,0,way.size()-1),"direction":forward,
				"wait":float(person.id%7)*.82}
	return {}

func concealed(camera: Camera3D, spot: Vector3) -> bool:
	if not is_instance_valid(camera):
		return true
	var point := spot+Vector3.UP*.93
	if camera.is_position_behind(point) or not camera.is_position_in_frustum(point):
		return true
	var hit := routes.cast(camera.global_position,point)
	return not hit.is_empty() and hit.position.distance_to(point)>.48

func interact(subject: Node3D, car: SandboxVehicle) -> void:
	var target := subject.global_position
	var travel := Pedestrian.flat(car.get_real_velocity() if car else hero.get_real_velocity())
	var speed := travel.length()
	var aim := travel.normalized()
	var crowd := active.values()
	var person_touched: Pedestrian
	if not car and hero.controls.move_vector().length_squared()>.08:
		for i in hero.get_slide_collision_count():
			var hit := hero.get_slide_collision(i)
			if hit.get_collider() is Pedestrian:
				person_touched = hit.get_collider()
				break
	for ped: Pedestrian in crowd:
		var spot := ped.global_position
		var offset := Pedestrian.flat(spot-target)
		var distance := offset.length()
		var same_height := absf(spot.y-target.y)<2.35
		var aggregate := Vector3.ZERO
		for neighbor: Pedestrian in crowd:
			var from_neighbor := Pedestrian.flat(spot-neighbor.global_position)
			var spacing := from_neighbor.length_squared()
			if neighbor!=ped and spacing>.001 and spacing<1.6:
				aggregate += from_neighbor*(1.0-spacing/1.6)
		ped.separation = aggregate.limit_length(.9)
		var crossing_goal := ped.way[ped.next]
		ped.crossing_wait = false
		if car and same_height and distance<13.0 and speed>3.0:
			var forward := offset.dot(aim)
			var width := (offset-aim*forward).length()
			var lane_target := Pedestrian.flat(crossing_goal-target)
			ped.crossing_wait = forward>-1.0 and forward<9.5 and absf(lane_target.cross(aim).y)<1.6 and width>1.3
			if speed>7.1 and forward>-1.7 and forward<minf(8.7,speed*.73) and width<3.25 					and sees(ped,target,car):
				ped.notify(&"near_car",target,true,safe_retreat(ped,target,2.4,aim))
		elif not car and same_height and distance<2.1:
			if ped==person_touched or (distance<.71 and speed>.45 and sees(ped,target,null)):
				ped.notify(&"bump",target,true,safe_retreat(ped,target,1.10,aim))
			elif speed>.45 and offset.dot(aim)>.27 and offset.dot(aim)>distance*.77 and sees(ped,target,null):
				ped.notify(&"blocking",target,true,safe_retreat(ped,target,1.22,aim))
		for event in posted:
			hear(ped,event)

func sees(ped: Pedestrian, point: Vector3, car: SandboxVehicle) -> bool:
	var sight := (point+Vector3.UP*.85) - (ped.global_position+Vector3.UP*1.35)
	var collision := routes.cast(ped.global_position+Vector3.UP*1.35,ped.global_position+Vector3.UP*1.35+sight,
		car.get_rid() if car else RID())
	return collision.is_empty()

func hear(ped: Pedestrian,event: Dictionary) -> void:
	var source: Vector3 = event.position
	var distance := ped.global_position.distance_to(source)
	var crash: bool = event.kind==&"crash"
	var audible := clampf(21.0+float(event.strength)*.85,25.0,33.0) if crash else 21.0
	if distance>audible:
		return
	var direct := sees(ped,source,event.actor)
	# Walls attenuate noise. A civilian without line of sight can look in
	# the general direction, independently from identifying the vehicle.
	if not direct and distance>(12.0 if crash else 8.5):
		return
	var noticed := source if direct else ped.global_position.lerp(source,.67)+Vector3(sin(ped.identity.id)*2.1,0,cos(ped.identity.id)*2.1)
	var escape := safe_retreat(ped,source,2.7,Vector3.ZERO) if direct else Vector3.ZERO
	ped.notify(event.kind,noticed,direct,escape)

func safe_retreat(ped: Pedestrian,source: Vector3,reach: float,axis: Vector3) -> Vector3:
	var start := ped.global_position
	var away := Pedestrian.flat(start-source).normalized()
	var side := axis.cross(Vector3.UP).normalized() if axis.length_squared()>.01 else away
	if side.dot(away)<0.0:
		side = -side
	for direction in [side,away,away.rotated(Vector3.UP,.66),away.rotated(Vector3.UP,-.66)]:
		for multiplier in [1.0,.62]:
			var aim: Vector3 = start+direction*reach*multiplier
			var landing := routes.floor_at(Vector2(aim.x,aim.z),start.y)
			if routes.usable(start,landing):
				return landing
	return Vector3.ZERO
