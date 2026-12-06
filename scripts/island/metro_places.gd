extends "res://scripts/island/metro_blocks.gd"

const BOARDWALK := [
	Vector2(1096,1101),Vector2(1148,1128),Vector2(1192,1134),Vector2(1241,1133),
	Vector2(1299,1121),Vector2(1362,1107),Vector2(1411,1091),Vector2(1461,1078),
	Vector2(1504,1064)
]
const TRANSIT_STREETS := [
	[District.RAIL,10.6,[Vector2(-1432,-621),Vector2(-1512,-627),Vector2(-1570,-583),Vector2(-1608,-520),Vector2(-1569,-452),Vector2(-1513,-405)]],
	[District.MARKET,9.3,[Vector2(-1608,-520),Vector2(-1657,-469),Vector2(-1672,-384),Vector2(-1618,-315),Vector2(-1564,-255),Vector2(-1449,-226)]],
	[District.MARKET,9.7,[Vector2(-1513,-405),Vector2(-1550,-361),Vector2(-1568,-301),Vector2(-1564,-255)]],
	[District.RAIL,9.8,[Vector2(-1564,-255),Vector2(-1610,-197),Vector2(-1580,-106),Vector2(-1540,-66),Vector2(-1456,-66),Vector2(-1390,-20)]],
	[District.CIVIC,10.0,[Vector2(-1247,-93),Vector2(-1316,-42),Vector2(-1344,35),Vector2(-1339,111),Vector2(-1260,147),Vector2(-1160,65)]],
	[District.RAIL,9.3,[Vector2(-1159,-53),Vector2(-1089,-25),Vector2(-1092,39),Vector2(-1060,85),Vector2(-989,107),Vector2(-895,39)]],
	[District.RAIL,9.0,[Vector2(-989,107),Vector2(-942,165),Vector2(-1016,190),Vector2(-1088,160),Vector2(-1160,65)]],
	[District.FINANCIAL,8.2,[Vector2(-1346,-497),Vector2(-1376,-455),Vector2(-1351,-384),Vector2(-1320,-320)]],
	[District.CIVIC,8.3,[Vector2(-1130,-295),Vector2(-1122,-254),Vector2(-1086,-238),Vector2(-1074,-215)]],
	[District.MARINA,10.8,[Vector2(1440,800),Vector2(1508,798),Vector2(1557,839),Vector2(1552,906),Vector2(1491,960),Vector2(1402,925)]],
	[District.MARINA,9.0,[Vector2(1552,906),Vector2(1520,1003),Vector2(1450,1044),Vector2(1380,1020)]],
	[District.OCEAN,9.9,[Vector2(1429,700),Vector2(1470,687),Vector2(1522,707),Vector2(1546,756),Vector2(1508,798)]],
]
const REGIONAL_GROVES := [
	[Vector2(-1487,-1135),Vector2(184,103),.27,0],
	[Vector2(-1210,-1048),Vector2(251,127),.39,0],
	[Vector2(-607,-826),Vector2(151,118),-.48,0],
	[Vector2(31,-714),Vector2(218,105),.24,2],
	[Vector2(498,-777),Vector2(201,114),.34,0],
	[Vector2(1130,-811),Vector2(247,181),.54,0],
	[Vector2(1597,-555),Vector2(100,235),.29,0],
	[Vector2(1411,57),Vector2(198,228),.31,0],
	[Vector2(-721,94),Vector2(166,129),.71,1],
	[Vector2(-205,129),Vector2(218,123),.35,1],
	[Vector2(-1344,1043),Vector2(187,151),.44,1],
	[Vector2(-758,1150),Vector2(255,182),.25,1],
	[Vector2(195,1140),Vector2(198,157),.31,2],
	[Vector2(912,1128),Vector2(132,112),.39,2],
]
const CIVIC_WALK := [
	Vector2(-1467,-196),Vector2(-1438,-159),Vector2(-1420,-111),Vector2(-1355,-70),
	Vector2(-1308,-63),Vector2(-1252,-63),Vector2(-1210,-48)
]
const WEST_SUPPORT := [
	[Vector2(-1409,-110),Vector2(46,27),.42,3,7],
	[Vector2(-1376,-82),Vector2(40,23),.70,2,4],
	[Vector2(-1324,-63),Vector2(42,26),.65,4,8],
	[Vector2(-1290,-53),Vector2(32,22),.09,3,9],
	[Vector2(-1396,-223),Vector2(32,22),.52,4,16],
	[Vector2(-1438,-236),Vector2(25,18),-.09,2,20],
	[Vector2(-1223,-411),Vector2(24,22),1.55,5,12],
	[Vector2(-1231,-329),Vector2(25,16),1.41,3,19],
	[Vector2(-1256,-316),Vector2(25,21),-.48,4,21],
	[Vector2(-1144,-386),Vector2(29,20),.22,5,1],
	[Vector2(-1151,-280),Vector2(32,18),-.12,3,6],
	[Vector2(-1226,-285),Vector2(35,21),.88,4,11],
]
const WATERFRONT_LOTS := [
	[Vector2(1127,1098),Vector2(23,18),3.22,4,5],
	[Vector2(1178,1083),Vector2(28,16),2.82,5,7],
	[Vector2(1233,1090),Vector2(22,18),2.93,4,6],
	[Vector2(1268,1085),Vector2(27,18),2.90,6,9],
	[Vector2(1321,1069),Vector2(26,17),2.72,4,13],
	[Vector2(1354,1052),Vector2(26,18),2.51,4,4],
	[Vector2(1390,1063),Vector2(22,16),2.54,3,3],
	[Vector2(1422,1046),Vector2(34,21),2.42,4,11],
]

