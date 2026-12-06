extends "res://scripts/island/west_frontages.gd"

const ESTUARY_WALK := [
	Vector2(-253,1185),Vector2(-240,1191),Vector2(-227,1193),Vector2(-219,1202),
	Vector2(-216,1214),Vector2(-204,1225),Vector2(-190,1233),
]
const RIVER_WOOD := Color("#9f7657")
const SALT_REED := Color("#83944d")

func complete_blocks() -> void:
	super.complete_blocks()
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
