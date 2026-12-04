extends SceneTree

var issues := 0

func _initialize() -> void:
	call_deferred(&"run")

func check(result: bool,label: String) -> void:
	print(("PASS " if result else "FAIL ")+label)
	issues += int(not result)

func capsule(world: Node3D,p: Vector3) -> Area3D:
	var area := Area3D.new()
	area.collision_layer = 4
	area.collision_mask = 0
	area.position = p
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = .17
	shape.height = .46
	collider.shape = shape
	area.add_child(collider)
	world.add_child(area)
	return area

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var wall := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(.20,2.4,2.4)
	c.shape = shape
	wall.add_child(c)
	world.add_child(wall)
	var close_target := capsule(world,Vector3(-.72,.8,0))
	var blocked_target := capsule(world,Vector3(.32,.8,0))
	var clear_target := capsule(world,Vector3(.32,.8,1.65))
	await physics_frame
	await physics_frame
	var space := world.get_world_3d().direct_space_state
	var sweep := HitSweep.new()
	var origin := Vector3(-1.5,.8,0)
	var impact := sweep.strike(space,origin,Vector3(1,.8,0),.13)
	check(impact.wall and impact.endpoint.x<-.09,"wall clips the attacking limb")
	check(impact.areas.size()==1 and impact.areas[0].collider==close_target,"enemy in front hit, enemy behind wall untouched")
	var occluded := sweep.strike(space,Vector3(.15,.8,0),Vector3(1,.8,0),.13, origin)
	check(occluded.wall and occluded.areas.is_empty(),"windup cannot teleport through a wall")
	var clear := sweep.strike(space,Vector3(-1.5,.8,1.65),Vector3(1,.8,1.65),.13)
	check(not clear.wall and clear.areas.size()==1 and clear.areas[0].collider==clear_target,"same reach hits through the clear entrance")
	check(not impact.areas.any(func(e: Dictionary): return e.collider==blocked_target),"target behind obstacle remains untouched")
	var nearby: Array[Area3D] = []
	for i in 28:
		nearby.append(capsule(world,Vector3(-1.20+float(i%7)*.15,.85+float(i/7)*.17,4.0)))
	await physics_frame
	await physics_frame
	var packed := sweep.strike(space,Vector3(-1.65,1.10,4.0),Vector3(-.12,1.10,4.0),.17)
	print("found ",packed.areas.size()," of ",nearby.size()," reachable zones")
	check(packed.areas.size()==nearby.size(),"a dense crowd does not silently clip reachable zones")
	quit(1 if issues else 0)