func layout_district_streets() -> void:
	super.layout_district_streets()
	for entry in TRANSIT_STREETS:
		register_city_street(entry[2],entry[1],entry[0])

func in_metro(p: Vector2) -> bool:
	return super.in_metro(p) or ((p-Vector2(-1545,-358))/Vector2(175,256)).length_squared()<1.0 or (
			(p-Vector2(1485,850))/Vector2(112,215)).length_squared()<1.0

func downtown() -> void:
	downtown_attractions()
	super.downtown()

func marina() -> void:
	waterfront_places()
	super.marina()

func docks() -> void:
	super.docks()
	for i in 4:
		var point := Vector2(-1510+float(i)*44.0,-1050+float(i)*12.0)
		var dims := Vector2(30,18)
		var yaw := -.39
		if not reserve_public_site(point,dims,yaw,1.35):
			continue
		var base := at(point)
		var t := Transform3D(Basis(Vector3.UP,yaw),base)
		ground_patch(oriented_lot(point,dims,yaw),.128,Color("#6b6a65"))
		for slot in 4:
			var q := t*Vector3((slot-1.6)*6.11,.12,-2.36)
			var paint: Color = [DOCK_BLUE,RED,TEAL,Color("#bb9a58")][(i+slot)%4]
			container(q,paint,PI*.5+yaw)
			if (slot+i)%3!=0:
				container(q+Vector3.UP*2.51,paint.lightened(.10),PI*.5+yaw)
		var entrance := t*Vector3(-10,0,7.36)
		lamp(entrance,yaw)
		signboard(t*Vector3(-5.3,.15,6.43),"CARGO / %02d"%(i+7),yaw)
		for slot in 3:
			box(t*Vector3((slot-1)*7.6,.151,4.8),Vector3(5.6,.021,.092),METRO_LIGHT,false,yaw)
		record("Area di stoccaggio con corsia di carico",&"struttura",base)
	flush()

func complete_blocks() -> void:
	await super.complete_blocks()
	edge_groves()

func edge_groves() -> void:
	var green_rng := RandomNumberGenerator.new()
	green_rng.seed = 301163
	for entry in REGIONAL_GROVES:
		var center: Vector2 = entry[0]
		var axis: Vector2 = entry[1]
		var turn: float = entry[2]
		var kind: int = entry[3]
		var count := roundi(axis.x*axis.y/(960.0 if lean_rendering else 645.0))
		for i in count:
			var unit := Vector2.from_angle(green_rng.randf()*TAU)*sqrt(green_rng.randf())
			var p := center+(unit*axis).rotated(turn)
			var y := ground(p)
			if y<.89 or y>168.0 or point_reserved(p,8.0) or not away_from_road(p,17.0) or forestry_path(p):
				continue
			var base := at(p)
			var size_value := green_rng.randf_range(1.37,2.60)
			if kind==0 or kind==1 and i%3==0:
				pine(base,size_value,green_rng.randf())
			elif kind==2:
				palm(base,size_value*.65)
			else:
				broadleaf(base,size_value*.83)
			if i%6==0:
				var rock := at(p+Vector2(-3.1,-.8))
				crag(rock+Vector3.UP*.47,Vector3(3.2,1.8,2.3)*size_value*.72,RIDGE_ROCK,turn+i*.18)
				shrub(base+Vector3(1.2,.03,2.0),size_value*.83)
	flush()

