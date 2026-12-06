extends "res://scripts/island/metro_places.gd"
const AuditTreeClearance := preload("res://scripts/island/audit_tree_clearance.gd")
var tree_review:RefCounted
func begin_tree_review()->void:
	tree_review=AuditTreeClearance.new()

func finish_tree_review()->void:
	if not is_instance_valid(tree_review):return
	var result:Array=tree_review.finalize(self)
	tree_review=null
	for row in result:
		match int(row[3]):
			0: super.pine(row[1],row[2],row[4],row[5])
			1: super.palm(row[1],row[2])
			2: super.broadleaf(row[1],row[2])
	set_meta("map_audit_tree_resolved",result)
	flush()


const NightProps := preload("res://scripts/island/night_props.gd")
var connector_sites: Array[Dictionary] = []
var connector_prop_count := 0
var preexisting_greenery := PackedVector3Array()
var collect_greenery := true

const CITY_SURFACE := [
	[Vector2(-1376,-571),Vector2(184,115),-.28,.51],
	[Vector2(-1571,-422),Vector2(137,208),-.29,.85],
	[Vector2(-1502,-213),Vector2(124,144),.53,.81],
	[Vector2(-1130,-481),Vector2(291,155),.22,.96],
	[Vector2(-1159,-272),Vector2(270,144),.37,.94],
	[Vector2(-1125,-105),Vector2(329,125),.27,.92],
	[Vector2(-814,-295),Vector2(199,195),.42,.84],
	[Vector2(-758,-509),Vector2(166,112),-.41,.76],
	[Vector2(-1190,130),Vector2(190,79),.25,.68],
	[Vector2(-1232,51),Vector2(194,124),.32,.82],
	[Vector2(-480,548),Vector2(145,134),-.20,.90],
	[Vector2(102,611),Vector2(119,134),.05,.93],
	[Vector2(329,622),Vector2(177,138),.30,.90],
	[Vector2(1011,859),Vector2(139,134),.35,.67],
	[Vector2(1164,606),Vector2(170,157),.29,.88],
	[Vector2(1270,810),Vector2(248,168),.35,.95],
	[Vector2(1489,862),Vector2(115,188),.27,.90],
	[Vector2(1230,1019),Vector2(191,101),.50,.90],
	[Vector2(-1540,-890),Vector2(175,101),.51,.91],
]
const POCKET_GREEN := [
	[Vector2(-710,-220),Vector2(41,32)],
	[Vector2(-1208,-347),Vector2(35,25)],
	[Vector2(-1223,91),Vector2(61,23)],
	[Vector2(-1095,-257),Vector2(22,28)],
	[Vector2(-700,612),Vector2(30,26)],
	[Vector2(326,123),Vector2(36,30)],
	[Vector2(660,940),Vector2(38,28)],
	[Vector2(970,939),Vector2(25,33)],
	[Vector2(1000,566),Vector2(36,29)],
	[Vector2(1343,860),Vector2(18,31)],
]
const SERVICE_LOTS := [
	[Vector2(-1481,-384),Vector2(31,20),.33,District.MARKET],
	[Vector2(-1356,-578),Vector2(32,23),.24,District.FINANCIAL],
	[Vector2(-1163,-561),Vector2(30,19),.54,District.FINANCIAL],
	[Vector2(-1244,-256),Vector2(24,18),.22,District.CIVIC],
	[Vector2(-1350,-151),Vector2(32,19),.31,District.RAIL],
	[Vector2(-1127,-101),Vector2(31,21),-.48,District.RAIL],
	[Vector2(-1026,-281),Vector2(31,19),.63,District.CIVIC],
	[Vector2(-876,-303),Vector2(37,21),-.39,District.MARKET],
	[Vector2(-829,-469),Vector2(27,15),.17,District.CANAL],
	[Vector2(-634,-569),Vector2(37,23),-.47,District.CANAL],
	[Vector2(-982,167),Vector2(36,23),.42,District.HILLS],
	[Vector2(-1210,590),Vector2(26,16),-.31,District.HILLS],
	[Vector2(-531,607),Vector2(32,20),-.53,District.SERVICE],
	[Vector2(-294,476),Vector2(29,20),.45,District.SERVICE],
	[Vector2(375,654),Vector2(30,21),-.22,District.CANAL],
	[Vector2(373,822),Vector2(35,25),.39,District.CANAL],
	[Vector2(564,456),Vector2(28,20),.45,District.CANAL],
	[Vector2(872,288),Vector2(36,22),.33,District.LIDO],
	[Vector2(1148,490),Vector2(32,20),.40,District.OCEAN],
	[Vector2(1282,602),Vector2(36,24),.32,District.OCEAN],
	[Vector2(1146,756),Vector2(27,20),.42,District.MARINA],
	[Vector2(1202,875),Vector2(30,20),.38,District.MARINA],
	[Vector2(1384,841),Vector2(37,20),1.25,District.OCEAN],
	[Vector2(1299,926),Vector2(31,21),.55,District.MARINA],
]
const COACH_COLORS := [
	Color("#9ca5a5"),Color("#4c7085"),Color("#a06754"),Color("#cec4aa"),
	Color("#60616c"),Color("#9a9364"),Color("#587d74")
]
const NEIGHBORHOOD_PLACES := [
	[Vector2(-1640,-527),Vector2(36,30),-.28,0],
	[Vector2(-1447,-278),Vector2(36,27),.53,1],
	[Vector2(-1004,-73),Vector2(39,26),-.30,2],
	[Vector2(-675,-368),Vector2(38,25),.57,3],
	[Vector2(-927,329),Vector2(34,24),.32,2],
	[Vector2(-1125,476),Vector2(29,22),.48,3],
	[Vector2(-741,787),Vector2(39,28),-.33,1],
	[Vector2(-546,783),Vector2(36,24),.30,1],
	[Vector2(302,442),Vector2(41,32),.43,0],
	[Vector2(301,943),Vector2(47,24),.16,2],
	[Vector2(785,396),Vector2(39,25),.48,3],
	[Vector2(871,475),Vector2(38,29),.43,0],
	[Vector2(963,987),Vector2(39,29),.34,2],
	[Vector2(1508,871),Vector2(40,24),.45,3],
	[Vector2(1087,1162),Vector2(32,23),.28,1],
]
const TRANSIT_CROSSINGS := [
	[Vector2(-1260,-371),Vector2(-1.0,.07),14.0],
	[Vector2(-1144,-375),Vector2(.99,-.04),13.3],
	[Vector2(-1079,-375),Vector2(1.0,.04),13.1],
	[Vector2(-1456,-66),Vector2(1.0,.28),8.8],
	[Vector2(-1362,-319),Vector2(-1.0,.29),9.2],
	[Vector2(-1223,-294),Vector2(1.0,.15),9.8],
	[Vector2(-1084,-44),Vector2(1.0,-.08),10.0],
	[Vector2(1201,807),Vector2(1.0,-.05),12.2],
	[Vector2(1268,800),Vector2(1.0,-.17),11.9],
	[Vector2(1447,801),Vector2(.99,.16),10.2],
	[Vector2(1050,869),Vector2(.92,.44),9.0],
	[Vector2(1362,1030),Vector2(.95,-.31),10.9],
	[Vector2(-1256,636),Vector2(1.0,-.20),8.0],
	[Vector2(731,172),Vector2(.95,.29),9.1],
	[Vector2(769,688),Vector2(.47,.88),8.8],
]
const ROUTE_SERVICES := [
	[0,Vector2(-485,-688),1,0],
	[0,Vector2(-332,-772),-1,1],
	[0,Vector2(314,-782),-1,2],
	[1,Vector2(-1248,531),-1,0],
	[4,Vector2(483,467),-1,1],
	[5,Vector2(957,-327),1,2],
	[6,Vector2(1100,1144),1,0],
]

