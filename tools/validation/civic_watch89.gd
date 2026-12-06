extends SceneTree
# Real civic population after time to stream, using the existing residents.
func _initialize()->void: watch.call_deferred()
func watch()->void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var world:=current_scene
	world.settings.sound=false
	world.control.desktop=false
	world.civilians.clock_rate=0.
	if is_instance_valid(world.weather): world.weather.preview(0,true)
	world.civilians.set_local_hour(21.25)
	world.day_night.set_hour(21.25)
	var points:Array[Vector2]=[Vector2(-1202,-322),Vector2(-1176,-333),Vector2(-1164,-283),Vector2(-1213,-256)]
	for pt in points:
		world.hero.reset_at(world.island.at(pt)+Vector3.UP*.1)
		for i in 145: await physics_frame
		var peds:Dictionary=world.civilians.active
		var count:=0
		var near:=0
		var sites:=0
		var blocks:={}
		var persons:=[]
		for ped in peds.values():
			var p:Vector3=ped.global_position
			var distance:=Vector2(p.x,p.z).distance_to(pt)
			count+=int(distance<32.)
			near+=int(distance<18.)
			if distance<32.:
				var sid:String=ped.identity.get("visit_site","")
				sites+=int(not sid.is_empty())
				blocks[Vector2i((Vector2(p.x,p.z)/12.).floor())]=true
				persons.append([p.x,p.z,sid])
		print("CIVIC_WATCH point=",pt," active=",peds.size()," close18=",near," close32=",count,
			" real_sites=",sites," blocks=",blocks.size()," people=",persons)
	quit()
