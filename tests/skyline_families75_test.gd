extends SceneTree
const Kit:=preload("res://scripts/graphics/skyline_kit75.gd")
var failures:=0
func _initialize() -> void: run.call_deferred()
func expect(ok:bool,label:String) -> void:
	print(("PASS " if ok else "FAIL "),label)
	failures+=int(not ok)

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var s:=current_scene
	await physics_frame
	var land:Node3D=s.island
	var counts:Dictionary={}
	var districts:Dictionary={}
	var total:=0
	var seen_roofs:=0
	var roofs:Dictionary={}
	for id in [&"hotel_terrace",&"deco_spire",&"round_lantern",&"finned_cap",&"roof_garden",&"harbor_sawtooth",&"skybridge"]:
		var shape:=Kit.mesh_for(id)
		expect(shape!=null and shape.get_surface_count()>=2,"Blender module imports with separate materials: "+String(id))
		if shape:roofs[shape.get_instance_id()]=true
	for tower:Dictionary in land.tower_inventory:
		if not tower.has("skyline_family75"):
			continue
		var family:int=tower.skyline_family75
		var ward:int=tower.district
		counts[family]=int(counts.get(family,0))+1
		if not districts.has(ward):districts[ward]={}
		districts[ward][family]=true
		total+=int(tower.shape_sections75>=2)
	for node:MultiMeshInstance3D in land.find_children("*","MultiMeshInstance3D",true,false):
		if not node.multimesh or not node.multimesh.mesh:continue
		if roofs.has(node.multimesh.mesh.get_instance_id()):seen_roofs+=node.multimesh.instance_count
	print("SKYLINE_COUNTS ",counts," district_families ",districts," towers=",total," kit modules=",seen_roofs)
	var coastal:Dictionary={}
	var civic:Dictionary={}
	for ward in [5,6,8]:
		coastal.merge(districts.get(ward,{}))
	for ward in [0,1,2,7]:
		civic.merge(districts.get(ward,{}))
	expect(total>=46 and counts.size()==7 and coastal.size()>=6 and civic.size()>=6,
		"several distinct structural silhouettes occur in both civic and coastal skylines")
	expect(seen_roofs>=total,"asset modules are instanced in the actual game, not only saved as concepts")
	expect(s.fleet.cars.size()==30 and s.day_night.light_pool.size()==4,
		"the real vehicle fleet and mobile lights retain their cap")
	print("SKYLINE_FAMILIES75_RESULT failures=",failures)
	quit(failures)