func terrain_color(p: Vector2,height: float,incline: float) -> Color:
	var region_color := super.terrain_color(p,height,incline)
	if height<.45 or height>25.0 or incline>.28:
		return region_color
	var coverage := 0.0
	for entry in CITY_SURFACE:
		var center: Vector2 = entry[0]
		var offset := p-center
		if absf(offset.x)>350.0 or absf(offset.y)>250.0:
			continue
		var radius: Vector2 = entry[1]
		var distance := (offset.rotated(entry[2])/radius).length_squared()
		if distance<1.0:
			var weight: float = entry[3]
			coverage = maxf(coverage,(1.0-smoothstep(.57,1.0,distance))*weight)
	if coverage<.01:
		return region_color
	for entry in POCKET_GREEN:
		var distance: float = ((p-entry[0])/entry[1]).length_squared()
		if distance<1.0:
			coverage *= smoothstep(.44,1.0,distance)
	var grain := contours.get_noise_2dv(p*.73)
	var wear := contours.get_noise_2dv(p*.16)
	var substrate := Color("#777d7e").lerp(Color("#b0a599"),.42+wear*.34+grain*.19)
	return region_color.lerp(substrate,coverage)

func complete_blocks() -> void:
	block_rng.seed = 856113
	for area in reserved_lots:
		index_parcel(area)
	for i in SERVICE_LOTS.size():
		var entry: Array = SERVICE_LOTS[i]
		var dims: Vector2 = entry[1]
		var yaw: float = entry[2]
		var center: Vector2 = entry[0]
		if reserve_back_lot(center,dims,yaw,1.25):
			car_park(center,dims,yaw,i,entry[3])
	for i in NEIGHBORHOOD_PLACES.size():
		var entry: Array = NEIGHBORHOOD_PLACES[i]
		place_neighborhood_court(entry[0],entry[1],entry[2],entry[3],i)
	for service in ROUTE_SERVICES:
		roadside_service(road_segments[service[0]],service[1],service[2],service[3])
	await super.complete_blocks()
	build_connector_sites()
	connecting_fronts()
	urban_crossings()