func airstrip() -> void:
	super.airstrip()
	for i in 3:
		var p := Vector2(748+i*36,-641+float(i%2)*18)
		if not reserve_public_site(p,Vector2(29,20),0,1.28):
			continue
		var origin := at(p)
		var t := Transform3D(Basis.IDENTITY,origin)
		service_building(origin,Vector2(22,16),0,i*3)
		for x in [-9.2,9.2]:
			lamp(t*Vector3(x,.07,12.4))
			bollard(t*Vector3(x*.61,.07,9.2))
	for line in [[Vector2(632,-555),Vector2(664,-552),Vector2(697,-549)],
			[Vector2(757,-551),Vector2(805,-552),Vector2(881,-555)]]:
		var mark := smooth_route(line,false)
		regional_strip(mark,.26,.162,Color("#daba51"),false)
		for i in range(3,mark.size()-2,5):
			var beacon := at(mark[i])+Vector3(0,.18,-1.7)
			column(beacon,.19,.16,.17,Color("#ab976d"),8)
			column(beacon+Vector3.UP*.13,.09,.07,.07,Color("#e9bb63"),8)
	flush()

func lido_stairs() -> void:
	var p := Vector2(-237,-925)
	var stone := Color("#d3c4b8")
	var nosing := Color("#e3d6c6")
	var header := at(p)+Vector3.UP*.045
	var toe := at(p+Vector2(0,-18.0))+Vector3.UP*.048
	port_ramp_section(header,toe,stone)
	var landing := at(p+Vector2(0,-25.0))+Vector3.UP*.031
	var beach := at(p+Vector2(0,-39.0))+Vector3.UP*.036
	port_ramp_section(toe,landing,stone)
	port_ramp_section(landing,beach,METRO_PAVERS)
	for i in 12:
		var distance := .75+i*1.50
		var height := lerpf(header.y,toe.y,(distance-.75)/18.0)+.032
		var step := Vector3(p.x,height,p.y-distance)
		box(step+Vector3.DOWN*.091,Vector3(7.23,.181,1.51),stone,false)
		box(step+Vector3(0,.011,-.66),Vector3(7.25,.046,.16),nosing,false)
	for side in [-1,1]:
		var cap := Vector3(side*3.86,.97,0)
		beam(header+cap,toe+cap,.29,nosing)
		beam(toe+cap,landing+cap,.29,nosing)
		for i in 10:
			var q := header.lerp(landing,float(i)/9)+Vector3(side*3.86,0,0)
			var h := ground(planar(q))
			box(Vector3(q.x,lerpf(q.y+.89,h,.52),q.z),Vector3(.32,q.y+.89-h,.24),stone,false)
		var end := landing+Vector3(side*3.9,.45,0)
		box(end,Vector3(.63,1.0,.62),stone,true)
		box(end+Vector3.UP*.54,Vector3(.80,.14,.82),nosing)
	record("Gradinata del lido con terrazza, parapetti e accesso alla sabbia",&"struttura",header)

func rocky_headlands() -> void:
	super.rocky_headlands()
	var edge := smooth_route(REGION_COAST,true)
	for i in range(3,edge.size()-4,4):
		var p := edge[i]
		if p.x< -1390 and p.y< -700 or p.y< -940 and p.x> -750 and p.x<380:
			continue
		if p.y>1100 and p.x> -370 and p.x<1510:
			continue # Keep the wetlands and public beaches clear.
		var normal := edge[i-1].direction_to(edge[i+1]).orthogonal()
		if coastal_distance(p+normal*25)<coastal_distance(p-normal*25):
			normal = -normal
		var q := p+normal*(20+5.0*sin(i))
		if not away_from_road(q,25.0) or point_reserved(q,11.0) or forestry_path(q):
			continue
		var base := at(q)
		var turn := atan2(normal.x,normal.y)
		var color := RIDGE_ROCK.lightened(sin(float(i)*.45)*.13)
		var height := 4.5+minf(maxf(base.y,0.0)*.59,14.4)+2.4*sin(i*.36)*sin(i*.36)
		var span := 10.1+4.0*sin(i*.54)*sin(i*.54)
		crag(base+Vector3.UP*(height*.31),Vector3(span,height,8.2),color,turn+i*.11)
		var shore := at(q-normal*8.6)
		if shore.y>SEA_LEVEL-1.5:
			crag(shore+Vector3.UP*1.6,Vector3(7.4,4.1,6.55),color.darkened(.13),turn-i*.09)
		if ground(q)>1.8 and i%3==0:
			var inland := at(q+normal*10.4)
			pine(inland,1.25+float(i%5)*.23,zone_rng.randf())
	flush()

