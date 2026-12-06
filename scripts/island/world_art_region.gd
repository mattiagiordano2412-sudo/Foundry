extends "res://scripts/island/west_frontages.gd"

const ESTUARY_WALK := [
	Vector2(-253,1185),Vector2(-240,1191),Vector2(-227,1193),Vector2(-219,1202),
	Vector2(-216,1214),Vector2(-204,1225),Vector2(-190,1233),
]
const RIVER_WOOD := Color("#9f7657")
const SALT_REED := Color("#83944d")

func complete_blocks() -> void:
	await super.complete_blocks()
	build_linked_blocks()
	finish_city_layers()
	var route := smooth_route(ESTUARY_WALK,false)
	var walk := PackedVector2Array()
	for q in route:
		if ground(q)<SEA_LEVEL+.60:
			break
		walk.append(q)
	if walk.size()<4:
		return
	add_walk(walk,2.65,RIVER_WOOD)
	dress_river_edge(walk)
	var end := walk[-1]
	var along := walk[walk.size()-3].direction_to(end)
	var flank := Vector2(-along.y,along.x)
	var seat := at(end+flank*1.52)
	bench(seat,atan2(along.x,along.y))
	signboard(at(walk[2]+walk[1].direction_to(walk[3]).orthogonal()*1.7),"FOCE",.87)
	record("Passaggio sul bordo della foce",&"struttura",at(end))
	set_meta("estuary_walk",walk)

func build_linked_blocks() -> void:
	# Continue occupied frontages on both sides of the retained connectors.
	# Avoid waterfront courts and the protected Pine/Hood parcel.
	var neighborhoods := [
		[Rect2(-1471,-555,404,244),[District.CIVIC,District.FINANCIAL],12],
		[Rect2(-1649,-405,258,233),[District.MARKET,District.RAIL],10],
		[Rect2(978,629,453,320),[District.MARINA,District.OCEAN],12],
		[Rect2(-935,-451,254,378),[District.MARKET,District.CANAL],10],
	]
	var additions := {}
	for entry in neighborhoods:
		var area: Rect2 = entry[0]
		var count := 0
		for street in street_groups:
			var ward: int = street.district
			if not ward in entry[1]:
				continue
			count += link_street_blocks(street,area,int(entry[2])-count)
			if count>=int(entry[2]):
				break
		additions[area.position] = count
	set_meta("linked_block_additions",additions)
	print("LINKED_BLOCKS ",additions)

func link_street_blocks(street: Dictionary,area: Rect2,limit: int) -> int:
	var path: PackedVector2Array = street.path
	var width: float = street.width
	var district: int = street.district
	var count := 0
	for i in range(3,path.size()-3,5):
		if not area.has_point(path[i]):
			continue
		var forward := path[i-2].direction_to(path[i+2])
		for side in [-1,1]:
			var normal := forward.orthogonal()*float(side)
			var yaw := atan2(-normal.x,-normal.y)
			var style := posmod(roundi(path[i].x*1.72+path[i].y*2.39)+int(side)*17,97)
			var dims := Vector2(11.0+float(style%6)*.96,9.5+float(style%4)*1.48)
			var center := path[i]+normal*(width*.5+7.82+dims.y*.5)
			if not city_lot(center,dims.x,dims.y,yaw):
				center += normal*7.9
				if not city_lot(center,dims.x,dims.y,yaw):
					continue
			var base := at(center)
			var stories := 3+style%4+int(district==District.FINANCIAL)
			street_building(base,dims,stories,yaw,district,style,2)
			var threshold := path[i]+normal*(width*.5+1.65)
			frontage_apron(threshold,center,forward,dims.x*.86)
			count += 1
			if count>=limit:
				return count
	return count

func dress_river_edge(walk: PackedVector2Array) -> void:
	for i in range(2,walk.size()-2,3):
		var direction := walk[i-1].direction_to(walk[i+1])
		var across := Vector2(direction.y,-direction.x)
		for edge in [-1,1]:
			var q := walk[i]+across*float(edge)*(2.6+1.35*sin(i*.81))
			# Preserve a continuous clear way even at the inside of curves.
			if near_river_route(q,walk):
				continue
			var foot := at(q)
			if foot.y<SEA_LEVEL+.31:
				continue
			var size := .79+float(i%5)*.12
			shrub(foot,size)
			for reed in 4:
				var p := q+across*float(edge)*(1.3+float(reed%2)*.7)+direction*(float(reed)-1.5)*.87
				if near_river_route(p,walk) or ground(p)<SEA_LEVEL+.26:
					continue
				var root := at(p)
				grass_patch(root,1.52+float((i+reed)%4)*.20,reed*.89)
				if reed%3==0:
					beam(root,root+Vector3(.11,.83,.08),.035,SALT_REED)
			if i%2==0:
				crag(at(q+across*float(edge)*1.1)+Vector3.UP*.14,Vector3(2.12,.73,1.64)*size,METRO_PAVERS,i*.59)