func urban_crossings() -> void:
	for index in TRANSIT_CROSSINGS.size():
		var entry: Array = TRANSIT_CROSSINGS[index]
		var point: Vector2 = entry[0]
		var heading: Vector2 = entry[1].normalized()
		var width: float = entry[2]
		if away_from_road(point,4.0):
			continue
		var lateral := heading.orthogonal()
		var yaw := atan2(heading.x,heading.y)
		var stripes := floori(width/1.1)
		for i in stripes:
			var q := point+lateral*(i-(stripes-1)*.5)*.98
			box(at(q)+Vector3.UP*.15,Vector3(.51,.022,2.1),METRO_LIGHT,false,yaw)
		for side in [-1,1]:
			var q: Vector2 = point+heading*4.2*side
			box(at(q)+Vector3.UP*.15,Vector3(width*.90,.025,.27),METRO_LIGHT,false,yaw)
			var curb: Vector2 = point+lateral*side*(width*.5+2.55)
			if not away_from_road(curb,width*.5+1.6) or point_reserved(curb,.56):
				continue
			var pos := at(curb)+Vector3.UP*.14
			ground_patch(oriented_lot(curb,Vector2(1.42,2.55),yaw),.162,Color("#caae70"))
			if index%3==0:
				crossing_signal(pos,yaw+side*PI*.5)
			else:
				bollard(pos+Vector3(heading.x*1.52,0,heading.y*1.52))

func crossing_signal(p: Vector3,yaw: float) -> void:
	var t := Transform3D(Basis(Vector3.UP,yaw),p)
	column(p+Vector3.UP*1.91,.094,.084,3.8,METRO_DEEP,8)
	box(t*Vector3(0,3.55,.14),Vector3(.28,.92,.28),METRO_DEEP,false,yaw)
	for i in 3:
		var signal_color: Color = [Color("#508256"),Color("#a29458"),Color("#c55e51")][i]
		var q := t*Vector3(0,3.26+i*.29,.295)
		column(q,.086,.090,.042,signal_color,10,t.basis*Basis(Vector3.RIGHT,PI*.5))
	box(t*Vector3(0,1.66,.092),Vector3(.115,.19,.09),METRO_DEEP,false,yaw)

