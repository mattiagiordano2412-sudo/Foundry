extends SceneTree

var failures:=0
func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	failures+=int(not ok)

func ground_contact(space: PhysicsDirectSpaceState3D, q: Vector3, exclude: Array[RID], extra := .16) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(q+Vector3.UP*extra,q-Vector3.UP*extra,1,exclude))

func tire_clearance(car: SandboxVehicle, space: PhysicsDirectSpaceState3D, exclude: Array[RID], label: String) -> bool:
	var worst:=0.
	var values:=PackedFloat32Array()
	for wheel in car.wheels:
		var bottom:=wheel.global_position-car.visual.global_basis.y*car.radius
		var hit:=ground_contact(space,bottom,exclude)
		var gap:=99. if hit.is_empty() else absf(bottom.y-float(hit.position.y))
		values.append(gap)
		worst=maxf(worst,gap)
	print("GRADE_TYRES ",label," gap=",values," tilt=",car.visual.rotation)
	return values.size()==4 and worst<.075

func run() -> void:
	change_scene_to_file("res://scenes/prologue/prologue.tscn")
	await scene_changed
	var scene := current_scene
	scene.settings.sound=false
	for i in 3: await physics_frame
	scene.begin_escape(true)
	for i in 7: await physics_frame
	var space: PhysicsDirectSpaceState3D=scene.stage.get_world_3d().direct_space_state
	var excludes:Array[RID]=[scene.getaway.get_rid(),scene.hero.get_rid()]
	for patrol:SandboxVehicle in scene.patrols: excludes.append(patrol.get_rid())
	expect(scene.checkpoint_grade_fitted,"checkpoint grade was sampled after all cars entered the physics tree")
	expect(tire_clearance(scene.getaway,space,excludes,"pickup"),"all four orange pickup tyres touch the actual asphalt")
	for i in scene.patrols.size():
		expect(tire_clearance(scene.patrols[i],space,excludes,"parked patrol %d" % i),"the four parked Task Force tyres are supported by the grade")
	expect(scene.getaway.global_basis.y.is_equal_approx(Vector3.UP),"driving collider stays upright")
	scene.begin_chase()
	var running_support:=true
	for i in 12:
		scene.pursuit.tick(1.0/60.0,scene.getaway,scene.intelligence)
		await physics_frame
	for i in scene.patrols.size():
		running_support=tire_clearance(scene.patrols[i],space,excludes,"active patrol %d" % i) and running_support
	expect(running_support,"scripted pursuit cars keep tyre contact after they start moving")
	var verified:=0
	var nearest:=INF
	for record: Dictionary in scene.island.roadside_planter_foundations:
		var corners: PackedVector2Array=record.corners
		var distance:float=record.location.distance_to(Vector2(1009,-390))
		nearest=minf(nearest,distance)
		if distance>160.:
			continue
		var ok:=true
		for point in corners:
			var terrain_y: float=scene.island.ground(point)
			var floor:=ground_contact(space,Vector3(point.x,terrain_y,point.y),excludes,.16)
			ok=ok and not floor.is_empty() and record.bottom<float(floor.position.y)-.018
		expect(ok,"planter footing sinks into all corners of hillside at %s" % [record.location])
		verified+=1
	expect(verified>0 and nearest<56.,"the grouped roadside planter near the photographed prologue turn is grounded (closest %.1f m)" % nearest)
	print("PROLOGUE_GRADE_RESULT failures=",failures)
	quit(failures)
