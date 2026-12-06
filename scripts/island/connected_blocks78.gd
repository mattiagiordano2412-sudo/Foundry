extends RefCounted
## Fills *gaps on already occupied roads*. Each built parcel must have a
## clear, ground-following connection onto an existing road shoulder. The
## planner cannot add a city to forest ground or create a separate streetscape.
const AREAS := [
	{"name":"Centro","pin":Vector2(-1181,-333),"radius":230.,"limit":13,"ward":0,"levels":Vector2i(3,8),"tone":Color("#cfb99f")},
	{"name":"Mercato","pin":Vector2(-1178,-208),"radius":175.,"limit":10,"ward":2,"levels":Vector2i(2,5),"tone":Color("#d2bca0")},
	{"name":"Lido","pin":Vector2(-255,-941),"radius":225.,"limit":12,"ward":8,"levels":Vector2i(2,7),"tone":Color("#dcc6b1")},

	{"name":"Valle","pin":Vector2(185,412),"radius":134.,"limit":9,"ward":7,"levels":Vector2i(2,4),"tone":Color("#cabaad")},

	{"name":"Marina","pin":Vector2(1279,1020),"radius":225.,"limit":12,"ward":6,"levels":Vector2i(3,8),"tone":Color("#d2c7af")},
]
const LEGAL_CELL := 27.
var occupied:Dictionary={}
var land:Node3D
var survey:Dictionary={}
var routes78:Array[Dictionary]=[]
var district_corners78:Dictionary={}
var furnishings78:=0

static func attach(to:Node3D) -> void:
	var maker:=new()
	maker.land=to
	await maker.run()

static func point(p:Vector3) -> Vector2:
	return Vector2(p.x,p.z)

func key(q:Vector2) -> Vector2i:
	return Vector2i((q/LEGAL_CELL).floor())

func index_plot(q:Vector2) -> void:
	var k:=key(q)
	if not occupied.has(k):occupied[k]=[]
	occupied[k].append(q)

func neighbors(q:Vector2,minimum:float,maximum:float) -> int:
	var c:=key(q)
	var n:=0
	var min2:=minimum*minimum
	var max2:=maximum*maximum
	var cells:=ceili(maximum/LEGAL_CELL)
	for i in range(-cells,cells+1):
		for j in range(-cells,cells+1):
			for p:Vector2 in occupied.get(c+Vector2i(i,j),[]):
				var d:=q.distance_squared_to(p)
				if d<min2:return -1
				if d<max2:n+=1
	return n

func run() -> void:
	for row:Dictionary in land.inventory:
		if row.kind==&"edificio":index_plot(point(row.position))
	for row:Dictionary in land.tower_inventory:index_plot(point(row.position))
	# Gather road samples before adding paths so they cannot affect selection.
	var lanes:Array[Dictionary]=[]
	for feature in land.map_features:
		if feature.kind=="roads" and feature.has("width"):
			var lane:PackedVector2Array=feature.points
			for i in range(1,lane.size()):
				var a:=lane[i-1]
				var b:=lane[i]
				var length:=a.distance_to(b)
				if length<.30:continue
				lanes.append({"a":a,"b":b,"dir":a.direction_to(b),"length":length,"width":float(feature.width)})
	for i in AREAS.size():
		var locality:Dictionary=AREAS[i]
		var count: int=await connect_corridor(i,locality,lanes)
		survey[locality.name]=count
		land.flush()
	land.set_meta("connected_blocks78",survey)
	land.set_meta("connected_routes78",routes78)
	land.set_meta("connected_furnishings78",furnishings78)
	print("CONNECTED_BLOCKS78 ",survey, " paths=",routes78.size())