func roadside_service(route: PackedVector2Array,marker: Vector2,side: int,style: int) -> void:
	var nearest := 1
	var distance := INF
	for i in range(1,route.size()-1):
		var error := route[i].distance_squared_to(marker)
		if error<distance:
			nearest = i
			distance = error
	for delta in [0,-5,5,-11,11,-18,18,-27,27,-36,36]:
		var i := clampi(nearest+delta,1,route.size()-2)
		var forward := route[i-1].direction_to(route[i+1])
		var inward := forward.orthogonal()*side
		var yaw := atan2(-inward.x,-inward.y)
		var center := route[i]+inward*(29.0 if absi(delta)<11 else 34.0)
		var dims := Vector2(26.0,28.0)
		var approach := route[i]+inward*7.0
		var entrance := center-inward*12.7
		var driveway_clear := true
		for p in [approach.lerp(entrance,.38),approach.lerp(entrance,.74)]:
			if intersects_parcel(Rect2(p-Vector2(2.9,2.9),Vector2(5.8,5.8))):
				driveway_clear = false
				break
		if not driveway_clear or not reserve_back_lot(center,dims,yaw,2.5):
			continue
		var base := at(center)
		var t := Transform3D(Basis(Vector3.UP,yaw),base)
		var edge := forward*3.0
		var driveway := PackedVector2Array([approach-edge,approach+edge,entrance+edge,entrance-edge])
		ground_patch(driveway,.129,Color("#64636a"))
		var asphalt:=oriented_lot(center,dims,yaw)
		ground_patch(asphalt,.139,Color("#67656a"))
		map_features.append({"kind":"paving","outline":asphalt})
		map_features.append({"kind":"paving","outline":driveway})
		var room := at(planar(t*Vector3(0,0,-6.8)))
		var ward := [District.MARKET,District.LIDO,District.SERVICE][style] as int
		open_store(room,yaw,ward,[6,9,10][style],11.5,8.4)
		for x in [-10.2,10.2]:
			var q := at(planar(t*Vector3(x,0,1.1)))+Vector3.UP*.15
			lamp(q,yaw)
			bench(q-t.basis.z*2.35,yaw)
			flower_box(q+t.basis.z*4.1,Vector2(1.75,3.8),yaw)
		for j in 3:
			var slot := t*Vector3(-10.2,0,3.6+j*2.9)
			slot.y = ground(planar(slot))+.16
			box(slot,Vector3(4.10,.018,.09),METRO_LIGHT,false,yaw)
		for slot in 2:
			var park := t*Vector3(-10.2,0,5.05+slot*2.9)
			park.y=ground(planar(park))+.14
			register_parking(["Arteria · mercato","Arteria · lido","Arteria · servizi"][style],park,
				yaw+PI*.5,[0,1,3,4,5,6,7,10,12,13],2.90)
		if style==1:
			var cover := t*Vector3(7.5,3.5,7.40)
			box(cover,Vector3(7.1,.38,7.25),Color("#c7755a"),false,yaw)
			for x in [-2.7,2.7]:
				var post := at(planar(cover+t.basis.x*x))
				box(post+Vector3.UP*1.72,Vector3(.33,3.44,.35),METRO_LIGHT,true,yaw)
				box(post+Vector3.UP*.64+t.basis.z*.66,Vector3(.54,1.30,.49),METRO_DEEP,true,yaw)
		else:
			var terrace := at(planar(t*Vector3(7.8,0,8.4)))+Vector3.UP*.15
			cafe_chairs(terrace,yaw,2,RETAIL_COLORS[style+2])
		record("Area di sosta sull'arteria con accesso, servizi e arredi",&"struttura",base)
		return

func place_neighborhood_court(origin: Vector2,dims: Vector2,yaw: float,kind: int,index: int) -> void:
	var center := origin
	if not reserve_back_lot(center,dims,yaw,1.6):
		var found := false
		for i in 8:
			center = origin+Vector2.from_angle(i*TAU/8.0+index*.17)*16.2
			if reserve_back_lot(center,dims,yaw,1.6):
				found = true
				break
		if not found:
			return
	var base := at(center)
	var t := Transform3D(Basis(Vector3.UP,yaw),base)
	var tint: Color = [Color("#8d826e"),Color("#ab8366"),Color("#b7ad9c"),Color("#a3a29b")][kind]
	ground_patch(oriented_lot(center,dims,yaw),.139,tint)
	var plants := PackedVector2Array()
	for q in [Vector2(-.46,.04),Vector2(-.16,-.16),Vector2(.33,-.075),Vector2(.47,.13),Vector2(.42,.34),Vector2(-.42,.34)]:
		plants.append(planar(t*Vector3(q.x*dims.x,0,q.y*dims.y)))
	ground_patch(plants,.155,Color("#687e43"))
	var rows: int = 3 if kind==3 else 4
	for i in rows:
		var edge := t*Vector3(lerpf(-.36,.36,float(i)/float(rows-1))*dims.x,0,dims.y*.25)
		edge.y = ground(planar(edge))+.152
		if kind in [0,2]:
			palm(edge,1.42+float(i%3)*.10)
		else:
			broadleaf(edge,1.43+float(i%3)*.09)
		if i%2==0:
			bench(edge-t.basis.z*1.98,yaw+PI)
		if i%3==0:
			lamp(edge+t.basis.z*2.51,yaw)
		var table := edge-t.basis.z*(dims.y*.51)
		table.y = ground(planar(table))+.14
		match kind:
			0:
				market_stall(table,yaw,District.MARKET,i+index%4)
			1:
				outdoor_table(table,yaw,RETAIL_COLORS[(index+i)%12])
				umbrella(table+Vector3.UP*.57,RETAIL_COLORS[(index+i)%12],1.22)
			2:
				if i%2==0:
					flower_box(table,Vector2(2.84,1.37),yaw)
				else:
					bicycle_racks(table,yaw)
			3:
				box(table+Vector3.UP*.15,Vector3(4.5,.20,1.12),METRO_LIGHT,false,yaw)
				box(table+Vector3.UP*1.33,Vector3(3.6,2.1,.20),COACH_COLORS[i],false,yaw)
				lettering(["COSTA","PACIFIC","UNHINGED"][i],table+t.basis.z*.13+Vector3.UP*1.55,.29,WHITE,yaw)
	record(["Mercato di rione","Caffè e giardino comune","Sosta ciclabile con aiuole","Corte con installazioni pubbliche"][kind],&"struttura",base)
	record("Percorsi di corte e arredo di quartiere",&"dettaglio",base)

