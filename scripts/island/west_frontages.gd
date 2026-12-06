extends "res://scripts/island/west_region.gd"

const MARKET_COURT := Vector2(-1190,-261)
const HILL_OVERLOOK := Vector2(-1285,495)
const QUAY_COURT := Vector2(-1603,-900)
const MARKET_BRICK := Color("#a77460")
const TERRACE_STONE := Color("#9c907a")
const SEAFRONT_COPING := Color("#d0c0a3")
const QUAY_MARINE := Color("#45636c")

func layout_district_streets() -> void:
	super.layout_district_streets()
	# Keep these lots out of automatic frontage and support-block allocation.
	reserved_lots.append(Rect2(-1215,-276,43,32))
	reserved_lots.append(Rect2(-1308,484,49,42))
	reserved_lots.append(Rect2(-1610,-912,23,19))

func complete_blocks() -> void:
	await super.complete_blocks()
	market_court()
	hill_overlook()
	public_quay()
	west_street_edges()
	complete_west_blocks()
	flush()
	register_west_stops()

func market_court() -> void:
	var forecourt := PackedVector2Array([Vector2(-1218,-271),Vector2(-1209,-270),Vector2(-1207,-263),
		Vector2(-1176,-265),Vector2(-1174,-250),Vector2(-1208,-246),Vector2(-1217,-250)])
	west_paved(forecourt,.158,Color("#a99b8c"))
	var east_row := [
		[Vector2(-1205.3,-276.4),Vector2(10.3,8.0),4,-.14,10],
		[Vector2(-1192,-267.0),Vector2(14,9.5),6,-.12,19],
		[Vector2(-1178,-267.0),Vector2(12,10),3,.14,27],
	]
	for parcel in east_row:
		var base := at(parcel[0])
		street_building(base,parcel[1],parcel[2],parcel[3],District.MARKET,parcel[4],2)
		var entry: Vector2 = parcel[0] + Vector2(0,parcel[1].y*.5+1.6)
		ground_patch(oriented_lot(entry,Vector2(parcel[1].x-.4,3.8),parcel[3]),.170,SEAFRONT_COPING)
		var building: Vector2 = parcel[1]
		var threshold := at(entry)
		flower_box(threshold+Vector3(building.x*.37,0,.32),Vector2(1.33,.72),parcel[3])
	var arcade := at(Vector2(-1193,-253))
	open_shelter(arcade,Vector2(20.8,4.35),-.10,MARKET_BRICK,"GALLERIA DEL MERCATO",3.17)
	for i in 4:
		var p := at(Vector2(-1202.5+i*5.7,-250.95))
		bench(p,PI)
		if i%2==0:
			flower_box(p+Vector3(1.68,0,.72),Vector2(1.36,1.15),0)
	broadleaf(at(Vector2(-1177,-250)),1.18)
	broadleaf(at(Vector2(-1207,-248.7)),1.10)
	lamp(at(Vector2(-1215,-251)),PI*.5)
	lamp(at(Vector2(-1184,-265.2)),0)
	market_paving_bands()
	var threshold := PackedVector2Array([Vector2(-1226.0,-269.5),Vector2(-1217.4,-269.7),
		Vector2(-1215.0,-251.0),Vector2(-1221.2,-250.5)])
	west_paved(threshold,.156,Color("#8d8982"))
	var walkway := PackedVector2Array([Vector2(-1223,-265),Vector2(-1215,-263),Vector2(-1208,-258)])
	add_walk(walkway,3.8,Color("#9a8b7b"))
	square_panels(Rect2(-1216,-259.5,36,9),Vector2(2.4,1.8),.166)
	for i in 4:
		var feature := Vector2(-1220+i*2.9,-253.4+i*.52)
		var base := at(feature)
		if i%2==0:
			flower_box(base,Vector2(1.7,.9),-.16)
		else:
			box(base+Vector3.UP*.43,Vector3(.36,.86,.37),QUAY_MARINE)
	record("Isolato commerciale della Galleria",&"edificio",at(MARKET_COURT))
	record("Galleria attraversabile e vetrine sul cortile",&"struttura",arcade)

