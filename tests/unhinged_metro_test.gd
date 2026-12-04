extends "res://tests/unhinged_region_test.gd"

const MAIN_GEOMETRY := "3ee9a8d113704db1398fb8d91764711522439dc91ffec4835b88b7dd638b325f"

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	scene = current_scene
	scene.settings.sound = false
	Engine.max_fps = 0
	var land: Node = scene.island
	await frames(24)
	var hash_context := HashingContext.new()
	hash_context.start(HashingContext.HASH_SHA256)
	for i in 9:
		hash_context.update(land.road_segments[i].to_byte_array())
	expect(hash_context.finish().hex_encode()==MAIN_GEOMETRY,"first nine trunk roads preserve their original geometry")

	var types := {}
	var names := {}
	for item in land.inventory:
		types[item.kind] = types.get(item.kind,0)+1
	for item in land.shopfronts:
		names[item.name] = true
	var towers := {}
	for item in land.tower_inventory:
		var ward: int = item.district
		towers[ward] = towers.get(ward,0)+1
	var western := count_buildings(land,Rect2(-1710,-661,1150,841))
	var ocean := count_buildings(land,Rect2(881,364,717,809))
	var metrics := {
		"registered":types,"west_buildings":western,"ocean_buildings":ocean,
		"towers_by_district":towers,"shop_signs_distinct":names.size(),
		"open_stores":land.service_rooms.size(),"back_lot_buildings":land.infill_buildings.size(),
		"local_streets":land.metro_roads.size(),"road_km":network_length(land.road_segments)/1000.0,
		"dedicated_walks_km":network_length(land.walking_routes)/1000.0
	}
	print("METRO ",JSON.stringify(metrics))
	expect(western>350 and ocean>140,"different built-up areas around both skylines")
	expect(names.size()>=90,"the commercial streets vary names and activities")
	expect(land.service_rooms.size()>=22,"open shop interiors distributed across the region")
	expect(land.infill_buildings.size()>=300,"underused blocks receive interior infill")

	var safe := 0
	for room in land.service_rooms:
		var low: Vector3 = room.approach
		var goal: Vector3 = room.interior
		var extent := Vector2(goal.x,goal.z)
		var walk_in := await walk(low+Vector3.UP*.15,extent,420)
		var walk_out := walk_in and await walk(goal+Vector3.UP*.16,Vector2(low.x,low.z),420)
		safe += int(walk_in and walk_out)
		print(("PASS " if walk_in and walk_out else "FAIL ")+str(room.name)+" steps inside and back at "+str(room.position))
	expect(safe==land.service_rooms.size(),"every open shop accepts movement in both directions")

	for z in [698,1002]:
		var crossing: float = land.canal_x(z)
		var a: Vector3 = land.at(Vector2(crossing-77,z))
		expect(await walk(a+Vector3.UP*.23,Vector2(crossing+77,z),4200),"canal footbridge is walkable at "+str(z))

	var misses := 0
	var obstructions := 0
	var parked: Array[RID] = []
	for car: SandboxVehicle in scene.fleet.cars:
		parked.append(car.get_rid())
	for route: PackedVector2Array in land.metro_roads:
		for i in range(1,route.size()-3,3):
			var a := route[i]
			var b := route[i+3]
			var y: float = land.road_height(a,10.0)
			misses += int(road_floor(a,y+.11).is_empty())
			var ray := PhysicsRayQueryParameters3D.create(Vector3(a.x,y+.94,a.y),
				Vector3(b.x,land.road_height(b,10.0)+.94,b.y),1,parked)
			var hit: Dictionary = scene.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty():
				obstructions += 1
				if obstructions<=12:
					var body: CollisionObject3D = hit.collider
					var owner := body.shape_find_owner(hit.shape)
					var shape := body.shape_owner_get_owner(owner) as CollisionShape3D
					print("Road obstruction at ",hit.position," collider ",body.get_path()," shape ",shape.global_position if shape else "")
	print("METRO roads checked for collision: no floor=",misses," obstruction=",obstructions)
	expect(misses==0 and obstructions==0,"new local routes are grounded with a clear centreline")
	if "--metro-drive" in OS.get_cmdline_user_args():
		await drive_quarters(land)
	quit(1 if failures>0 else 0)

func drive_quarters(land: Node) -> void:
	var car: SandboxVehicle = scene.fleet.cars[0]
	for trip in [
		["west waterfront blocks",Vector2(-1432,-621),Vector2(-1513,-405)],
		["marina frontage",Vector2(1440,800),Vector2(1402,925)],
		["hillside shops",Vector2(-1450,465),Vector2(-1150,660)],
		["borough",Vector2(480,315),Vector2(790,300)],
		["industrial bypass",Vector2(-320,345),Vector2(-315,855)],
	]:
		var found := false
		for route: PackedVector2Array in land.metro_roads:
			if route[0]!=trip[1] or route[-1]!=trip[2]:
				continue
			found = true
			expect(await drive_section(car,route,10.5),"drive through "+str(trip[0]))
			break
		expect(found,"route available through "+str(trip[0]))

func count_buildings(land: Node,bounds: Rect2) -> int:
	var result := 0
	for item in land.inventory:
		if item.kind==&"edificio" and bounds.has_point(Vector2(item.position.x,item.position.z)):
			result += 1
	return result
