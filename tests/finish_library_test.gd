extends SceneTree
var failures:=0
func _initialize()->void:run.call_deferred()
func expect(ok:bool,copy:String)->void:
	print(("PASS " if ok else "FAIL "),copy)
	failures+=int(not ok)

func has_library(mat:Material,atlas:Texture2D)->bool:
	return mat is ShaderMaterial and mat.get_shader_parameter("finish_library")==atlas

func stats(node:Node,atlas:Texture2D)->Vector3i:
	var out:=Vector3i.ZERO
	for view in node.find_children("*","MeshInstance3D",true,false):
		if has_library(view.material_override,atlas):out.x+=1
	for view in node.find_children("*","MultiMeshInstance3D",true,false):
		if has_library(view.material_override,atlas):out.x+=1
		if not view.multimesh:continue
		if view.multimesh.mesh.resource_name=="Foundry 44-triangle chamfer cell":
			var count:int=view.multimesh.instance_count
			out.y+=count
			out.z=maxi(out.z,view.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3)
	return out

func run()->void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var s:=current_scene
	s.settings.sound=false
	await physics_frame
	var atlas:=load("res://assets/environment/detail/finish_library57.png") as Texture2D
	expect(is_instance_valid(atlas) and atlas.get_size()==Vector2(512,512) and atlas.get_image().has_mipmaps(),"One mipmapped 512-square shared texture is in the actual game package")
	if not is_instance_valid(atlas):
		quit(failures)
		return
	var tagged:=0
	for name_value in ["BoroughMarketBlocks","PortInlandFrontages","PineCreekThreshold"]:
		var n:Node=s.island.get_node_or_null(name_value)
		if not is_instance_valid(n):
			expect(false,"Missing " + name_value)
			continue
		var c:=stats(n,atlas)
		expect(c.x>0 and c.y>0 and c.z==44,"%s uses shared materials and selected 44-triangle chamfers, %s" % [name_value,c])
		tagged+=c.y
	var walls:=0
	for read:Dictionary in s.island.facade_records:
		if has_library(read.material,atlas):walls+=1
	expect(walls>500,"Shared procedural facades use the same material library: %d surfaces" % walls)
	var all:=stats(s.island,atlas)
	expect(all.y>=tagged and all.y>0 and all.y<14000 and all.z==44,"Selective chamfers are bounded and retain cheap bulk boxes: %s" % all)
	expect(s.fleet.cars.size()==30,"Vehicle arrivals and parking remain intact")
	print("FINISH_LIBRARY_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
