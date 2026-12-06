extends SceneTree
# godot --headless --path . --script tests/urban_parked_fleet_test.gd -- --island-mobile --empty

var fails:=0

func _initialize() -> void:
	run.call_deferred()

func expect(value:bool,description:String) -> void:
	print(("PASS " if value else "FAIL ")+description)
	if not value: fails+=1

func frames(count: int) -> void:
	for _index in count: await physics_frame

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var world:=current_scene
	var garage:Node3D=world.fleet
	var original_count:int=garage.cars.size()
	for _frame in 130:
		await physics_frame
		if garage.parking_queue.is_empty(): break
	await frames(4)
	var extra:Array[SandboxVehicle]=garage.parking_cars
	var types:={}
	var coats:={}
	var quads:={}
	var paints:=0
	var asleep:=true
	var unique := true
	var parked_points := PackedVector2Array()
	for core: SandboxVehicle in garage.cars:
		parked_points.append(Vector2(core.global_position.x,core.global_position.z))
	for car: SandboxVehicle in extra:
		types[car.vehicle_id]=true
		coats[str(car.vehicle_id,":",car.get_meta(&"paint_variant"))]=true
		quads[Vector2i(floori(car.global_position.x/450.),floori(car.global_position.z/450.))]=true
		paints+=int(car.get_meta(&"paint_surfaces",0)>0)
		asleep=asleep and not car.is_physics_processing() and car.collision_layer==1
		var point:=Vector2(car.global_position.x,car.global_position.z)
		for other: Vector2 in parked_points:
			unique=unique and point.distance_to(other)>=2.25
		parked_points.append(point)
	print("PARKING_AUDIT extra=%d rejected=%d types=%s coats=%d painted=%d lots=%s cells=%d" % [
		extra.size(),garage.parking_fit.rejected,str(types.keys()),coats.size(),paints,str(garage.parking_fit.lot_counts),quads.size()])
	expect(original_count==30,"original 30 cars and bike roster retains its indexes")
	expect(extra.size()>=55 and garage.parking_queue.is_empty(),"many real new cars loaded in a bounded queue")
	expect(types.size()>=11 and coats.size()>=20 and paints>=15,"varied models and shader paint instead of copies")
	expect(quads.size()>=6 and garage.parking_fit.lot_counts.has("Hood · sosta a bordo strada")
		and garage.parking_fit.lot_counts.has("Centro · sosta a bordo strada")
		and garage.parking_fit.lot_counts.has("Marina · sosta a bordo strada"),"cars spread across the city, Marina and Hood")
	expect(asleep,"parked cars retain collision but perform no idle physics")
	expect(unique,"parking slots have adequate vehicle-centre spacing")
	expect(garage.parking_fit.lot_counts.has("Deposito · consegne"),"the former decor delivery van now belongs to the drivable fleet")
	if not extra.is_empty():
		var car:=extra[0]
		var land:=Vector3.INF
		for side in [1.0,-1.0]:
			var p:=car.to_global(Vector3(float(side)*(car.span.x*.5+.56),0,.22))
			if garage.clear_entry(car,p,float(side)):
				land=p
				break
		expect(land.is_finite(),"new car has accessible door")
		if land.is_finite():
			world.hero.reset_at(land)
			await frames(3)
			expect(garage.nearest_car()==car,"walk-up selects a new car, not a static prop")
			world.control.push(&"vehicle")
			await frames(75)
			expect(garage.active==car and car.controlled and car.is_physics_processing(),"normal seat transfer wakes the new car for driving")
			if garage.active==car:
				var prior:=car.global_position
				# Try the clear exit directions; a backing-in car can reverse first.
				for direction in [-1.0,1.0]:
					world.control.stick=Vector2(0,float(direction))
					await frames(55)
					if car.global_position.distance_to(prior)>.85:break
					world.control.stick=Vector2.ZERO
					world.control.vehicle_brake=true
					await frames(45)
					world.control.vehicle_brake=false
				expect(car.global_position.distance_to(prior)>.85,"the new car drives under actual player input")
				world.control.stick=Vector2.ZERO
				garage.leave_to(land)
				await frames(4)
				expect(garage.active==null and not car.is_physics_processing(),"parked car goes back to sleep after leaving")
	print("PARKING_TEST failures=",fails)
	unload_current_scene()
	await frames(3)
	quit(fails)