func car_park(center: Vector2,dims: Vector2,yaw: float,id: int,district: int) -> void:
	var p := at(center)
	var t := Transform3D(Basis(Vector3.UP,yaw),p)
	var asphalt:=oriented_lot(center,dims,yaw)
	ground_patch(asphalt,.139,Color("#5f6065"))
	map_features.append({"kind":"paving","outline":asphalt})
	var front := -dims.y*.5
	var length := dims.y*.44
	var slot_width := 2.85
	var count := floori((dims.x-4.8)/slot_width)
	var grid_size := count*slot_width
	for i in count+1:
		var row := front+length*.5+1.1
		var line := t*Vector3(i*slot_width-grid_size*.5,0,row)
		line.y = ground(planar(line))+.16
		box(line,Vector3(.093,.025,length-.11),Color("#c8c0aa"),false,yaw)
	# Leave alternating spaces vacant for vehicle doors, turning and visual variety.
	var preferred: Array = [2,3,5,6,7,9,10,13,11,0,1,4,8,12]
	match district:
		District.HILLS: preferred=[0,1,2,3,4,5,6,13]
		District.OCEAN,District.MARINA,District.LIDO: preferred=[3,6,7,9,10,11,12,13]
		District.SERVICE,District.RAIL: preferred=[0,1,2,3,4,5,6,7,12,13]
		District.MARKET,District.CANAL: preferred=[2,4,5,6,7,8,9,11,12,13]
	for i in count:
		if (i+id)%4==3:
			continue
		var place:=t*Vector3((i+.5)*slot_width-grid_size*.5,0,front+length*.5+1.10)
		place.y=ground(planar(place))+.14
		register_parking("Sosta %02d · %s" % [id,["Centro","Mercato","Stazione","Lungomare"][id%4]],
			place,yaw+(PI if (i+id)%3==0 else 0.0),preferred,slot_width)
	for side in [-1,1]:
		var place := t*Vector3(side*(dims.x*.5-1.10),0,1.3)
		place.y = ground(planar(place))+.14
		lamp(place,yaw+side*PI*.5)
		var landscaping := place+t.basis.z*3.6
		landscaping.y = ground(planar(landscaping))+.14
		flower_box(landscaping,Vector2(1.65,4.35),yaw)
		if district in [District.OCEAN,District.MARINA]:
			palm(landscaping,.98)
		else:
			broadleaf(landscaping,.93)
	var poster := t*Vector3(-dims.x*.31,.55,dims.y*.5-.98)
	poster.y = ground(planar(poster))+.14
	signboard(poster,"P / "+["CENTRO","MERCATO","STAZIONE","LUNGOMARE"][id%4],yaw)
	record("Parcheggio asfaltato con stalli e accesso",&"struttura",p)

func connecting_fronts() -> void:
	for i in 9:
		var curve: PackedVector2Array = road_segments[i]
		for k in range(14,curve.size()-10,12):
			var heading := curve[k-2].direction_to(curve[k+2])
			var normal := heading.orthogonal()
			var scope := frontage_kind(curve[k])
			if scope==0:
				continue
			for side in [-1,1]:
				var p: Vector2 = curve[k]+normal*side*9.8
				if ground(p)<.88 or point_reserved(p,1.35) or not away_from_road(p,8.05):
					continue
				var turn := atan2(heading.x,heading.y)
				var place := at(p)+Vector3.UP*.13
				if k%3==2:
					lamp(place-Vector3.UP*.15,turn+side*PI*.5)
				var dims := Vector2(3.55,1.29)
				if k%5==1:
					var abutment := place+Vector3(normal.x*side*1.35,0,normal.y*side*1.35)
					abutment.y = ground(planar(abutment))+.12
					if not point_reserved(planar(abutment),1.35):
						var soil:=grounded_roadside_planter(abutment,dims,turn)
						if scope==1 or scope==2:
							palm(soil,1.02)
						else:
							broadleaf(soil,.94)
				if k%7==2 and scope!=4:
					signboard(place,["CENTRO","MARINA","AERODROMO","VIA COSTIERA","PARCO"][i%5],turn)
	flush()

