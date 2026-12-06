extends SceneTree
var failures:=0
func _initialize() -> void: run.call_deferred()
func expect(ok:bool,label:String) -> void:
	print(("PASS " if ok else "FAIL "),label)
	failures+=int(not ok)

func image_value(info:Dictionary,q:Vector2) -> float:
	var image:Image=info.debug_sample
	var box:Rect2=info.bounds
	var uv:=Vector2i(((q-box.position)/box.size*Vector2(image.get_size())).floor())
	return image.get_pixel(clampi(uv.x,0,image.get_width()-1),clampi(uv.y,0,image.get_height()-1)).r

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var s:=current_scene
	await physics_frame
	var land:Node3D=s.island
	var info:Dictionary=land.get_meta("urban_fabric76",{})
	if not info.has("debug_sample"):
		expect(false,"semantic urban material assigned in the live island")
		quit(failures)
		return
	expect(int(info.materials)>0 and int(info.footprints)>=650 and info.zones.size()>=7,
		"ground material covers the network: %d real lots / %d developed zones / %d terrain materials" %
		[info.footprints,info.zones.size(),info.materials])
	expect(int(info.joins)>=1650,"seams between plots and roads are joined, not individual pad stickers (%d joined cells)" % info.joins)
	var lot_coverage:=0
	var foot_count:=0
	for tower:Dictionary in land.tower_inventory:
		var body:Vector3=tower.position
		var center:=Vector2(body.x,body.z)
		var footprint:Vector2=tower.get("footprint76",Vector2(18.,19.))
		var yaw:float=tower.get("yaw76",0.)
		for axis in [Vector2(1,0),Vector2(-1,0),Vector2(0,1),Vector2(0,-1)]:
			var spot:Vector2=center+((footprint*.5+Vector2.ONE*.85)*axis).rotated(-yaw)
			if not land.is_road_lane(spot,.08):
				foot_count+=1
				lot_coverage+=int(image_value(info,spot)>.75)
	expect(foot_count>=190 and lot_coverage>=foot_count*.92,
		"building bases have continuous hard ground on all sampled sides: %d/%d" % [lot_coverage,foot_count])
	var garden:=0
	for q in [Vector2(1331,1135),Vector2(1289,1128),Vector2(1314,1136),Vector2(1384,891),Vector2(1276,1025)]:
		garden+=int(image_value(info,q)<.53)
	expect(garden>=3 and image_value(info,Vector2(222,198))<.1 and image_value(info,Vector2(999,-333))<.1,
		"identified green pockets and Pine/forest remain green")
	var block_samples:=0
	var joined:=0
	for a in [Vector2(1210,1154),Vector2(1231,1140),Vector2(1274,1113),Vector2(1337,1114),Vector2(1360,1120),Vector2(1360,1186)]:
		for i in 8:
			var q:Vector2=a+Vector2.from_angle(float(i)*TAU/8.)*8.6
			joined+=int(image_value(info,q)>.45)
			block_samples+=1
	expect(joined>24,"western bay ground around the reported buildings is visibly joined (%d/%d test samples)" % [joined,block_samples])
	expect(float(info.sidewalk_metres)>1000.,
		"terrain-following sidewalk runs along urban road shoulders")
	var west:=land.get_node_or_null("MarinaWestQuarter74") as Node3D
	var additions:=0
	var western_plots:Array=west.get_meta("west_plots74",[]) if west else []
	for site:Dictionary in western_plots:
		if not site.get("infill76",false):continue
		var point:Vector2=site.location
		var foot:Vector2=site.size
		var face:Vector2=point+Vector2(0.,foot.y*.5+1.2).rotated(-float(site.yaw))
		additions+=int(image_value(info,face)>.61)
	var gallery:=float(west.get_meta("west_gallery_m76",0.)) if west else 0.
	expect(additions>=2 and gallery>17.,
		"new west blocks are grounded, with %.1f m of added paved aisle and %d tested hard-surface fronts" % [gallery,additions])
	expect(s.fleet.cars.size()==30 and s.day_night.light_pool.size()==4,
		"no change to vehicle count or dynamic lights")
	print("URBAN_FABRIC76_RESULT failures=",failures)
	quit(failures)