func market_paving_bands() -> void:
	for i in 11:
		ground_patch(oriented_lot(Vector2(-1212.2+i*3.1,-258.8-i*.11),Vector2(.065,5.9),-.11),
			.173,Color("#857c71"))
	for i in 7:
		var p := Vector2(-1223.9-i*.76,-251.9-i*.46)
		ground_patch(oriented_lot(p,Vector2(.42,2),1.01),.175,WHITE)

func hill_overlook() -> void:
	var tiers := [
		[Vector2(-1295,493),Vector2(10.6,9.3),-.10,6],
		[Vector2(-1286,507),Vector2(13.2,11.9),.29,11],
		[Vector2(-1270,516),Vector2(11.1,10.4),.51,13],
	]
	for site in tiers:
		var center: Vector2 = site[0]
		var dims: Vector2 = site[1]
		var yaw: float = site[2]
		var building := at(center)
		var frame := Basis(Vector3.UP,yaw)
		# Each plinth takes its level from a different contour. The facade and
		# side retaining walls extend down to the local terrain surface.
		hill_terrace(building,dims,yaw)
		terrace_house(building,dims,yaw,site[3])
		terrace_side(building,dims,yaw,site[3])
		var garden := building+frame*Vector3(0,0,-dims.y*.5-2.0)
		shrub(at(planar(garden+frame.x*2.7)),1.04)
		shrub(at(planar(garden-frame.x*2.6)),.77)

	var rim := PackedVector2Array([Vector2(-1292,492),Vector2(-1289,488),Vector2(-1281,489),
		Vector2(-1275,494),Vector2(-1278,500),Vector2(-1289,500)])
	west_paved(rim,.169,Color("#bdac92"))
	var spine := PackedVector2Array([Vector2(-1288,483),Vector2(-1288,488),Vector2(-1285,493),
		Vector2(-1281,497),Vector2(-1277,501)])
	bind_walk(spine,2.1,Color("#b8aa96"))
	coping_rail(at(Vector2(-1281,489)),at(Vector2(-1275,494)),TERRACE_STONE)
	coping_rail(at(Vector2(-1275,494)),at(Vector2(-1278,500)),TERRACE_STONE)
	bench(at(Vector2(-1281,491.2)),.73)
	signboard(at(Vector2(-1283,490)),"BELVEDERE",1.20)
	for point in [Vector2(-1293,491),Vector2(-1279,487),Vector2(-1276,500),Vector2(-1291,502)]:
		var p := at(point)
		crag(p+Vector3.UP*.15,Vector3(1.1,.58,.88),TERRACE_STONE,.38)
		grass_patch(p+Vector3(.32,.08,.23),.7,1.40)
	hillside_garden()
	record("Belvedere delle terrazze e passaggio residenziale",&"struttura",at(HILL_OVERLOOK))

func terrace_side(base: Vector3,dims: Vector2,yaw: float,style: int) -> void:
	var turn := yaw+PI*.5
	var frame := Basis(Vector3.UP,yaw)
	var wall := Transform3D(Basis(Vector3.UP,turn),base+frame.x*dims.x*.5)
	var trim := [Color("#8d745e"),Color("#7d9185"),Color("#b08c68")][style%3] as Color
	architect_window(wall,Vector3(dims.y*.24,1.77,.018),1.52,1.24,trim)
	architect_window(wall,Vector3(-dims.y*.26,1.78,.018),1.34,1.07,trim)
	box(wall*Vector3(dims.y*.24,2.52,.245),Vector3(1.92,.17,.48),trim.darkened(.21),false,turn)
	box(wall*Vector3(-dims.y*.26,1.18,.15),Vector3(1.66,.15,.3),SEAFRONT_COPING,false,turn)
	if style%3!=0:
		architect_window(wall,Vector3(0,3.8,.019),1.86,1.05,trim)
		terrace_guard(wall,Vector3(0,3.22,.24),2.65,0,trim)