func connect_corridor(area_id:int,params:Dictionary,lanes:Array[Dictionary]) -> int:
	var near:Array[Dictionary]=[]
	var pin:Vector2=params.pin
	var radius:float=params.radius
	for lane in lanes:
		if lane.width<4.2 or lane.width>17.5:continue
		if pin.distance_to(Geometry2D.get_closest_point_to_segment(pin,lane.a,lane.b))>radius:continue
		var units:=maxi(1,ceili(float(lane.length)/15.4))
		for j in units:
			var p:Vector2=(lane.a as Vector2).lerp(lane.b,(j+.5)/units)
			if p.distance_to(pin)>radius:continue
			near.append({"at":p,"dir":lane.dir,"width":lane.width,"order":p.distance_squared_to(pin)})
	# Round-robin outward, so the existing high-quality center isn't filled first.
	near.sort_custom(func(a:Dictionary,b:Dictionary) -> bool:
		var ar:=float(a.order)
		var br:=float(b.order)
		var ad:=absi(floori(sqrt(ar)/27.)-3)
		var bd:=absi(floori(sqrt(br)/27.)-3)
		return ad<bd if ad!=bd else ar<br)
	var count:=0
	var sector_budgets:Dictionary={}
	for lane in near:
		await land.world_slice()
		var p:Vector2=lane.at
		var d:Vector2=lane.dir
		var w:float=lane.width
		var cell:=Vector2i((p/43.).floor())
		if int(sector_budgets.get(cell,0))>=2:continue
		for side in [-1,1]:
			var normal:=d.orthogonal()*float(side)
			var curb:=p+normal*(w*.5+1.92)
			var yaw:=atan2(-normal.x,-normal.y)
			var style:=posmod(roundi(p.x*3.176+p.y*1.713)+side*21+area_id*17,251)
			var dim:=Vector2(11.9+(style%7)*1.48,10.2+(style%4)*1.14)
			for offset in [4.6,6.8,9.3]:
				var base:Vector2=curb+normal*(dim.y*.5+offset)
				var level:float=land.ground(base)
				if level<.78 or level>15.5 or land.lake_inundates(base,.4):continue
				if neighbors(base,dim.x*.78,42.)<2:continue
				var entry:Vector2=base-normal*(dim.y*.5+.81)
				if not route_clear(curb,entry,d,1.82):continue
				if not land.city_lot(base,dim.x,dim.y,yaw):continue
				var floors:Vector2i=params.levels
				floors.x+=style%(floors.y-floors.x+1)
				var site:Vector3=land.at(base)
				land.street_building(site,dim,floors.x,yaw,int(params.ward),style,2+style%2)
				pave(curb,entry,d,dim.x,params.tone)
				front_corner(curb,entry,d,yaw,area_id,style)
				routes78.append({"name":params.name,"center":site,"curb":curb,"entry":entry,"width":dim.x,"yaw":yaw})
				index_plot(base)
				count+=1
				sector_budgets[cell]=int(sector_budgets.get(cell,0))+1
				break
			if count>=int(params.limit):return count
	return count

func route_clear(from:Vector2,to:Vector2,axis:Vector2,width:float) -> bool:
	var start:float=land.ground(from)
	for i in range(0,7):
		var mid:=from.lerp(to,float(i)/6.)
		for s in [-1.0,0.0,1.0]:
			var q:Vector2=mid+axis*width*float(s)
			if land.is_road_lane(q,.14) or land.point_reserved(q,.10):
				return false
			var height: float=land.ground(q)
			if height<.67 or absf(height-start)>.69:
				return false
	return true

func pave(curb:Vector2,entry:Vector2,axis:Vector2,width:float,tone:Color) -> void:
	var steps:=maxi(2,ceili(curb.distance_to(entry)/1.15))
	for i in steps:
		var a:=curb.lerp(entry,float(i)/steps)
		var b:=curb.lerp(entry,float(i+1)/steps)
		var breadth:=lerpf(1.63,minf(4.2,width*.32),float(i)/steps)
		var n:=axis*breadth
		var corners:=PackedVector2Array([a-n,a+n,b+n,b-n])
		if not land.is_road_lane(a-n,.14) and not land.is_road_lane(a+n,.14) and not land.is_road_lane(b-n,.14) and not land.is_road_lane(b+n,.14):
			land.ground_patch(corners,.153,tone.lerp(Color("#b8a48c"),float(i%3)*.10))
			if is_instance_valid(land.detail_dressing):
				land.detail_dressing.record_quad(land.at(corners[0])+Vector3.UP*.153,land.at(corners[1])+Vector3.UP*.153,
					land.at(corners[3])+Vector3.UP*.153,land.at(corners[2])+Vector3.UP*.153,1)
	# Register the connection as a real path and extend the walk along the
	# fronts rather than merging all gardens into a single paved surface.
	land.walking_routes.append(PackedVector2Array([curb,entry]))


func front_corner(curb:Vector2,entry:Vector2,tangent:Vector2,yaw:float,ward:int,seed_value:int) -> void:
	var cell:=Vector2i((curb/38.).floor())
	if district_corners78.has(cell):return
	var pivot:=curb.lerp(entry,.47)
	for side in [-1,1]:
		var place:=pivot+tangent*float(side)*(2.7+float(seed_value%3)*.36)
		if land.is_road_lane(place,1.08) or land.point_reserved(place,.66) or absf(land.ground(place)-land.ground(curb))>.45:
			continue
		var footing:Vector3=land.at(place)
		var orientation:=yaw+(PI if side>0 else 0.)
		land.lamp(footing,orientation-PI*.5)
		match ward:
			0,4:
				land.flower_box(footing+tangent3(tangent)*float(side)*1.13,Vector2(1.34,.72),yaw)
			1,3:
				land.bicycle_racks(footing+tangent3(tangent)*float(side)*1.24,yaw)
			_:
				land.bench(footing+tangent3(tangent)*float(side)*1.31,yaw)
		district_corners78[cell]=true
		furnishings78+=1
		return

func tangent3(t:Vector2) -> Vector3:
	return Vector3(t.x,.12,t.y)