func downtown_attractions() -> void:
	var center := Vector2(-1513,-116)
	var footprint := Vector2(102,80)
	if reserve_public_site(center,footprint,.10,1.3):
		var place := at(center)
		arena(place,40.5,30.5,"PACIFIC ARENA")
		metro_paving_polygon(oriented_lot(center,footprint,.10),.121,Color("#b8aa9e"))
		for i in 6:
			var spot := at(center+Vector2(-42+i*16.8,37))
			palm(spot,1.48)
			bench(spot+Vector3(2.4,.09,.75))
			if i in [1,4]:
				pavilion(spot+Vector3(0,.15,-7.2),0,District.CIVIC,i)
	for entry in WEST_SUPPORT:
		var candidate: Vector2 = entry[0]
		var dims: Vector2 = entry[1]
		var yaw: float = entry[2]
		var accepted := find_parcel(candidate,dims,yaw,15.0,entry[4])
		if accepted.is_finite():
			street_building(at(accepted),dims,entry[3],yaw,District.CIVIC if entry[4]%3==0 else District.RAIL,entry[4],maxi(3,floori(dims.x/7.2)))
	add_civic_walk()
	flush()

func reserve_public_site(center: Vector2,dims: Vector2,yaw: float,max_grade: float) -> bool:
	for p in oriented_lot(center,dims,yaw):
		if absf(ground(center)-ground(p))>max_grade or not away_from_road(p,10.4):
			return false
	return city_lot(center,dims.x,dims.y,yaw)

func oriented_lot(center: Vector2,dims: Vector2,yaw: float) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	for corner in [Vector2(-.5,-.5),Vector2(.5,-.5),Vector2(.5,.5),Vector2(-.5,.5)]:
		polygon.append(center+(dims*corner).rotated(-yaw))
	return polygon

func add_civic_walk() -> void:
	var route := smooth_route(CIVIC_WALK,false)
	add_walk(route,5.1,METRO_PAVERS)
	for i in range(5,route.size()-3,5):
		var direction := route[i-1].direction_to(route[i+1])
		var side := direction.orthogonal()
		var angle := atan2(direction.x,direction.y)
		for edge in [-1,1]:
			var p: Vector2 = route[i]+edge*side*3.1
			if point_reserved(p,1.76) or not away_from_road(p,9.3):
				continue
			var base := at(p)+Vector3.UP*.1
			flower_box(base,Vector2(3.50,1.70),angle)
			if i%10==0:
				broadleaf(base,1.15)
				bench(base+Vector3(direction.x*2.6,.03,direction.y*2.6),angle)
			else:
				lamp(base,angle)
	flush()