func near_river_route(q: Vector2,route: PackedVector2Array) -> bool:
	if forestry_path(q) or is_road_lane(q,1.95):
		return true
	for i in range(1,route.size()):
		if q.distance_squared_to(Geometry2D.get_closest_point_to_segment(q,route[i-1],route[i]))<2.1*2.1:
			return true
	return false

# A second scale of built city. Nearer houses and podiums keep real doors and
# pavements; towers stand a block back, not as isolated objects on roadside grass.
const LAYERS73 := [
	["Centro / finanza",Rect2(-1448,-614,502,330),[District.CIVIC,District.FINANCIAL],12,5,96.],
	["Mercato / stazione",Rect2(-1610,-407,519,410),[District.MARKET,District.RAIL],12,2,63.],
	["Canale / levante",Rect2(-1006,-626,431,530),[District.CANAL,District.MARKET,District.FINANCIAL],13,3,68.],
	["Marina interna",Rect2(910,748,509,350),[District.MARINA,District.OCEAN],17,5,88.],
	["Costa nord",Rect2(1030,452,447,292),[District.OCEAN,District.MARINA],14,4,91.],
	["Collegamento ovest",Rect2(-1474,-240,513,306),[District.CIVIC,District.RAIL,District.MARKET],13,2,55.],
]
const ACCESS73 := [Color("#cabaa4"),Color("#c1afa0"),Color("#b7b1a5"),Color("#ddc5af"),Color("#d6c6b7"),Color("#b9afa4")]

func finish_city_layers() -> void:
	var report:Dictionary={}
	for i in LAYERS73.size():
		var entry:Array=LAYERS73[i]
		var bounds:Rect2=entry[1]
		var towers:=0
		var blocks:=0
		var places:=PackedVector3Array()
		for street in street_groups:
			if not int(street.district) in entry[2]:continue
			if towers>=int(entry[4]):break
			towers+=finish_city_lane(street,bounds,int(entry[4])-towers,i,true,places,float(entry[5]))
		for street in street_groups:
			if not int(street.district) in entry[2]:continue
			if blocks>=int(entry[3]):break
			blocks+=finish_city_lane(street,bounds,int(entry[3])-blocks,i,false,places,float(entry[5]))
		report[entry[0]]={"blocks":blocks,"towers":towers,"places":places}
	set_meta("city_layers73",report)
	for key in report:
		print("CITY_LAYER73 ",key," blocks=",report[key].blocks," towers=",report[key].towers)

func finish_city_lane(street:Dictionary,bounds:Rect2,limit:int,zone:int,tall:bool,places:PackedVector3Array,cap:float) -> int:
	var path:PackedVector2Array=street.path
	var width:float=street.width
	var ward:int=street.district
	var count:=0
	for i in range(3,path.size()-3,5 if tall else 3):
		var q:=path[i]
		if not bounds.has_point(q):continue
		var forward:=path[i-2].direction_to(path[i+2])
		for side in [-1,1]:
			var normal:=forward.orthogonal()*float(side)
			var yaw:=atan2(-normal.x,-normal.y)
			var style:=posmod(roundi(q.x*1.63+q.y*2.39)+side*19+zone*7,113)
			var dims:=Vector2(18.5+float(style%6)*1.32,16.3+float(style%5)*1.29) if tall else Vector2(11.9+float(style%5)*1.21,10.8+float(style%4)*1.07)
			var offsets := PackedFloat32Array([19.8,28.5,35.9] if tall else [5.4,9.3,13.7])
			for gap in offsets:
				var p:=q+normal*(width*.5+gap+dims.y*.5)
				var grade:=ground(p)
				var clear:=true
				for v in places:
					var d:=Vector2(v.x,v.z).distance_squared_to(p)
					if d<(27.*27. if tall else 15.*15.):
						clear=false
						break
				if not clear or grade<.90 or grade>20.:
					continue
				if not city_lot(p,dims.x,dims.y,yaw):continue
				var base:=at(p)
				var adj:=q+normal*(width*.5+1.75)
				if tall:
					var h:=lerpf(cap*.70,cap,style%13/12.)
					tower_profile(base,dims,h,yaw,ward,style)
					# A courtyard, side entrance and rear return, with an open route
					# back to the main pavement where neighbouring usage permits it.
					var first:=p-normal*(dims.y*.5+.52)
					var curb:Vector2=adj
					if not path_sheltered73(curb,first,p):
						curb=first-normal*4.85
					ground_link73(curb,first,forward,minf(5.2,dims.x*.33),ACCESS73[zone])
					tower_threshold73(first,forward,normal,yaw,zone,style)
				else:
					var levels:=3+style%4+int(zone in [0,3,4])
					street_building(base,dims,levels,yaw,ward,style,2+(style%2))
					frontage_apron(adj,p,forward,dims.x*.83)
					if style%3!=0:
						tower_threshold73(p-normal*(dims.y*.5+.68),forward,normal,yaw,zone,style)
				places.append(base)
				count+=1
				break
			if count>=limit:return count
	return count

