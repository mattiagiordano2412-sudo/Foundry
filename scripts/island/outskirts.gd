extends Node3D
## Static geography only. The island retains its hero, vehicle manager, sky and
## civilian clock, including while the player crosses the new county road.
const Layout := preload("res://scripts/island/outskirts_layout.gd")
const Town := preload("res://scripts/forest_town/town_geometry.gd")
const Roads := preload("res://assets/environment/hood/layout.gd")
const HoodWestSeam := preload("res://scripts/island/hood_west_seam.gd")
const FleetCatalog := preload("res://scripts/vehicles/fleet_catalog.gd")

var town: Town

func attach_to(island: Node3D, mobile: bool) -> void:
	name = "PineCreekAndHood"
	island.add_child(self)
	town=Town.new()
	town.name="CountyNeighborhoods"
	town.hood_open=true
	town.embedded_in_island=true
	town.map_detail=island.detail_dressing
	town.position=Layout.ORIGIN
	add_child(town)
	town.build(mobile)
	HoodWestSeam.attach(town.district,island,mobile)
	if is_instance_valid(town.map_detail):
		dress_hood_sidewalks()

	# Attach after the authored regional streets so older district references
	# keep their road indexes, but reserve the corridor before city generation.
	island.add_regional_road(island.smooth_route(Layout.COUNTY_ROAD,false),8.8)
	for side in [-1.,1.]:
		var shoulder:=PackedVector2Array()
		for q: Vector2 in Layout.COUNTY_ROAD:
			if q.y>335.:
				break
			shoulder.append(q+Vector2(7.4*side,0))
		island.add_walk(shoulder,1.65,Color("#a79d83"))
	for mark in town.map_features:
		if mark.kind not in ["roads","paths","paving"]:
			continue
		var copy: Dictionary=mark.duplicate()
		for key in ["outline","points"]:
			if copy.has(key):
				var translated := PackedVector2Array()
				for q: Vector2 in copy[key]:
					translated.append(q+Layout.OFFSET)
				copy[key]=translated
		island.map_features.append(copy)
		if copy.kind=="roads":
			island.index_regional_road(copy.points,float(copy.width)*.5)
			island.road_segments.append(copy.points)
	for lane in Roads.GEOMETRY.roads:
		var points:=PackedVector2Array()
		for pair in lane[1]:
			var p := town.district.to_global(Vector3(pair[0],0,-pair[1]))
			points.append(Vector2(p.x,p.z))
		island.map_features.append({"kind":"roads","points":points,"width":lane[0]})
		island.index_regional_road(points,float(lane[0])*.5)
		island.road_segments.append(points)
	for position in town.day_night_lamp_points:
		# Keep both regions under a single clock and light pool.
		island.day_night_lamp_points.append(island.to_local(town.to_global(position)))
	for site in [
		["PINE CREEK",Layout.PINE],["HOOD",Layout.HOOD],["PONTE DEL PINO",Layout.BRIDGE],
		["PIAZZETTA 17",Layout.PIAZZA],["LAGO DI PINE CREEK",Layout.LAKE],["PINE FUEL",Layout.FUEL],
	]:
		island.record(site[0],&"quartiere",Vector3(site[1].x,Layout.ORIGIN.y,site[1].y))
	county_signs(island)
	island.set_meta(&"outskirts_connected",true)