func arena(p: Vector3,rx: float,rz: float,title: String) -> void:
	var civic := rx<50
	var metal := Color("#6a7a83")
	var seat := Color("#7781ae") if civic else Color("#71699a")
	var front := p+Vector3(0,0,rz+1.5)
	var segments := 44
	for i in segments:
		var turn := TAU*i/segments
		var point := p+Vector3(sin(turn)*rx,0,cos(turn)*rz)
		var rear := p+Vector3(sin(turn)*(rx-8.5),0,cos(turn)*(rz-8.5))
		var next_turn := TAU*(i+1)/segments
		var next := p+Vector3(sin(next_turn)*rx,0,cos(next_turn)*rz)
		var span := point.distance_to(next)+.23
		var roof := 12.0+cos(2*turn)*2.12 if civic else 14.5+cos(2*turn)*3.2
		if i not in [0,1,segments-1]:
			box(point+Vector3.UP*2.3,Vector3(span,4.6,2.1),METRO_LIGHT,true,turn)
		box(point+Vector3.UP*(roof-2.95),Vector3(span,5.2,2.4),METRO_ROOF,false,turn)
		box(point+Vector3.UP*(roof-2.6)+Vector3(sin(turn),0,cos(turn))*1.23,
			Vector3(span*.96,3.8,.11),Color("#557a91") if i%4 else Color("#688ca2"),false,turn)
		var roof_panel := (point+rear)*.5+Vector3.UP*roof
		piece(cube,roof_panel,Vector3(span,1.36,12.1),METRO_LIGHT if i%5!=0 else Color("#b4b6bb"),Basis(Vector3.UP,turn))
		for j in 3:
			var terrace := rear.lerp(point,float(j)/4.0)+Vector3.UP*(2.5+j*1.41)
			box(terrace,Vector3(span*.98,.73,3.2),seat.lightened(float(j)*.10),false,turn)
		if i%3==0:
			var column_position := point+Vector3(sin(turn),0,cos(turn))*2.2
			box(column_position+Vector3.UP*(roof*.5),Vector3(.58,roof,.71),METRO_LIGHT,true,turn)
			beam(column_position+Vector3.UP*(roof-3.1),rear+Vector3.UP*(roof-.45),.23,metal)
		if i%11==3:
			var flood := rear+Vector3.UP*(roof+4.0)
			beam(rear+Vector3.UP*roof,flood,.21,metal)
			box(flood,Vector3(3.55,.47,.77),metal,false,turn)
			box(flood+Vector3.UP*.13,Vector3(2.88,.29,.12),WHITE,false,turn)
	arena_pitch(p,rx,rz)
	for edge in [-1,1]:
		var place := front+Vector3(edge*rx*.30,.16,7.2)
		pavilion(place,0,District.CIVIC if civic else District.CANAL,edge+2)
		palm(place+Vector3(edge*4.5,0,2.1),1.415)
		box(front+Vector3(edge*3.16,2.55,1.35),Vector3(.28,5.1,.38),METRO_LIGHT,false)
	box(front+Vector3(0,4.8,1.2),Vector3(rx*.54,1.86,.98),Color("#4c7590"))
	lettering(title,front+Vector3(0,4.98,1.77),1.03)
	record(title,&"edificio",p)
	record("Gradinate, copertura e campo visibile",&"dettaglio",p)
	record("Biglietteria e piazzale d'ingresso",&"arredo",front)

func arena_pitch(p: Vector3,rx: float,rz: float) -> void:
	var w := rx*1.24
	var d := rz*1.05
	for k in 8:
		box(p+Vector3((k-3.5)*w/8.0,.164,0),Vector3(w/8.0+.01,.055,d),
			Color("#679443") if k%2==0 else Color("#779f4d"))
	for x in [-.49,0.0,.49]:
		box(p+Vector3(w*x,.197,0),Vector3(.123,.025,d*.98),METRO_LIGHT)
	for z in [-.49,.49]:
		box(p+Vector3(0,.197,d*z),Vector3(w,.025,.123),METRO_LIGHT)
	for i in 20:
		var a := TAU*i/20.0
		var b := TAU*(i+1)/20.0
		var radius := d*.14
		beam(p+Vector3(sin(a)*radius,.192,cos(a)*radius),p+Vector3(sin(b)*radius,.192,cos(b)*radius),.102,METRO_LIGHT)