func hill_terrace(base: Vector3,dims: Vector2,yaw: float) -> void:
	var frame := Basis(Vector3.UP,yaw)
	var width := dims.x+2.6
	var front := dims.y*.5+1.45
	var patio := base+frame*Vector3(0,-.045,dims.y*.5+.36)
	box(patio,Vector3(width,.25,2.44),SEAFRONT_COPING,true,yaw)
	for side in [-1,1]:
		var start := base+frame*Vector3(width*.5*side,0,-dims.y*.5)
		var finish := base+frame*Vector3(width*.5*side,0,front)
		var bottom := minf(ground(planar(start)),ground(planar(finish)))-.26
		var height := maxf(.38,base.y-bottom+.24)
		box((start+finish)*.5+Vector3.UP*(.16-height*.5),Vector3(.40,height,dims.y+1.48),
			TERRACE_STONE,false,yaw)
	var door := base+frame*Vector3(0,.1,front)
	var approach := at(planar(door+frame.z*2.30))+Vector3.UP*.13
	residential_walk(door,approach,SEAFRONT_COPING)

func public_quay() -> void:
	var apron := PackedVector2Array([Vector2(-1608,-899),Vector2(-1601,-911),Vector2(-1592,-911),
		Vector2(-1588,-899),Vector2(-1596,-892),Vector2(-1606,-892)])
	west_paved(apron,.164,Color("#a99f8c"))
	var concourse := PackedVector2Array([Vector2(-1608,-867),Vector2(-1607,-882),Vector2(-1607,-890),
		Vector2(-1604,-896),Vector2(-1600,-900),Vector2(-1596,-903)])
	bind_walk(concourse,2.65,WHARF_PAVING)
	var canopy := at(Vector2(-1598,-904.5))
	open_shelter(canopy,Vector2(10.8,4.0),.12,QUAY_MARINE,"MOLO OVEST  /  ACCESSO PUBBLICO",3.02)
	bench(at(Vector2(-1599,-905.9)),.12)
	bench(at(Vector2(-1595.6,-905.8)),.12)
	lamp(at(Vector2(-1592.6,-903.1)),0)
	for i in 7:
		var point := Vector2(-1607.1+i*2.05,-907.1-i*.27)
		var p := at(point)
		if not is_road_lane(point,.67):
			bollard(p)
			ground_patch(oriented_lot(point+Vector2(0,-.26),Vector2(1.35,.17),-.12),.171,Color("#e4c078"))
	signboard(at(Vector2(-1628,-903.6)),"01 / MERCI",.71)
	signboard(at(Vector2(-1607,-889.1)),"PEDONI",.29)
	square_panels(Rect2(-1604,-903,12,8),Vector2(1.65,1.38),.167)
	quay_workfront()
	record("Atrio pubblico e corsie operative del Molo Ovest",&"struttura",canopy)

func west_paved(outline: PackedVector2Array,lift: float,color: Color) -> void:
	var triangles := Geometry2D.triangulate_polygon(outline)
	for vertex in range(0,triangles.size(),3):
		var a := outline[triangles[vertex]]
		var b := outline[triangles[vertex+1]]
		var c := outline[triangles[vertex+2]]
		# Subdivide across terrain cells so a court follows its grade instead
		# of cutting through a convex shoulder or floating at the low edge.
		var step_count := maxi(1,ceili(maxf(a.distance_to(b),maxf(b.distance_to(c),c.distance_to(a)))/2.1))
		for row in step_count:
			for col in step_count-row:
				var p := a+(b-a)*float(row)/step_count+(c-a)*float(col)/step_count
				var next_b := p+(b-a)/step_count
				var next_c := p+(c-a)/step_count
				ground_patch(PackedVector2Array([p,next_b,next_c]),lift,color)
				if row+col<step_count-1:
					ground_patch(PackedVector2Array([next_b,next_b+next_c-p,next_c]),lift,color)

