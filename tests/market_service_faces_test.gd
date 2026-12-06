extends SceneTree
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL "),label)
	failures+=int(not ok)
func run()->void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var world:=current_scene
	world.settings.sound=false
	var land:Node3D=world.island
	var area:=land.get_node_or_null("CivicMarketLink66")
	check(is_instance_valid(area),"new street skin exists only as part of unified map")
	if not area:
		quit(failures);return
	world.hero.global_position=Vector3(-1165,3.,-267)
	world.hero.set_physics_process(false)
	for k in 5:await physics_frame
	var space:=land.get_world_3d().direct_space_state
	var rear:Transform3D=area.get_meta("market_rear_67",Transform3D.IDENTITY)
	var side:Transform3D=area.get_meta("market_side_67",Transform3D.IDENTITY)
	var hits:=0
	var blocked:=0
	for t in [rear,side]:
		for x in [-6.2,-4.1,-1.9,.5,3.2,5.5]:
			for h in [1.58,3.2,5.9]:
				var on_wall:Vector3=t*Vector3(x,h,0.)
				var outward:Vector3=t.basis.z.normalized()
				var r:=PhysicsRayQueryParameters3D.create(land.to_global(on_wall+outward*1.3),land.to_global(on_wall-outward*.68),1)
				r.exclude=[world.hero.get_rid()]
				var trace:=space.intersect_ray(r)
				if not trace.is_empty() and trace.normal.dot(outward)>.92 and absf((land.to_local(trace.position)-on_wall).dot(outward))<.33:
					hits+=1
			var check_point:Vector3=t*Vector3(x,.42,1.4)
			var across:Vector3=t.basis.z.normalized()
			var head:=PhysicsRayQueryParameters3D.create(land.to_global(check_point),land.to_global(check_point+across*.68),1)
			head.exclude=[world.hero.get_rid()]
			if not space.intersect_ray(head).is_empty():blocked+=1
	var setts:int=area.get_meta("market_contact_setts_67",0)
	var pads:int=area.get_meta("market_edge_panels_67",0)
	check(hits>=30,"new facade skins match build's actual wall normals and positions: %s/36" % hits)
	check(blocked==0,"street corridor remains clear next to the grounded wall trim")
	check(setts>=185 and pads>=127,"original entrances continue into the repaired stone and concrete perimeter")
	check(area.get_meta("civic_link_bars",0)==12,"route crossing remains on the existing carriageway")
	print("MARKET67 faces=",hits," edge_panels=",pads," setts=",setts," obstacles=",blocked," failures=",failures)
	quit(failures)
