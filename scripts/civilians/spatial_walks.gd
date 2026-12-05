extends RefCounted
## Unified world: register real public paths instead of spawning a neighborhood
## on one showcase corridor. Cache checked routes by small, disjoint blocks.
const BLOCK := 26.0
const EDGE := 92.0
const WalkRoutes := preload("res://scripts/civilians/routes.gd")
const District := preload("res://scripts/civilians/neighborhoods.gd")
const MAX_CACHE := 180

var index := {}
var checked := {}
var visits := {}
var anchors := {}

func cell(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x/BLOCK),floori(point.y/BLOCK))

static func planar(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

func register(ground: Node3D, wards: Array[Dictionary], venues: Dictionary) -> void:
	for ward in wards:
		anchors[ward.key] = ward.route
		for i in 6:
			var route: PackedVector2Array=ward.route
			var p:=route[0].lerp(route[1],(float(i)+.5)/6.)
			var axis:=route[0].direction_to(route[1])
			for offset in [-1.0,1.0]:
				var foot:=p+axis.orthogonal()*float(offset)*float(ward.width)*.71
				var position: Vector3=ground.at(foot)
				add(position,axis,int(ward.key),1,"",3)
	for site: Dictionary in venues.values():
		var key := int(site.ward)
		var route: PackedVector2Array=site.route
		var axis:=route[0].direction_to(route[1])
		visits[site.name]=site
		for i in 5:
			var p:=route[0].lerp(route[1],(float(i)+.5)/5.)
			var position: Vector3=ground.at(p)
			add(position,axis,key,1,String(site.name),5)
	var atlas: Node3D=ground.detail_dressing
	if not is_instance_valid(atlas):
		return
	for sector: Vector2i in atlas.atlas:
		for item: Array in atlas.atlas[sector]:
			var mode:=int(item[3])
			if mode!=1 and mode!=0:
				continue # Asphalt is not a pedestrian starting point.
			var location: Vector3=item[0]
			var key:=associate(planar(location),int(item[2]))
			var axis:=Vector2.from_angle(float(item[1]))
			add(location,axis,key,mode,"",1)

	# Follow the exact striped lanes authored in the existing scene. All
	# other schedules stay on the pedestrian side of the road index.
	for entry: Array in ground.TRANSIT_CROSSINGS:
		var point: Vector2=entry[0]
		if ground.away_from_road(point,4.0):
			continue
		var axis: Vector2=entry[1].normalized().orthogonal()
		var theme: int=atlas.theme(point,ground.ground(point))
		add(ground.at(point),axis,associate(point,theme),4,"",6)
	var town:=ground.find_child("CountyNeighborhoods",true,false)
	if is_instance_valid(town) and is_instance_valid(town.district):
		var direction: Vector3=town.district.global_basis.x
		var axis:=planar(direction).normalized()
		for value in [7.05,36.85,60.25,70.85,91.2,105.9]:
			var p: Vector3=town.district.to_global(Vector3(0.,.025,-value))
			add(p,axis,associate(planar(p),8),4,"",6)


func associate(point: Vector2, style: int) -> int:
	# Presentation and job families remain local even on streets without an
	# authored landmark, rather than inheriting the last loaded crowd.
	var pools: Array
	match style:
		0: pools=[0,13,1]
		1: pools=[1,13,18,0]
		2: pools=[10,12,8]
		3: pools=[2,9]
		4: pools=[6,18,9]
		5: pools=[4,14,9]
		6: pools=[4,14,6,5]
		7: pools=[3,15,11]
		8: pools=[22,23,24]
		9:
			if point.x<150.0 and point.y<155.0:
				pools=[22,23,24]
			else:
				pools=[19,20,21]
		11: pools=[7,11,8]
		_: pools=[7,9,6,5,8,17]
	var nearest:=INF
	var choice:=int(pools[0])
	for key: int in pools:
		var walk: PackedVector2Array=anchors[key]
		var error:=Geometry2D.get_closest_point_to_segment(point,walk[0],walk[1]).distance_squared_to(point)
		if error<nearest:
			nearest=error
			choice=key
	return choice

func add(p:Vector3,d:Vector2,key:int,mode:int,site:String,priority:int) -> void:
	var position:=planar(p)
	var block:=cell(position)
	if not index.has(block):
		index[block]=[]
	var plans: Array=index[block]
	for i in plans.size():
		var a: Array=plans[i]
		var q: Vector3=a[0]
		if q.distance_squared_to(p)<19.0:
			if int(a[5])<priority:
				plans[i]=[p,d,key,mode,site,priority]
			return
	if plans.size()<10:
		plans.append([p,d,key,mode,site,priority])
	elif priority>int(plans[-1][5]):
		plans[-1]=[p,d,key,mode,site,priority]

func around(origin: Vector3,heading: Vector3) -> Array[Vector2i]:
	var result: Array[Vector2i]=[]
	var score := {}
	var p:=planar(origin)
	var look:=planar(heading).normalized()
	var center:=cell(p)
	for z in range(center.y-4,center.y+5):
		for x in range(center.x-4,center.x+5):
			var id:=Vector2i(x,z)
			if not index.has(id):
				continue
			var direction:=Vector2(id)*BLOCK+Vector2.ONE*BLOCK*.5-p
			var distance:=direction.length()
			if distance>EDGE:
				continue
			var forward:=direction.normalized().dot(look)
			score[id]=distance-9.0*maxf(0.0,forward)
			result.append(id)
	result.sort_custom(func(a: Vector2i,b: Vector2i)->bool:return float(score[a])<float(score[b]))
	return result

func plans(block: Vector2i, rt: WalkRoutes) -> Array:
	if checked.has(block):
		return checked[block]
	var result: Array=[]
	var ordered: Array=index[block].duplicate()
	ordered.sort_custom(func(a:Array,b:Array)->bool:return int(a[5])>int(b[5]))
	for rec: Array in ordered:
		var aim: Vector3=rec[0]
		var axis: Vector2=rec[1]
		var key: int=rec[2]
		var route:=crossing_from(rt,aim,axis,key in [22,23,24]) if int(rec[3])==4 else route_from(rt,aim,axis,int(rec[3]))
		if route.is_empty():
			continue
		var center:=route[route.size()/2]
		if result.any(func(row:Array)->bool: return center.distance_squared_to(row[2])<19.0):
			continue
		result.append([route,key,center,String(rec[4]),int(rec[3])])
		if result.size()>=4:
			break
	if checked.size()>=MAX_CACHE:
		checked.erase(checked.keys()[0])
	checked[block]=result
	return result

func corridor_open(rt: WalkRoutes,a: Vector3,b: Vector3) -> bool:
	# Several imported facades use one-sided collision triangles. A ray
	# leaving a wall can succeed while the return ray hits that same wall.
	# Every generated walking link is traversed in both directions.
	return rt.usable(a,b,true) and rt.usable(b,a,true)

func route_from(rt: WalkRoutes, aim: Vector3, axis: Vector2, mode: int) -> PackedVector3Array:
	var center:=rt.floor_at(planar(aim),aim.y)
	if not safe(rt,center):
		return PackedVector3Array()
	var best:=PackedVector3Array()
	var axes: Array[Vector2]=[axis,axis.rotated(.23),axis.rotated(-.23)]
	if mode==0:
		axes.append(axis.rotated(PI*.5))
	for direction in axes:
		var forward:=PackedVector3Array()
		var back:=PackedVector3Array()
		for sign_value in [-1.,1.]:
			var chain:=PackedVector3Array()
			var last:=center
			for i in 4:
				var pos:=planar(center)+direction*float(sign_value)*(i+1)*1.58
				var next_point:=rt.floor_at(pos,last.y)
				if not safe(rt,next_point) or rt.landscape.is_road_lane(planar(last.lerp(next_point,.5)),.27) or not corridor_open(rt,last,next_point):
					break
				chain.append(next_point)
				last=next_point
			if sign_value<0.:
				back=chain
			else:
				forward=chain
		back.reverse()
		back.append(center)
		back.append_array(forward)
		if back.size()>=7:
			return back
		if back.size()>best.size():
			best=back
	return best if best.size()>=4 else PackedVector3Array()

func crossing_from(rt: WalkRoutes, aim: Vector3, axis: Vector2, junction := false) -> PackedVector3Array:
	var center:=rt.floor_at(planar(aim),aim.y)
	if not center.is_finite() or not rt.landscape.is_road_lane(planar(center),.1):
		return PackedVector3Array()
	var sides: Array[PackedVector3Array]=[]
	for sign_value in [-1.,1.]:
		var points:=PackedVector3Array()
		var previous:=center
		var safe_steps:=0
		for i in 12:
			var p:=planar(center)+axis*float(sign_value)*(i+1)*1.12
			var foot:=rt.floor_at(p,previous.y)
			if not foot.is_finite() or not corridor_open(rt,previous,foot):
				break
			if not rt.landscape.is_road_lane(p,.45):
				safe_steps+=1
			points.append(foot)
			previous=foot
			if safe_steps>=2 or (junction and i>=5):
				break
		if safe_steps<2 and junction and points.size()>=4:
			# The stripe meets a side street in the Hood. Turn onto the
			# adjacent curb rather than continuing down the intersecting lane.
			for step_dir in [-1.,1.]:
				var landing:=PackedVector3Array()
				var last:=previous
				for j in 6:
					var v:=planar(previous)+axis.orthogonal()*float(step_dir)*(j+1)*.92
					var end:=rt.floor_at(v,last.y)
					if not end.is_finite() or not corridor_open(rt,last,end):
						break
					landing.append(end)
					last=end
					if not rt.landscape.is_road_lane(v,.42):
						safe_steps+=1
					if safe_steps>=2:
						points.append_array(landing)
						break
				if safe_steps>=2:
					break
				safe_steps=0
		if safe_steps<2:
			return PackedVector3Array()
		sides.append(points)
	var path:=sides[0]
	path.reverse()
	path.append(center)
	path.append_array(sides[1])
	return path

func safe(rt: WalkRoutes,p: Vector3) -> bool:
	if not p.is_finite() or rt.landscape.is_road_lane(planar(p),.29):
		return false
	var y:=p+Vector3.UP*.70
	return rt.cast(y-Vector3.RIGHT*.32,y+Vector3.RIGHT*.32,RID(),true).is_empty() and \
		rt.cast(y-Vector3.BACK*.32,y+Vector3.BACK*.32,RID(),true).is_empty()
