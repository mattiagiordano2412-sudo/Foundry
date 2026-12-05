extends SceneTree

const Metro := preload("res://scripts/island/metro_buildings.gd")
const TRUNK_ROUTE_HASH := "3ee9a8d113704db1398fb8d91764711522439dc91ffec4835b88b7dd638b325f"
var problems := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label_name: String) -> void:
	print(("PASS " if ok else "FAIL "),label_name)
	problems+=int(not ok)

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var s:=current_scene
	s.settings.sound=false
	Engine.max_fps=0
	for i in 12:
		await physics_frame
	var land:Node3D=s.island
	var sites: Array=land.architecture_sites
	var districts := {}
	var total := {}
	for site:Dictionary in sites:
		var district: int=site.district
		var family: int=site.family
		if not districts.has(district):
			districts[district]={}
		districts[district][family]=int(districts[district].get(family,0))+1
		total[family]=int(total.get(family,0))+1
	print("CITY_FAMILY_COUNTS ",total," WARDS ",districts)
	expect(sites.size()>=1700 and total.size()==Metro.FAMILY_NAMES.size(),"eight real forms across at least 1,700 built lots")
	for district:int in [Metro.District.CIVIC,Metro.District.FINANCIAL,Metro.District.MARKET,Metro.District.RAIL,Metro.District.MARINA,Metro.District.SERVICE]:
		var data:Dictionary=districts.get(district,{})
		expect(data.size()>=3,"district %s mixes different buildings within its own language" % Metro.District.keys()[district])
	expect(int(districts[Metro.District.CIVIC][Metro.BuildingFamily.ARCADE])>int(districts[Metro.District.CIVIC][Metro.BuildingFamily.DECO]),
		"civic ward has a stronger portico identity than downtown offices")
	expect(int(districts[Metro.District.MARINA][Metro.BuildingFamily.TERRACE])>int(districts[Metro.District.MARINA][Metro.BuildingFamily.ROW]),
		"bay-facing terraces are more prominent at the marina than inland rows")
	var roles:={}
	var shop_names:={}
	for store:Dictionary in land.shopfronts:
		if store.has("trade"):
			roles[store.trade]=int(roles.get(store.trade,0))+1
		shop_names[store.name]=true
	print("STOREFRONT_ROLES ",roles," distinct ",shop_names.size())
	expect(roles.size()==6 and shop_names.size()>=95,"six visibly differentiated storefront uses and their names survive")
	var hash_context:=HashingContext.new()
	hash_context.start(HashingContext.HASH_SHA256)
	for i in 9:
		hash_context.update(land.road_segments[i].to_byte_array())
	expect(hash_context.finish().hex_encode()==TRUNK_ROUTE_HASH,"the first nine road alignments are unchanged")
	var tested:=0
	var in_road:=0
	var parking:Array[RID]=[]
	for car:SandboxVehicle in s.fleet.cars:
		parking.append(car.get_rid())
	for route:PackedVector2Array in land.metro_roads:
		for i in range(1,route.size()-3,5):
			var a:=route[i]
			var b:=route[i+3]
			var low:float=land.road_height(a,10.0)
			var high:float=land.road_height(b,10.0)
			var ray:=PhysicsRayQueryParameters3D.create(Vector3(a.x,low+.94,a.y),Vector3(b.x,high+.94,b.y),1,parking)
			tested+=1
			var hit:=land.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty():
				in_road+=1
				if in_road<=5:
					print("Road obstruction at ",hit.get("position")," ",hit.get("collider"))
	print("ROAD_SAMPLING ",tested," rays ",in_road," obstacles")
	expect(tested>1100 and in_road==0,"metro roads stay clear on the collision layer")
	for example in [
		[Metro.BuildingFamily.ARCADE,Vector2(-1130,-373)],
		[Metro.BuildingFamily.DECO,Vector2(-1103,-470)],
		[Metro.BuildingFamily.ROW,Vector2(-1381,-249)],
		[Metro.BuildingFamily.TERRACE,Vector2(1011,928)],
		[Metro.BuildingFamily.DEPOT,Vector2(-300,350)],
		[Metro.BuildingFamily.PORCH,Vector2(680,208)]]:
		var near:Dictionary={}
		var best:=INF
		for site:Dictionary in sites:
			if int(site.family)!=int(example[0]):
				continue
			var p:Vector3=site.position
			var d:float=Vector2(p.x,p.z).distance_squared_to(example[1])
			if d<best:
				best=d
				near=site
		if not near.is_empty():
			var base:Vector3=near.position
			var direction:=Vector3(sin(near.yaw),0,cos(near.yaw))
			var lateral:=Vector3(direction.z,0,-direction.x)
			var stand:Vector3=base+direction*(near.front+4.0)+lateral*near.width*.27
			var aim:Vector3=base+Vector3.UP*(near.height*.31)
			print("CITY_VIEW ",Metro.FAMILY_NAMES[example[0]]," EYE=",land.at(Vector2(stand.x,stand.z))+Vector3.UP*1.63,
				" TARGET=",aim," yaw=",near.yaw)
	print("CITY_ARCHITECTURE failures=",problems)
	quit(problems)