func square_panels(bounds: Rect2,spacing: Vector2,lift: float) -> void:
	var cols := floori(bounds.size.x/spacing.x)
	var rows := floori(bounds.size.y/spacing.y)
	for row in rows:
		for col in cols:
			var cell := bounds.position+spacing*Vector2(col+.5,row+.5)
			var tint := [Color("#ac9c87"),Color("#aca08f"),Color("#b1a393"),Color("#a99c8c")][(row*5+col*13)%4] as Color
			ground_patch(oriented_lot(cell,spacing-Vector2.ONE*.042,0),lift,tint)

func hillside_garden() -> void:
	# Two planted retaining terraces follow the actual terrain contour below
	# the upper homes. Keep the public walk and the drive clear at both ends.
	var rows := [
		[Vector2(-1335,463),Vector2(-1318,458)],
		[Vector2(-1332,470),Vector2(-1314,465)],
	]
	for i in rows.size():
		var a: Vector3 = at(rows[i][0])
		var b: Vector3 = at(rows[i][1])
		var axis := a.direction_to(b)
		var middle := a.lerp(b,.5)
		var right := planar(axis).orthogonal()
		var upstage := Vector3(right.x,0,right.y)
		for j in 5:
			var segment_start := a.lerp(b,float(j)/5)
			var segment_end := a.lerp(b,float(j+1)/5)
			var foot := at(planar(segment_start.lerp(segment_end,.5)))
			beam(segment_start+Vector3.UP*.33,segment_end+Vector3.UP*.33,.78,TERRACE_STONE.darkened(i*.07),.51)
			beam(segment_start+Vector3.UP*.72,segment_end+Vector3.UP*.72,.16,SEAFRONT_COPING,.62)
			var bed := at(planar(foot+upstage*1.04))
			shrub(bed,.82+float(j%3)*.17)
			grass_patch(bed+axis*.67,.85,.66+i)
		var step := at(planar(middle-upstage*1.1))
		var prior := at(planar(step-axis*3.1))
		residential_walk(prior+Vector3.UP*.11,step+Vector3.UP*.11,TERRACE_STONE)
	add_walk(smooth_route([Vector2(-1344,456),Vector2(-1338,460),Vector2(-1332,462),Vector2(-1322,457),
		Vector2(-1315,457)],false),1.85,Color("#a99177"))
	broadleaf(at(Vector2(-1336,467)),.82)
	bench(at(Vector2(-1336,460)),1.0)

func quay_workfront() -> void:
	# Detail the exposed end of the goods warehouse facing the public apron.
	# Its door and load markings stay off the established transfer ramp.
	var end_wall := -1618.92
	for i in 3:
		var p := at(Vector2(end_wall,-895.0+i*3.15))
		var sill := p+Vector3.UP*3.28
		box(sill,Vector3(.11,.96,2.14),QUAY_MARINE)
		box(sill+Vector3.RIGHT*.075,Vector3(.045,.72,1.88),METRO_GLASS.darkened(.24))
		for z in [-.48,.48]:
			box(sill+Vector3(.108,0,z),Vector3(.045,.78,.08),SEAFRONT_COPING)
		box(sill+Vector3(.19,-.50,0),Vector3(.33,.10,2.29),SEAFRONT_COPING)
	var threshold := at(Vector2(end_wall,-890.5))
	box(threshold+Vector3.UP*1.14,Vector3(.18,2.28,1.33),QUAY_MARINE)
	box(threshold+Vector3(.105,1.29,.21),Vector3(.05,.70,.41),METRO_GLASS)
	box(threshold+Vector3(.151,.88,-.43),Vector3(.055,.105,.23),SEAFRONT_COPING)
	var passage := PackedVector2Array([Vector2(-1618.8,-891.9),Vector2(-1615.1,-893.8),
		Vector2(-1612.5,-890.1),Vector2(-1617.9,-887.8)])
	west_paved(passage,.154,Color("#8b8b83"))
	for i in 6:
		var point := Vector2(-1617.8+i*.77,-889.1-i*.41)
		ground_patch(oriented_lot(point,Vector2(.44,1.01),.65),.176,Color("#d6aa59"))
	var deck_x := -1664.6
	for i in 7:
		var z := -930.8+3.45*i
		box(Vector3(deck_x,1.636,z),Vector3(.15,.024,2.24),Color("#d8ad65"))
	for point in [Vector3(-1663.8,1.57,-908.9),Vector3(-1663.9,1.57,-912.4)]:
		barrel(point,QUAY_MARINE)
		pallet(point+Vector3(0,0,-.8))