func path_sheltered73(a:Vector2,b:Vector2,own:Vector2) -> bool:
	for i in 7:
		var q:=a.lerp(b,float(i)/6.)
		if is_road_lane(q,.41) or absf(ground(q)-ground(b))>1.55: return false
		for lot in reserved_lots:
			if lot.has_point(q) and lot.get_center().distance_to(own)>2.0:
				return false
	return true

func ground_link73(a:Vector2,b:Vector2,axis:Vector2,width:float,tone:Color) -> void:
	var half:=axis*width*.5
	var steps:=maxi(2,ceili(a.distance_to(b)/1.65))
	for k in steps:
		var p:=a.lerp(b,float(k)/steps)
		var q:=a.lerp(b,float(k+1)/steps)
		var corners:=PackedVector2Array([p-half,p+half,q+half,q-half])
		var good:=true
		for point in corners:
			if is_road_lane(point,.11) or ground(point)<.64:good=false
		if good:ground_patch(corners,.142,tone)

func tower_threshold73(entry:Vector2,axis:Vector2,toward_building:Vector2,yaw:float,zone:int,variant:int) -> void:
	var q:=entry-toward_building*2.10+axis*(-3.82 if variant%2==0 else 3.82)
	if is_road_lane(q,1.3) or point_reserved(q,.87) or ground(q)<.77:
		return
	var base:=at(q)+Vector3.UP*.14
	if zone in [3,4]:
		flower_box(base,Vector2(2.42,1.35),yaw)
		bench(at(q-axis*2.2)+Vector3.UP*.14,yaw)
	elif zone in [1,2,5]:
		bicycle_racks(base,yaw)
		if variant%2==0:bench(at(q-axis*2.2)+Vector3.UP*.13,yaw)
	else:
		flower_box(base,Vector2(2.18,1.40),yaw)
	if variant%3==0:
		var lum:=q-toward_building*.81
		if not is_road_lane(lum,1.25) and not point_reserved(lum,.35):
			lamp(at(lum)+Vector3.UP*.15,yaw)

func finish_outer_town73() -> void:
	var report:Dictionary={}
	for zone in [
		["Borgo",Rect2(510,-93,385,407),BOROUGH_STREETS,District.LIDO,9],
		["Lido alto",Rect2(-323,-895,280,148),[[District.LIDO,9.3,LIDO_BOULEVARD]],District.LIDO,7],
		["Darsena esterna",Rect2(-1535,-1000,177,150),[[District.SERVICE,8.0,[Vector2(-1518,-957),Vector2(-1494,-950),Vector2(-1464,-942),Vector2(-1438,-933),Vector2(-1409,-925),Vector2(-1381,-918)]]],District.SERVICE,6],
	]:
		var positions:=PackedVector3Array()
		var count:=0
		for street in zone[2]:
			var route:=smooth_route(street[2],false)
			for i in range(4,route.size()-3,5):
				var q:=route[i]
				var scope:Rect2=zone[1]
				if not scope.has_point(q):continue
				# Do not invent a frontage along a line that is not actually a street.
				if not is_road_lane(q,1.35):continue
				var direction:=route[i-2].direction_to(route[i+2])
				for side in [-1,1]:
					var normal:=direction.orthogonal()*float(side)
					var style:=posmod(roundi(q.x*1.23+q.y*2.39)+int(side)*11,53)
					var yaw:=atan2(-normal.x,-normal.y)
					var dims:=Vector2(12.+float(style%5)*1.6,10.4+float(style%4)*1.1)
					var p:=q+normal*(float(street[1])*.5+7.7+dims.y*.5)
					if not city_lot(p,dims.x,dims.y,yaw): continue
					var place:=at(p)
					var district:int=zone[3]
					street_building(place,dims,2+style%3,yaw,district,style,2 if style%3!=0 else 0)
					var curb:=q+normal*(float(street[1])*.5+1.65)
					var entry:=p-normal*(dims.y*.5+.52)
					if path_sheltered73(curb,entry,p):
						ground_link73(curb,entry,direction,minf(5.1,dims.x*.42),ACCESS73[2 if district==District.SERVICE else 4])
					tower_threshold73(entry,direction,normal,yaw,2 if district==District.SERVICE else 4,style)
					positions.append(place)
					count+=1
					if count>=int(zone[4]):break
				if count>=int(zone[4]):break
			if count>=int(zone[4]):break
		report[zone[0]]=positions
		print("OUTER_TOWN73 ",zone[0]," blocks=",positions.size())
	set_meta("outer_town73",report)
	flush()
	flush_metro_sectors()
	flush_contact_aprons59()
