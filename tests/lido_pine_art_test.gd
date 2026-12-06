extends SceneTree
var failures:=0

func _initialize() -> void: run.call_deferred()
func expect(ok:bool,msg:String) -> void:
	print(("PASS " if ok else "FAIL "),msg)
	failures+=int(not ok)

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var land:Node3D=current_scene.island
	var lido:Node3D=land.get_node("ConnectedLido")
	var pine:Node3D=land.get_node("PineCreekThreshold")
	var stations:Array=lido.get_meta("promenade_stations",[])
	var boards:int=lido.get_meta("joined_boards",0)
	var links:Array=lido.get_meta("planned_links",[])
	expect(boards>=550,"lapped split cedar boards along entire original spine")
	expect(stations.size()>=15,"stone and plant edges on multiple sections")
	expect(links.size()==4,"design retains same spine and 3 public beach accesses")
	var bad:=0
	for q:Vector2 in stations:
		bad+=int(land.is_road_lane(q,2.2))
		for j in range(1,links.size()):
			var route:PackedVector2Array=links[j]
			for i in range(1,route.size()):
				bad+=int(q.distance_to(Geometry2D.get_closest_point_to_segment(q,route[i-1],route[i]))<4.7)
	expect(bad==0,"planter footprints clear of road and three promenade entrances")
	var crowns:Array=pine.get_meta("forest_crowns63",[])
	var rocks:Array=pine.get_meta("forest_rocks63",[])
	var duff:int=pine.get_meta("forest_duff63",0)
	var leaves:int=pine.get_meta("forest_understory63",0)
	expect(crowns.size()>=10 and rocks.size()>=7 and duff>=360 and leaves>=80,
		"Pine approach contains tall tree, rock, litter and fern layers")
	var pine_overlap:=0
	for q:Vector2 in crowns+rocks:
		pine_overlap+=int(land.is_road_lane(q,1.0) or q.x<181.5 or land.ground(q)<.02)
	expect(pine_overlap==0,"new forests and boulders remain off the walk, traffic and water")
	expect(pine.get_meta("forestry_installations",0)==2,"existing station and shelter remain")
	print("WOODLAND_COAST boards=",boards," stations=",stations.size()," trees=",crowns.size()," rocks=",rocks.size()," moss=",duff," understory=",leaves)
	quit(failures)