# Keep each pull-off and its approach clear of the vegetation already emitted
# by the underlying districts. This doesn't remove or reroll surrounding scenery.
func pine(p: Vector3, scale_value: float, shade: float, blocks := false) -> void:
	if lake_inundates(planar(p),.23):
		return
	# Leave the near camera ellipsis for the authored trees in the prologue.
	if not blocks and has_meta(&"dawn_canopy_slot") and Rect2(989,-346,29,25).has_point(planar(p)):
		return
	if collect_greenery:
		preexisting_greenery.append(Vector3(p.x,p.z,1.15*scale_value))
	if is_instance_valid(tree_review) and tree_review.hold(p,scale_value,0,shade,blocks):return
	super.pine(p,scale_value,shade,blocks)

func palm(p: Vector3, factor: float) -> void:
	if has_meta(&"unified_outskirts"):
		# Keep the old palms but move a trunk that stood through the new
		# covered market. Set it in the waterside row, outside its plates.
		var q:=planar(p)
		# Two legacy trees occupied the same jamb as the east workshop.
		# Move both whole trees, not just the crown, into the nearby planted court.
		var shift:=Vector2.INF
		if q.distance_squared_to(Vector2(1440.801,1010.569))<.32:
			shift=Vector2(1439.85,1025.18)
		elif q.distance_squared_to(Vector2(1442.342,1013.769))<.32:
			shift=Vector2(1446.42,1025.76)
		if shift.is_finite():
			p=at(shift)+Vector3.UP*.185
			var moved:Array=get_meta("marina_palm_clearance",[])
			moved.append({"old":q,"point":p,"scale":factor})
			set_meta("marina_palm_clearance",moved)
			q=shift
		var hall:=Vector2(1309.0,1151.25)
		var front:=Vector2(28.0,17.0).normalized()
		var s:=front.orthogonal()
		var relative:=q-hall
		if absf(relative.dot(front))<13.6 and absf(relative.dot(s))<5.4:
			p=at(hall+front*relative.dot(front)+s*9.3)+Vector3.UP*.03
	if lake_inundates(planar(p),.23):
		return
	if collect_greenery:
		preexisting_greenery.append(Vector3(p.x,p.z,.8*factor))
	if is_instance_valid(tree_review) and tree_review.hold(p,factor,1):return
	super.palm(p,factor)

func shrub(p: Vector3, factor: float) -> void:
	if lake_inundates(planar(p),.23):
		return
	if collect_greenery:
		preexisting_greenery.append(Vector3(p.x,p.z,1.07*factor))
	super.shrub(p,factor)

func broadleaf(p: Vector3, scale_value: float) -> void:
	if lake_inundates(planar(p),.23):
		return
	if collect_greenery:
		preexisting_greenery.append(Vector3(p.x,p.z,1.95*scale_value))
	if is_instance_valid(tree_review) and tree_review.hold(p,scale_value,2):return
	super.broadleaf(p,scale_value)

func blob(point: Vector3, dimensions: Vector3, color: Color, yaw := 0.0) -> void:
	# The older woodland generator also paints its low, broad canopies as blobs.
	if collect_greenery and dimensions.x>=5.0 and dimensions.y>=2.0 and point.y-dimensions.y*.5<ground(planar(point))+2.6:
		preexisting_greenery.append(Vector3(point.x,point.z,maxf(dimensions.x,dimensions.z)*.53))
	super.blob(point,dimensions,color,yaw)

func connector_greenery_clear(center: Vector2, yaw: float, road_distance: float, half: Vector2, drive_half: float) -> bool:
	for stamp in preexisting_greenery:
		var delta := Vector2(stamp.x,stamp.y)-center
		if delta.length_squared()>1600.0:
			continue
		var point := delta.rotated(yaw)
		var pad := Vector2(clampf(point.x,-half.x,half.x),clampf(point.y,-half.y,half.y))
		var approach := Vector2(clampf(point.x,-drive_half,drive_half),clampf(point.y,half.y,road_distance))
		var clearance := stamp.z+.20
		if minf(pad.distance_squared_to(point),approach.distance_squared_to(point))<clearance*clearance:
			return false
	return true

