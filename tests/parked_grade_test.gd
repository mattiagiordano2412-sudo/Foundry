extends SceneTree

var failures:=0
func _initialize() -> void: call_deferred("go")
func expect(ok:bool, message:String) -> void:
	print(("PASS " if ok else "FAIL ")+message)
	failures+=int(not ok)

func go() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var s:=current_scene
	await physics_frame
	await physics_frame
	var car:SandboxVehicle=s.fleet.cars[0]
	var neutral := car.spawn_pose
	var ramp:=StaticBody3D.new()
	ramp.position=Vector3(0,68,0)
	ramp.rotation=Vector3(-.25,0,.12)
	var solid:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(12,.4,12)
	solid.shape=shape
	ramp.add_child(solid)
	s.stage.add_child(ramp)
	await physics_frame
	var centre:=ramp.to_global(Vector3.UP*.203)
	car.park_at(centre,.0)
	for i in 4: await physics_frame
	var tilt:=car.visual.rotation
	expect(absf(tilt.x+.25)<.065 and absf(tilt.z-.12)<.065,
		"front and rear axles agree with a compound slope, tilt %s" % str(tilt))
	expect(car.global_basis.y.is_equal_approx(Vector3.UP),"the motion collider stays upright")
	var world:PhysicsDirectSpaceState3D=s.stage.get_world_3d().direct_space_state
	var max_gap:=0.
	for wheel in car.wheels:
		var low:Vector3=wheel.global_position-car.visual.global_basis.y*car.radius
		var contact:Dictionary=world.intersect_ray(PhysicsRayQueryParameters3D.create(low+Vector3.UP*.36,low-Vector3.UP*.36,1,[car.get_rid()]))
		max_gap=maxf(max_gap,absf(contact.position.y-low.y) if not contact.is_empty() else 1.)
	expect(max_gap<.105,"visible tyres meet the ramp: maximum gap %.3f m" % max_gap)
	car.park_at(neutral.origin,neutral.basis.get_euler().y)
	car.stop()
	await physics_frame
	await physics_frame
	expect(absf(car.visual.rotation.x)<.12,"leaving the hill clears the parked pitch on flat ground")
	expect(s.fleet.cars.size()==30,"parking inventory stays intact")
	# The prologue's new loop lives on the same island, not a second map.
	var way:=s.stage.get_node_or_null("FreightEscapeWayfinding") as Node3D
	expect(is_instance_valid(way),"the unified island has the new freight access")
	if not way:
		quit(failures)
		return
	var route:PackedVector2Array=way.road
	var errors:=0
	var tested:=0
	for i in range(maxi(0,route.size()-27),route.size(),2):
		var q:=route[i]
		var point:Vector3=s.island.at(q)
		var hit:=world.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*2.7,point-Vector3.UP*.38,1))
		errors+=1 if hit.is_empty() or hit.position.y>point.y+.31 else 0
		tested+=1
	expect(tested>=12 and errors==0,"shared freight road is clear on the main island (%d / %d)" % [tested-errors,tested])
	print("PARKED_GRADE_RESULT failures=",failures)
	quit(failures)