func west_street_edges() -> void:
	# Use the new street axes for lot orientation. Backfill close to an
	# actual entrance after inherited city lots have been reserved.
	var sequences := [
		[&"market_lane",8.2,District.MARKET,Vector2(10.3,9.0),2,3],
		[&"hill_link",8.7,District.HILLS,Vector2(10.6,10.3),3,9],
		[&"port_lane",8.4,District.SERVICE,Vector2(10.8,8.0),2,1],
	]
	for entry in sequences:
		var route: PackedVector2Array = west_alternatives[entry[0]]
		var dimensions: Vector2 = entry[3]
		var ward: int = entry[2]
		var placed := 0
		for i in range(5,route.size()-4,4):
			var heading := route[i-2].direction_to(route[i+2])
			for side in [-1,1]:
				var normal := heading.orthogonal()*float(side)
				var yaw := atan2(-normal.x,-normal.y)
				var center := route[i]+normal*(float(entry[1])*.5+dimensions.y*.5+8.65)
				if not city_lot(center,dimensions.x,dimensions.y,yaw):
					continue
				var base := at(center)
				var style: int = entry[5]+i*7+side
				if ward==District.HILLS:
					terrace_house(base,dimensions,yaw,style)
				elif ward==District.SERVICE:
					service_building(base,dimensions,yaw,style)
				else:
					street_building(base,dimensions,2+(style%4),yaw,ward,style,2)
				var frontage := route[i]+normal*(float(entry[1])*.5+2.6)
				frontage_apron(frontage,center,heading,dimensions.x*.73)
				placed += 1
			if placed>=entry[4]*3:
				break
		flush()

func complete_west_blocks() -> void:
	var city_rows := [WEST_STREETS[2],WEST_STREETS[5],WEST_STREETS[7],WEST_STREETS[10],
		WEST_STREETS[11],WEST_STREETS[12],WEST_STREETS[13],WEST_STREETS[15]]
	var hill_rows := [HILL_STREETS[0],HILL_STREETS[1],HILL_STREETS[2],HILL_STREETS[3],HILL_STREETS[4]]
	var wharf_rows := [
		[District.SERVICE,9.4,[Vector2(-1581,-927),Vector2(-1550,-961),Vector2(-1488,-1000)]],
		[District.SERVICE,10.5,[Vector2(-1584,-847),Vector2(-1535,-806),Vector2(-1502,-779)]],
	]
	var city_count := build_west_parcels(city_rows,38)
	var hill_count := build_west_parcels(hill_rows,24)
	var port_count := build_west_parcels(wharf_rows,12)
	print("Western frontage parcels: Downtown %d, hills %d, harbor %d" % [city_count,hill_count,port_count])

