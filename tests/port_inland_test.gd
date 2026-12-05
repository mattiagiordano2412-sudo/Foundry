extends SceneTree
var failures:=0
var world:Node

func _initialize() -> void: run.call_deferred()
func expect(ok:bool,label:String) -> void:
	print(("PASS " if ok else "FAIL "),label)
	failures+=int(not ok)

func walk(route:PackedVector3Array) -> bool:
	world.hero.global_position=route[0]+Vector3.UP*.15
	world.hero.velocity=Vector3.ZERO
	var i:=1
	var stalled:=0
	for tick in 10500:
		if i>=route.size(): break
		var point:Vector3=world.hero.global_position
		var here:=Vector2(point.x,point.z)
		var aim:=Vector2(route[i].x,route[i].z)
		if here.distance_to(aim)<.48:
			i+=1
			continue
		var d:=here.direction_to(aim)
		var steer:=Vector3(d.x,0,d.y).rotated(Vector3.UP,-world.camera.yaw)
		world.control.stick=-Vector2(steer.x,steer.z)
		await physics_frame
		var motion:Vector3=world.hero.global_position-point
		stalled=stalled+1 if Vector2(motion.x,motion.z).length()<.006 else 0
		if stalled>150:
			print("Path stall ",world.hero.global_position," next ",route[i])
			for j in world.hero.get_slide_collision_count():
				var hit:KinematicCollision3D=world.hero.get_slide_collision(j)
				print(hit.get_collider().get_path()," / ",hit.get_normal())
			break
	world.control.stick=Vector2.ZERO
	return i>=route.size()


func world_route(local:PackedVector3Array,district:Node3D) -> PackedVector3Array:
	var result:=PackedVector3Array()
	for p in local:result.append(district.to_global(p))
	return result



func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	world=current_scene
	world.settings.sound=false
	if is_instance_valid(world.civilians): world.civilians.clock_rate=0.0
	await physics_frame
	await physics_frame
	var node:Node3D=world.island.get_node_or_null("PortInlandFrontages")
	expect(is_instance_valid(node),"Port district remains in the same island")
	if not is_instance_valid(node):
		quit(failures)
		return
	var route:PackedVector3Array=node.get_meta("port_route")
	var points:PackedVector3Array=node.get_meta("port_cement")
	var fronts:int=node.get_meta("port_fronts")
	expect(int(node.get_meta("port_working_fronts",0))==3,"Port work details are mounted at three distinct businesses")
	var space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	var collars:=0
	for p in points:
		var hit:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.66,p-Vector3.UP*.10,1))
		var covered:bool=not hit.is_empty() and node.is_ancestor_of(hit.collider) and absf(hit.position.y-p.y)<.06
		collars+=int(covered)
		if not covered:print("Missing pavement at ",p," hit ",hit.get("position")," ",hit.get("collider"))
	expect(fronts==3 and collars==16,"Concrete on all sides of three new fronts and the old shed: %d / 16; fronts %d" % [collars,fronts])
	var tree_bed:Vector3=node.get_meta("port_palm_bed")
	var soil_hit:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(tree_bed+Vector3.UP*.38,tree_bed-Vector3.UP*.24,1))
	var ground_clean:bool=not soil_hit.is_empty() and not node.is_ancestor_of(soil_hit.collider)
	var palm_in_bed:=false
	for entry:Dictionary in world.island.inventory:
		if entry.kind!=&"paesaggio":continue
		var point:Vector3=entry.position
		if Rect2(-1575.85,-907.85,3.7,3.7).has_point(Vector2(point.x,point.z)):
			palm_in_bed=true
	print("Tree bed ground clear ",ground_clean," legacy greenery matched ",palm_in_bed)
	expect(ground_clean and palm_in_bed,"The existing palm keeps a permeable bed rather than a slab over its roots")
	var clips:=0
	var bare:=0
	var audited:=0
	for i in range(1,route.size()):
		var first:=route[i-1]
		var last:=route[i]
		var probes:=ceili(first.distance_to(last)/.5)
		for j in probes:
			var p:=first.lerp(last,float(j)/float(probes))
			var hit:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.17,p-Vector3.UP*.26,1))
			if i>=2 and not hit.is_empty():
				audited+=1
				if not node.is_ancestor_of(hit.collider):
					bare+=1
					if bare<5:print("Old surface on the internal path ",p,": ",hit.collider)
			if world.island.is_road_lane(Vector2(p.x,p.z),.14) or hit.is_empty() or hit.position.y>p.y+.26:
				if clips<5:print("Edge issue ",p," hit ",hit.get("position")," ",hit.get("collider"))
				clips+=1
	expect(clips==0,"Public path never enters the truck lane or intersects stacked freight")
	expect(bare==0,"All internal sidewalk samples are on bonded concrete: %d / %d" % [audited-bare,audited])
	expect(await walk(route),"Player traverses the quay approach and inland waterfront fronts")
	route.reverse()
	expect(await walk(route),"Player returns by the same sidewalk")
	expect(world.fleet.cars.size()==30,"Vehicle arrivals and parking remain intact")
	print("PORT_INLAND_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
