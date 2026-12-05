extends SceneTree
var issues:=0

func _initialize()->void:
	run.call_deferred()

func expect(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL "),label)
	if not ok:issues+=1

func run()->void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var s:=current_scene
	s.settings.sound=false
	var land:Node3D=s.island
	for i in 16:await physics_frame
	var patch:Node3D=land.get_node_or_null("AuditGroundFix")
	expect(is_instance_valid(patch),"Shared hardscape installed in unified map")
	var moved:Array=land.get_meta("map_audit_tree_resolved",[])
	var moves:=0
	var anchors:=0
	var space:PhysicsDirectSpaceState3D=s.stage.get_world_3d().direct_space_state
	for row in moved:
		var old:=Vector2(row[0].x,row[0].z)
		var dest:=Vector2(row[1].x,row[1].z)
		if row[6]:
			moves+=1
			expect(not land.is_road_lane(dest,1.3),"Relocated root stays out of lanes %s → %s" % [old,dest])
		if old.distance_to(Vector2(1362.,1162.))<.2 or old.distance_to(Vector2(1363.08,1134.38))<.2 or old.distance_to(Vector2(847.13,168.05))<.2 or old.distance_to(Vector2(851.852,163.583))<.2:
			if row[6]:anchors+=1
			print("Confirmed target ",old," → ",dest," kind ",row[3]," scale ",row[2])
	expect(anchors==4,"Both joint east canopies, tower and sailmaker trees moved as whole trees")
	expect(moves>20,"Moved %d of %d matched tree records while keeping tree count" % [moves,moved.size()])
	if is_instance_valid(patch):
		for n in ["terrace_bridge","valley_apron","east_apron"]:
			var samples:PackedVector3Array=patch.get_meta(n,PackedVector3Array())
			var hits:=0
			for p in samples:
				var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.1,p-Vector3.UP*.08,1))
				if hit and patch.is_ancestor_of(hit.collider):hits+=1
			expect(samples.size()>=65 and hits>samples.size()*.58,"%s: %d / %d ground contacts, excluding taller existing construction" % [n,hits,samples.size()])
		var direct:=0
		for x in [1351.,1354.,1357.,1360.]:
			for z in [1174.,1176.,1178.,1180.]:
				var q:=Vector2(x,z)
				var p:Vector3=land.at(q)
				var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.55,p+Vector3.UP*.16,1))
				if hit and patch.is_ancestor_of(hit.collider):direct+=1
		expect(direct==16,"Old terrace seam now covered across its width, not just the centerline")
	print("AUDIT_FIX_RESULT failures=",issues)
	unload_current_scene()
	await process_frame
	quit(issues)