func station(p: Vector3,title: String) -> void:
	var pale := Color("#d2c8b7")
	var blue := Color("#5793a6")
	var floor_color := Color("#aba49a")
	var accent := Color("#785b73") if "CANAL" in title else Color("#375f7d")
	box(p+Vector3.UP*.021,Vector3(32.4,.15,18.3),floor_color,false)
	# Two enclosed ticket offices frame a wide passage to the platform.
	for side in [-1,1]:
		var wing := p+Vector3(side*10.4,0,0)
		box(wing+Vector3.UP*2.15,Vector3(9.8,4.27,12.4),pale,true)
		box(wing+Vector3(0,2.0,6.25),Vector3(8.7,2.86,.11),blue)
		for i in [-2,-1,0,1,2]:
			box(wing+Vector3(i*1.6,2.2,6.31),Vector3(.105,3.3,.096),METRO_DEEP)
		box(wing+Vector3(0,3.9,6.31),Vector3(7.5,.57,.17),accent)
		lettering("BIGLIETTI" if side<0 else "INFORMAZIONI",wing+Vector3(0,3.92,6.42),.31,WHITE)
		box(wing+Vector3(0,5.3,1.3),Vector3(10.2,.37,17.0),pale)
	for z in [-9.2,-4.7,0.0,4.7,9.2]:
		for side in [-1,1]:
			var start := p+Vector3(side*4.85,4.3,z)
			var bend := p+Vector3(side*2.45,6.15,z)
			beam(start,bend,.38,pale)
			beam(bend,p+Vector3(0,6.6,z),.38,pale)
		box(p+Vector3(0,6.47,z),Vector3(5.2,.25,.23),pale)
	for i in 7:
		var angle := (i-3)*.10
		piece(cube,p+Vector3((i-3)*1.48,5.78+cos(angle*3.1)*.84,0),
			Vector3(1.47,.16,18.6),blue.lerp(pale,float(i%3)*.21),Basis(Vector3.BACK,-angle))
	box(p+Vector3(0,4.94,9.40),Vector3(12.9,.94,.33),accent)
	lettering(title,p+Vector3(0,4.97,9.61),.65,WHITE)
	for i in 5:
		var seat := p+Vector3(-13.4+i*6.8,.15,-13.0)
		bench(seat,PI)
		if i%2==0:
			lamp(seat+Vector3(0,0,2.2),PI*.5)
	box(p+Vector3(0,.15,-13.75),Vector3(40.9,.21,7.40),floor_color,false)
	for j in [-1,1]:
		box(p+Vector3(0,.14,-18.95+j*.81),Vector3(44,.09,.082),METRO_DEEP)
	for i in 22:
		var q := p+Vector3(-21+i*2.0,.07,-18.95)
		box(q,Vector3(.23,.092,2.2),WOOD)
	station_car(p+Vector3(-9.0,0,-18.95),accent,1)
	station_car(p+Vector3(6.7,0,-18.95),accent,0)
	record(title,&"edificio",p)
	record("Stazione con atrio passante, pensilina e banchina",&"dettaglio",p)

func station_car(p: Vector3,accent: Color,lead: int) -> void:
	box(p+Vector3.UP*1.68,Vector3(14.20,2.70,2.78),METRO_LIGHT)
	box(p+Vector3.UP*3.08,Vector3(13.45,.31,2.62),METRO_ROOF)
	for side in [-1,1]:
		box(p+Vector3(0,1.29,side*1.405),Vector3(13.8,.65,.065),accent)
		for i in 5:
			box(p+Vector3(-4.65+i*2.33,2.28,side*1.404),Vector3(1.73,.79,.07),METRO_GLASS)
		for x in [-5.92,5.92]:
			box(p+Vector3(x,1.67,side*1.415),Vector3(.97,2.16,.08),accent.lightened(.26))
			box(p+Vector3(x,2.2,side*1.474),Vector3(.68,.77,.033),METRO_GLASS)
			column(p+Vector3(x*.79,.42,side*.96),.38,.38,.16,METRO_DEEP,10,Basis(Vector3.RIGHT,PI*.5))
	if lead:
		box(p+Vector3(-7.12,2.29,0),Vector3(.068,.98,2.33),METRO_GLASS)
		for z in [-.79,.79]:
			box(p+Vector3(-7.18,.87,z),Vector3(.07,.17,.34),METRO_LIGHT)

func waterfront_places() -> void:
	for entry in WATERFRONT_LOTS:
		var dims: Vector2 = entry[1]
		var yaw: float = entry[2]
		var point := find_parcel(entry[0],dims,yaw,11.0,entry[4])
		if not point.is_finite():
			continue
		var p := at(point)
		street_building(p,dims,entry[3],yaw,District.OCEAN,entry[4],maxi(3,floori(dims.x/5.5)))
		waterfront_terrace(p,dims,yaw,entry[4])
	var walk := smooth_route(BOARDWALK,false)
	add_walk(walk,5.9,Color("#a88f74"))
	for i in range(3,walk.size()-3,5):
		var direction := walk[i-1].direction_to(walk[i+1])
		var shore := direction.orthogonal()
		var p := walk[i]+shore*5.5
		if point_reserved(p,3.8) or not away_from_road(p,9.45):
			continue
		var base := at(p)
		var turn := atan2(-shore.x,-shore.y)
		if base.y>1.0:
			palm(base,1.55)
			if i%3==0:
				cafe_chairs(base+Vector3(-1.1,.11,3.2),turn,3,PASTELS[(i/5)%4])
			else:
				flower_box(base+Vector3(1.7,.11,1.7),Vector2(3.2,2.1),turn)
	var plaza := Vector2(1160,1174)
	if reserve_public_site(plaza,Vector2(48,33),-.22,1.9):
		skate_park(plaza,-.22)
	var court := Vector2(1253,1164)
	if reserve_public_site(court,Vector2(56,27),.20,1.45):
		volley_park(court,.20)
	flush()