func build_connector_sites() -> void:
	var blocked_by_greenery := 0
	for spec in [
		[0,Vector2(134,-837),1,"BELVEDERE DEL LIDO",0],
		[0,Vector2(569,-532),-1,"ACCESSO AERODROMO",2],
		[1,Vector2(-1062,710),1,"BELVEDERE DELLE COLLINE",0],
		[2,Vector2(-659,158),-1,"SOSTA DELLA VALLE",1],
		[4,Vector2(481,655),1,"PARCO DEL CANALE",1],
		[5,Vector2(943,-211),-1,"SOSTA DEL BOSCO",1],
		[7,Vector2(-321,754),1,"BAY 07 / OFFICINE",2],
		[8,Vector2(144,1009),-1,"ROUTE 09 / DEPOSITO",2],
	]:
		var route: PackedVector2Array = road_segments[spec[0]]
		var target: Vector2 = spec[1]
		var nearest := 2
		var distance := INF
		for i in range(2,route.size()-2):
			var d := route[i].distance_squared_to(target)
			if d<distance:
				nearest = i
				distance = d
		var found := false
		var forest_stop: bool = spec[3]=="SOSTA DEL BOSCO"
		var dimensions := Vector2(15,17) if forest_stop else Vector2(20,21)
		var drive_half := 2.6 if forest_stop else 3.1
		var offsets: Array[int] = [0,-5,5,-11,11,-18,18,-27,27]
		# Review found several anchor neighborhoods already full. Search
		# farther along the same road, not through existing reserved lots.
		for reach in range(32,135,6):
			offsets.append(-reach)
			offsets.append(reach)
		var candidates: Array[Vector2i] = []
		for offset in offsets:
			candidates.append(Vector2i(offset,34))
		# Dense trees need a real verge clearing, not a standard-depth copy of a city lot.
		if forest_stop:
			# Explore the full forest stretch, never the town at the other end of the road.
			for i in range(2,route.size()-2,2):
				if route[i].x<865.0 or route[i].y> -155.0:
					continue
				for depth in [23,27,30,34,41,48]:
					candidates.append(Vector2i(i-nearest,depth))
		for candidate in candidates:
			var i := clampi(nearest+candidate.x,2,route.size()-3)
			var forward := route[i-2].direction_to(route[i+2])
			if forward.length_squared()<.95:
				continue
			for side in [int(spec[2]),-int(spec[2])]:
				var inward: Vector2 = forward.orthogonal()*side
				var center := route[i]+inward*float(candidate.y)
				if forest_stop and (center.x<865.0 or center.y> -155.0):
					continue
				var yaw := atan2(-inward.x,-inward.y)
				var start := route[i]+inward*6.05
				var entry := center-inward*(dimensions.y*.5-.5)
				var free := true
				for f in [.22,.50,.78]:
					var q := start.lerp(entry,f)
					if point_reserved(q,4.0) or forestry_path(q) or is_road_lane(q,1.5):
						free = false
						break
				if not free:
					continue
				if not connector_greenery_clear(center,yaw,center.distance_to(start),dimensions*.5,drive_half):
					blocked_by_greenery += 1
					continue
				if not reserve_back_lot(center,dimensions,yaw,2.4):
					continue
				var edge := forward*drive_half
				connector_ground_quad(start-edge,start+edge,entry+edge,entry-edge,.132,Color("#69676b"))
				add_connector_site(center,yaw,str(spec[3]),int(spec[4]),dimensions)
				connector_sites.append({"road":int(spec[0]),"center":center,"entry":entry,"verge":start,"prop_scale":dimensions/Vector2(20,21),"title":str(spec[3]),"yaw":yaw,"kind":int(spec[4])})
				found = true
				break
			if found:
				break
	collect_greenery = false
	preexisting_greenery.clear()
	connector_prop_count = NightProps.new().dress(self,connector_sites)
	print("Connector pull-offs: ",connector_sites.size(),"; external prop instances: ",connector_prop_count,"; candidates rejected for foliage: ",blocked_by_greenery)

# Parallel parking at the outer edge of existing wide grid streets. The
# central two travel lanes stay free, with generous junction keep-outs.
func metropolis_curb_parking() -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	var groups := [
		["Centro · sosta a bordo strada",CITY_GRID,4,4,13.4,[2,3,5,6,7,9,10,11,13]],
		["Marina · sosta a bordo strada",MARINA_GRID,5,4,12.0,[3,5,6,7,9,10,11,13]],
	]
	for rule in groups:
		var bounds: Rect2=rule[1]
		var columns: int=rule[2]
		var rows: int=rule[3]
		var width: float=rule[4]
		var street_span:=bounds.size.x/columns
		for row in range(1,rows):
			for col in columns:
				for bay in 2:
					var shop_side:=1.0 if (row+col)%2==0 else -1.0
					var end_inset:=maxf(21.0,street_span*.30)
					var along:=end_inset if bay==0 else street_span-end_inset
					var q:=bounds.position+Vector2(col*street_span+along,
						bounds.size.y*row/rows+shop_side*(width*.50-1.10))
					var p:=Vector3(q.x,road_height(q,width)+.14,q.y)
					result.append({"lot":rule[0],"position":p,"yaw":shop_side*PI*.50,
						"models":rule[5],"width":2.35,"curb":true})
	return result


