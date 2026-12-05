extends SceneTree
var failures:=0
func _initialize()->void:
	run.call_deferred()
func expect(ok:bool,what:String)->void:
	print(("PASS " if ok else "FAIL "),what)
	if not ok:failures+=1
func run()->void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var s:=current_scene
	s.settings.sound=false
	var land:Node3D=s.island
	for i in 12:await physics_frame
	var node:Node3D=land.get_node_or_null("StreetArtNight")
	expect(is_instance_valid(node),"Authored facade kit installed in actual unified map")
	if is_instance_valid(node):
		var manifests:Array=node.get_meta("street_art_61",[])
		var mounts:int=node.get_meta("street_art_mounts_61",0)
		var present:=0
		for row in manifests:
			print(row.name," has ",row.mounts," genuine elements")
			if int(row.mounts)>7:present+=1
		expect(manifests.size()==5 and present==5,"Artwork mounts cover each independently authored site")
		expect(mounts>=150 and mounts<440,"At least 150 controlled mounts, not bulk scattering")
		expect(not bool(node.find_child("AtelierSolids",false,false).get_child_count()),"Wall flush fittings leave gameplay collision unchanged")
	var floor:Node3D=land.get_node_or_null("AuditGroundFix")
	expect(is_instance_valid(floor),"Existing wall-to-walk repairs carried forward")
	if is_instance_valid(floor):
		var count:=0
		for child in floor.get_children():
			if child is MeshInstance3D and child.material_override is ShaderMaterial and child.material_override.shader.resource_path.ends_with("island_author_tiles.gdshader"):count+=1
		expect(count==3,"The three real paved surfaces use authored tile language")
	print("STREET_ART_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