func waterfront_terrace(p: Vector3,dims: Vector2,yaw: float,style: int) -> void:
	var t := Transform3D(Basis(Vector3.UP,yaw),p)
	var front := dims.y*.5
	var pts := PackedVector2Array()
	for q in [Vector3(-dims.x*.53,0,front),Vector3(dims.x*.53,0,front),
			Vector3(dims.x*.43,0,front+6.6),Vector3(-dims.x*.43,0,front+6.6)]:
		pts.append(planar(t*q))
	metro_paving_polygon(pts,.16,Color("#ceb6ad"))
	for x in [-dims.x*.30,dims.x*.30]:
		var q := at(planar(t*Vector3(x,0,front+4.1)))+Vector3.UP*.17
		outdoor_table(q,yaw,PASTELS[style%4])
		umbrella(q+Vector3.UP*.58,PASTELS[style%4],1.22)
	record("Terrazza Art Déco con arredi del lungomare",&"dettaglio",p)

func skate_park(p: Vector2,yaw: float) -> void:
	var footprint := Vector2(45,28)
	var base := at(p)
	var t := Transform3D(Basis(Vector3.UP,yaw),base)
	metro_paving_polygon(oriented_lot(p,footprint,yaw),.154,Color("#c1b6ab"))
	for side in [-1,1]:
		for i in 8:
			var run := t*Vector3(side*(18+i*.61),.22+pow(i*.21,2.0)*.62,0)
			var frame := t.basis*Basis(Vector3.BACK,side*(.08+i*.106))
			var dims := Vector3(.89,.34,8.2)
			piece(cube,run,dims,Color("#b08c7e"),frame)
			box_collision(run,dims,frame)
		var rail := t*Vector3(side*6.8,.79,7.6*side)
		beam(rail-t.basis.x*2.4,rail+t.basis.x*2.4,.08,METRO_DEEP)
		for x in [-2.4,2.4]:
			beam(rail+t.basis.x*x,rail+t.basis.x*x-Vector3.UP*.60,.092,METRO_DEEP)
	box(t*Vector3(0,.40,0),Vector3(12.1,.55,2.9),Color("#9a9c9b"),true,yaw)
	lettering("SKATE / MARINA",t*Vector3(0,.42,1.46),.30,Color("#e9e1d3"),yaw)
	for x in [-17.2,0.0,17.2]:
		palm(at(planar(t*Vector3(x,0,11.6))),1.45)
	record("Skatepark della passeggiata",&"struttura",base)
	record("Rampe solide, panchine e corrimano",&"dettaglio",base)

func volley_park(p: Vector2,yaw: float) -> void:
	var base := at(p)
	var t := Transform3D(Basis(Vector3.UP,yaw),base)
	metro_paving_polygon(oriented_lot(p,Vector2(51,25),yaw),.133,Color("#dcbe8d"))
	for x in [-12.2,12.2]:
		var field := t.translated_local(Vector3(x,.16,0))
		for side in [-1,1]:
			box(field*Vector3(0,.02,side*4.2),Vector3(16.6,.014,.105),METRO_LIGHT,false,yaw)
			box(field*Vector3(side*8.2,.02,0),Vector3(.105,.014,8.4),METRO_LIGHT,false,yaw)
			box(field*Vector3(0,1.3,side*5.1),Vector3(.12,2.60,.11),METRO_DEEP,false,yaw)
		for j in 6:
			box(field*Vector3(0,1.67+j*.17,0),Vector3(.032,.032,10.2),METRO_LIGHT,false,yaw)
		for j in 24:
			box(field*Vector3(0,2.09,(j-11.5)*.443),Vector3(.029,.87,.027),METRO_LIGHT,false,yaw)
		bench(field*Vector3(0,0,8.2),yaw)
		palm(field*Vector3(2.52,0,8.2),1.43)
	record("Campi di beach volley della marina",&"struttura",base)
	record("Reti, linee e aree di sosta",&"dettaglio",base)
