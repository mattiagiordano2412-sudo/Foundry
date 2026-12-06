extends SceneTree

var failures:=0
func _initialize() -> void: run.call_deferred()
func expect(ok:bool,label_text:String) -> void:
	print(("PASS " if ok else "FAIL "),label_text)
	failures+=int(not ok)

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var s:=current_scene
	await physics_frame
	await physics_frame
	var land:Node3D=s.island
	var report:Dictionary=land.get_meta("city_layers73",{})
	var columns:=0
	var blocks:=0
	var probes:=0
	var collisions:=0
	var neighborhoods:=0
	var support:PhysicsDirectSpaceState3D=s.stage.get_world_3d().direct_space_state
	for id in report:
		var r:Dictionary=report[id]
		print("CITY_TEST ",id," ",r.towers," towers / ",r.blocks," blocks")
		columns+=int(r.towers)
		blocks+=int(r.blocks)
		neighborhoods+=int(r.towers+r.blocks>=4)
		var places:PackedVector3Array=r.places
		for p in places:
			var hit:=support.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*115.,p+Vector3.UP*.43,1))
			if not hit.is_empty(): collisions+=1
			probes+=1
	expect(neighborhoods>=5 and columns>=12 and blocks>=45,
		"Measured layers across multiple districts: %d districts, %d towers, %d other occupied blocks" % [neighborhoods,columns,blocks])
	expect(probes>0 and collisions==probes,
		"Architecture is not a billboard: %d/%d solid buildings" % [collisions,probes])
	expect(s.fleet.cars.size()==30 and s.fleet.cars.all(func(vehicle:SandboxVehicle):return vehicle.is_inside_tree() and vehicle.wheels.size()>=2),
		"Actual vehicle fleet and parking placements remain installed")
	expect(land.day_night_lamp_points.size()>20 and s.day_night.light_pool.size()==4,
		"Street lights stay on the mobile light budget")
	var coast:=land.get_node_or_null("MarinaArtEdge")
	var pavement:=int(coast.get_meta("harbor_apron73",0)) if coast else 0
	var rebuilt:=0
	for entry in land.inventory:
		if entry.name=="Casa a gradoni sopra il lungomare":
			rebuilt+=1
	expect(pavement>=300 and rebuilt>=3,
		"Ground-level work on the bay: %d pavement panels and %d stepped buildings above the waterfront" % [pavement,rebuilt])
	print("CITY_LAYERS73_RESULT failures=",failures)
	quit(failures)
