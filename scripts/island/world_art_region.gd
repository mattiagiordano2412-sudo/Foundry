extends "res://scripts/island/west_frontages.gd"

const ESTUARY_WALK := [
	Vector2(-253,1185),Vector2(-240,1191),Vector2(-227,1193),Vector2(-219,1202),
	Vector2(-216,1214),Vector2(-204,1225),Vector2(-190,1233),
]
const RIVER_WOOD := Color("#9f7657")
const SALT_REED := Color("#83944d")

func complete_blocks() -> void:
	super.complete_blocks()
	build_linked_blocks()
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