func connector_ground_quad(a: Vector2,b: Vector2,c: Vector2,d: Vector2,lift: float,tint: Color) -> void:
	var rows := maxi(1,ceili(maxf(a.distance_to(d),b.distance_to(c))/2.6))
	var cols := maxi(1,ceili(maxf(a.distance_to(b),d.distance_to(c))/2.6))
	for row in rows:
		var v0 := float(row)/rows
		var v1 := float(row+1)/rows
		for col in cols:
			var u0 := float(col)/cols
			var u1 := float(col+1)/cols
			ground_patch(PackedVector2Array([a.lerp(b,u0).lerp(d.lerp(c,u0),v0),
				a.lerp(b,u1).lerp(d.lerp(c,u1),v0),a.lerp(b,u1).lerp(d.lerp(c,u1),v1),
				a.lerp(b,u0).lerp(d.lerp(c,u0),v1)]),lift,tint)

func connector_prop(frame: Transform3D,x: float,z: float) -> Vector3:
	return at(planar(frame*Vector3(x,0,z)))+Vector3.UP*.15

func add_connector_site(center: Vector2,yaw: float,title: String,kind: int,dimensions: Vector2) -> void:
	var local_scale := Vector3(dimensions.x/20.0,1.0,dimensions.y/21.0)
	var frame := Transform3D(Basis(Vector3.UP,yaw).scaled_local(local_scale),at(center))
	var surface: Color = [Color("#918273"),Color("#857b66"),Color("#676a6a")][kind]
	if title.begins_with("ROUTE"):
		surface = Color("#727975")
	var corners := oriented_lot(center,dimensions,yaw)
	connector_ground_quad(corners[0],corners[1],corners[2],corners[3],.142,surface)
	if kind==2:
		# Wider stripes read as service bays, not the visitor's compact spaces.
		for x in [-8.25,-4.75,-1.25,2.25]:
			box(connector_prop(frame,x,4.5),Vector3(.11,.025,5.7),Color("#ead8a3"),false,yaw)
	elif kind==1:
		# Picnic pull-offs are gravel, with wood stops rather than painted asphalt.
		for x in [-6.6,-3.85,-1.1]:
			box(connector_prop(frame,x,1.35)+Vector3.UP*.075,Vector3(1.46,.17,.22),Color("#62533d"),false,yaw)
	else:
		for x in [-8.0,-5.3,-2.6,.1]:
			box(connector_prop(frame,x,4.2),Vector3(.095,.023,4.8),METRO_LIGHT,false,yaw)
	# Reuse the marked left bank; do not obstruct the central connector.
	match kind:
		0:
			for x in [-6.65,-4.0,-1.25]:
				register_parking(title,connector_prop(frame,x,4.2),yaw+PI,[1,2,3,5,6,7,10,13],2.65)
		1:
			for x in [-6.55,-3.78]:
				register_parking(title,connector_prop(frame,x,4.35),yaw+PI,[0,1,2,5,6,7],2.60)
		2:
			for x in [-6.50,-3.0,.47]:
				register_parking(title,connector_prop(frame,x,4.5),yaw+PI,[0,1,3,4,12],3.50)
	signboard(connector_prop(frame,6.8,8.0),title,yaw)
	lamp(connector_prop(frame,8.1,-.8),yaw)
	if kind==2:
		for x in [2.4,4.3,6.2]:
			barrel(connector_prop(frame,x,-7.3),Color("#b18c4f"))
	elif kind==1:
		pine(connector_prop(frame,-6.8,-6.2),1.35,.67)
		pine(connector_prop(frame,7.1,-6.7),1.12,.42)
		outdoor_table(connector_prop(frame,2.8,-4.0),yaw,Color("#54776d"))
	else:
		for x in [-5.0,0.0,5.0]:
			box(connector_prop(frame,x,-8.1)+Vector3.UP*.27,Vector3(3.9,.54,.67),METRO_STONE,false,yaw)
		broadleaf(connector_prop(frame,7.1,-6.8),1.10)
	record("Sosta di collegamento: "+title,&"struttura",frame.origin)