func dress_hood_sidewalks() -> void:
	# Measurements match the source Blender curb profiles and actual gaps.
	# Coordinates go through the district transform to preserve unified placement.
	var detail: Node3D=town.map_detail
	var hood:=8 # SurfaceDressing.Theme.HOOD
	for strip in [Vector2(8.2,34.3),Vector2(39.2,58.4),Vector2(62.2,68.3),Vector2(73.4,88.6),Vector2(93.8,103.7)]:
		for side in [-1,1]:
			var a: Vector3=town.district.to_global(Vector3(side*5.15,.135,-strip.x))
			var b: Vector3=town.district.to_global(Vector3(side*7.0,.135,-strip.x))
			var c: Vector3=town.district.to_global(Vector3(side*5.15,.135,-strip.y))
			var d: Vector3=town.district.to_global(Vector3(side*7.0,.135,-strip.y))
			detail.record_quad(a,b,c,d,1,hood)
	for spot in [Vector4(-13.1,80.3,5.85,8.52),Vector4(20.99,85.2,2.55,4.35)]:
		var a: Vector3=town.district.to_global(Vector3(spot.x-spot.z,.038,-spot.y+spot.w))
		var b: Vector3=town.district.to_global(Vector3(spot.x+spot.z,.038,-spot.y+spot.w))
		var c: Vector3=town.district.to_global(Vector3(spot.x-spot.z,.038,-spot.y-spot.w))
		var d: Vector3=town.district.to_global(Vector3(spot.x+spot.z,.038,-spot.y-spot.w))
		detail.record_quad(a,b,c,d,1,hood)

func parking() -> Array[Vector4]:
	var positions: Array[Vector4]=[]
	for index in FleetCatalog.ENTRIES.size():
		var p := FleetCatalog.world_position(index,town.district)
		if index<6 or index==14:
			p=town.to_global(p)
		positions.append(Vector4(p.x,p.y,p.z,FleetCatalog.ENTRIES[index][4]))
	return positions

func extra_parking() -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	# A marked spare bay at the fuel forecourt and a few properly spaced curb
	# slots in the Hood. Keep intersections and the market approach free.
	result.append({"lot":"Pine Creek · distributore","position":town.to_global(Vector3(17.25,.04,-10.20)),
		"yaw":-PI*.5,"models":[5,6,7],"width":2.35,"curb":false})
	for entry in [[3.52,13.3],[-3.52,14.4],[-3.52,33.1],[3.52,42.4],[-3.52,42.9],[3.52,57.4],
			[-3.52,65.6],[3.52,69.0],[-3.52,77.4],[3.52,82.2],[-3.52,86.5],[3.52,98.5]]:
		var forward:=town.district.global_basis.z
		var heading:=atan2(forward.x,forward.z)+(PI if float(entry[0])>0.0 else 0.0)
		var spot:=town.district.to_global(Vector3(float(entry[0]),.055,-float(entry[1])))
		result.append({"lot":"Hood · sosta a bordo strada","position":spot,"yaw":heading,
			"models":[2,5,6,7,8,9,10,11,13],"width":2.60,"curb":true})
	return result

func county_signs(island: Node3D) -> void:
	var markers := [
		[Vector2(176.7,257),PI,"METROPOLI","RACCORDO  /  VALLE"],
		[Vector2(163.3,325),0.0,"PINE CREEK  /  HOOD","PROSEGUI PER LA STRADA DEL PINO"],
	]
	for row in markers:
		var q: Vector2=row[0]
		var y: float=island.ground(q)
		var base := Vector3(q.x,y,q.y)
		var yaw: float=row[1]
		var transform := Basis(Vector3.UP,yaw)
		for x in [-1.4,1.4]:
			island.box(base+transform*Vector3(x,1.60,0),Vector3(.16,3.21,.16),Color("#354a4e"),false,yaw)
		island.box(base+Vector3.UP*2.88,Vector3(3.82,.76,.16),Color("#315e57"),false,yaw)
		island.box(base+Vector3.UP*3.23,Vector3(3.87,.071,.19),Color("#c8c0a3"),false,yaw)
		island.lettering(row[2],base+transform*Vector3(0,3.02,.105),.43,Color("#f3edc8"),yaw)
		island.lettering(row[3],base+transform*Vector3(0,2.72,.105),.166,Color("#f3edc8"),yaw)
		island.day_night_lamp_points.append(base+transform*Vector3(0,3.27,.20))
	island.flush()