func build_west_parcels(rows: Array,limit: int) -> int:
	var count := 0
	for r in rows.size():
		var entry: Array = rows[r]
		var ward: int = entry[0]
		var width: float = entry[1]
		var route := smooth_route(entry[2],false)
		var offset := 0.0
		var station := 14.0
		for i in range(3,route.size()-3):
			offset += route[i-1].distance_to(route[i])
			if offset<station:
				continue
			station += 19.0 if ward==District.HILLS else 23.0
			var turn := route[i-2].direction_to(route[i+2])
			for flank in [-1,1]:
				var outward := turn.orthogonal()*float(flank)
				var yaw := atan2(-outward.x,-outward.y)
				var style := 47+i*3+r*5+int(flank)
				var breadth := 10.4+float(style%6)*1.12
				var depth := 9.0+float(style%4)*1.36
				var lot := Vector2(breadth,depth)
				var shoulder_distance := width*.5+9.4+depth*.5
				var p := route[i]+outward*shoulder_distance
				# Alternate deeper and shallower frontage lines, starting from
				# the real sidewalk. Leave larger open gardens on steep lots.
				if not city_lot(p,lot.x,lot.y,yaw):
					p += outward*8.9
					if not city_lot(p,lot.x,lot.y,yaw):
						continue
				var base := at(p)
				if ward==District.HILLS:
					hill_terrace(base,lot,yaw)
					terrace_house(base,lot,yaw,style)
				elif ward==District.SERVICE:
					service_building(base,lot,yaw,style)
				else:
					var height := 3+style%4+int(ward==District.FINANCIAL)
					street_building(base,lot,height,yaw,ward,style,2)
				var sidewalk := route[i]+outward*(width*.5+3.1)
				frontage_apron(sidewalk,p,turn,lot.x*.77)
				count += 1
				if count==limit:
					flush()
					return count
		flush()
	return count

func open_shelter(base: Vector3,dimensions: Vector2,yaw: float,paint: Color,title: String,height: float) -> void:
	var t := Transform3D(Basis(Vector3.UP,yaw),base)
	var count := 4 if dimensions.x>15.0 else 3
	for i in count:
		var x := lerpf(-dimensions.x*.47,dimensions.x*.47,float(i)/(count-1))
		for z in [-dimensions.y*.45,dimensions.y*.45]:
			var foot := at(planar(t*Vector3(x,0,z)))
			box(foot+Vector3.UP*height*.46,Vector3(.19,height,.19),paint,true,yaw)
			box(foot+Vector3.UP*.16,Vector3(.34,.32,.34),SEAFRONT_COPING,false,yaw)
	box(t*Vector3(0,height,0),Vector3(dimensions.x,.28,dimensions.y),paint,false,yaw)
	box(t*Vector3(0,height-.15,dimensions.y*.5-.02),Vector3(dimensions.x,.38,.16),paint.darkened(.18),false,yaw)
	lettering(title,t*Vector3(0,height-.14,dimensions.y*.5+.08),.24,METRO_LIGHT,yaw)
	for i in count-1:
		var x := lerpf(-dimensions.x*.32,dimensions.x*.32,float(i)/maxi(1,count-2))
		box(t*Vector3(x,height-.2,0),Vector3(1.56,.075,.19),Color("#f0d7a0"),false,yaw)

func coping_rail(from: Vector3,to: Vector3,paint: Color) -> void:
	var start := from+Vector3.UP*.42
	var finish := to+Vector3.UP*.42
	beam(start,finish,.83,paint,.29)
	beam(start+Vector3.UP*.52,finish+Vector3.UP*.52,.085,QUAY_MARINE,.14)
	for i in 5:
		var post := from.lerp(to,float(i)*.25)
		box(post+Vector3.UP*.55,Vector3(.102,1.1,.102),QUAY_MARINE,true)

func register_west_stops() -> void:
	var stop_node := Node3D.new()
	stop_node.name = "West_District_Atelier"
	stop_node.set_meta(&"atelier_people",[
		west_stop("Galleria del Mercato",1,[Vector2(-1215,-256.7),Vector2(-1178,-257)],[4,5,6,2],6),
		west_stop("Belvedere delle Terrazze",6,[Vector2(-1288,488),Vector2(-1280,497.5)],[17,13,10,3],4),
		west_stop("Atrio del Molo Ovest",10,[Vector2(-1604,-897),Vector2(-1594,-899)],[15,14,8,13],4),
	])
	add_child(stop_node)

func west_stop(title: String,ward: int,points: Array[Vector2],roles: Array[int],capacity: int) -> Dictionary:
	return {"name":title,"ward":ward,"route":PackedVector2Array(points),
		"width":1.15,"periods":[0,1,2],"roles":roles,"capacity":capacity}
