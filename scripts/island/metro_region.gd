extends "res://scripts/island/metro_buildings.gd"

# Channels through the city are laid out before any lots. The first nine
# routes in region_terrain.gd remain the regional road network.
const WEST_STREETS := [
	[District.RAIL,14.4,[Vector2(-1450,-735),Vector2(-1432,-621),Vector2(-1382,-562),Vector2(-1302,-548),Vector2(-1240,-589),Vector2(-1240,-645)]],
	[District.FINANCIAL,14.5,[Vector2(-1240,-645),Vector2(-1144,-611),Vector2(-1091,-550),Vector2(-1022,-500),Vector2(-909,-318)]],
	[District.CIVIC,14.0,[Vector2(-1320,-320),Vector2(-1286,-363),Vector2(-1235,-375),Vector2(-1150,-375),Vector2(-1070,-375),Vector2(-1007,-363),Vector2(-909,-318)]],
	[District.MARKET,10.5,[Vector2(-1344,-242),Vector2(-1280,-268),Vector2(-1223,-294),Vector2(-1130,-295),Vector2(-1053,-280),Vector2(-940,-285)]],
	[District.RAIL,12.4,[Vector2(-1390,-20),Vector2(-1332,-115),Vector2(-1290,-169),Vector2(-1176,-215),Vector2(-1074,-215),Vector2(-1002,-187),Vector2(-898,-180),Vector2(-786,-125)]],
	[District.FINANCIAL,12.2,[Vector2(-1382,-562),Vector2(-1346,-497),Vector2(-1323,-450),Vector2(-1286,-363),Vector2(-1280,-268),Vector2(-1290,-169)]],
	[District.FINANCIAL,10.8,[Vector2(-1346,-497),Vector2(-1272,-507),Vector2(-1228,-531),Vector2(-1158,-531),Vector2(-1091,-550)]],
	[District.CIVIC,10.0,[Vector2(-1240,-589),Vector2(-1228,-531),Vector2(-1217,-475),Vector2(-1235,-375),Vector2(-1223,-294),Vector2(-1176,-215)]],
	[District.FINANCIAL,12.9,[Vector2(-1022,-500),Vector2(-1099,-467),Vector2(-1150,-441),Vector2(-1150,-375),Vector2(-1130,-295),Vector2(-1074,-215)]],
	[District.FINANCIAL,11.4,[Vector2(-960,-620),Vector2(-963,-554),Vector2(-944,-483),Vector2(-982,-416),Vector2(-1007,-363),Vector2(-1053,-280)]],
	[District.MARKET,9.3,[Vector2(-1444,-486),Vector2(-1440,-392),Vector2(-1472,-312),Vector2(-1449,-226),Vector2(-1410,-170),Vector2(-1332,-115)]],
	[District.MARKET,9.2,[Vector2(-1440,-392),Vector2(-1380,-344),Vector2(-1320,-320)]],
	[District.MARKET,9.1,[Vector2(-1449,-226),Vector2(-1384,-201),Vector2(-1344,-242),Vector2(-1320,-320)]],
	[District.RAIL,10.3,[Vector2(-1290,-169),Vector2(-1247,-93),Vector2(-1159,-53),Vector2(-1070,-44),Vector2(-991,-78),Vector2(-898,-180)]],
	[District.RAIL,9.6,[Vector2(-1247,-93),Vector2(-1225,-31),Vector2(-1160,65)]],
	[District.CIVIC,10.1,[Vector2(-1176,-215),Vector2(-1173,-140),Vector2(-1159,-53),Vector2(-1146,17),Vector2(-1160,65)]],
	[District.FINANCIAL,9.6,[Vector2(-909,-318),Vector2(-853,-353),Vector2(-799,-341),Vector2(-746,-278),Vector2(-752,-210),Vector2(-786,-125)]],
	[District.MARKET,9.2,[Vector2(-940,-285),Vector2(-865,-256),Vector2(-814,-242),Vector2(-752,-210)]],
	[District.MARKET,10.0,[Vector2(-799,-341),Vector2(-708,-347),Vector2(-650,-281),Vector2(-642,-164),Vector2(-695,-83),Vector2(-786,-125)]],
	[District.RAIL,8.9,[Vector2(-1070,-44),Vector2(-1006,10),Vector2(-895,39),Vector2(-820,120)]],
	[District.CANAL,9.2,[Vector2(-960,-620),Vector2(-886,-597),Vector2(-801,-562),Vector2(-722,-543),Vector2(-655,-614),Vector2(-580,-638)]],
	[District.CANAL,9.5,[Vector2(-944,-483),Vector2(-891,-460),Vector2(-832,-463),Vector2(-747,-438),Vector2(-652,-403),Vector2(-593,-464),Vector2(-655,-614)]],
	[District.MARKET,8.9,[Vector2(-832,-463),Vector2(-804,-413),Vector2(-799,-341)]],
	[District.RAIL,9.4,[Vector2(-1467,-620),Vector2(-1515,-556),Vector2(-1540,-474),Vector2(-1513,-405),Vector2(-1440,-392)]],
]
const MARINA_STREETS := [
	[District.OCEAN,13.4,[Vector2(1440,500),Vector2(1411,611),Vector2(1429,700),Vector2(1440,800)]],
	[District.OCEAN,12.7,[Vector2(1100,375),Vector2(1115,479),Vector2(1072,565),Vector2(1022,623),Vector2(977,705),Vector2(966,805),Vector2(1011,928),Vector2(1080,1150)]],
	[District.OCEAN,12.8,[Vector2(1100,375),Vector2(1181,406),Vector2(1299,445),Vector2(1440,500)]],
	[District.OCEAN,10.7,[Vector2(1072,565),Vector2(1152,535),Vector2(1227,554),Vector2(1310,602),Vector2(1411,611)]],
	[District.MARINA,13.2,[Vector2(820,800),Vector2(966,805),Vector2(1076,795),Vector2(1178,808),Vector2(1270,802),Vector2(1358,787),Vector2(1440,800)]],
	[District.OCEAN,10.1,[Vector2(1022,623),Vector2(1124,634),Vector2(1199,657),Vector2(1289,708),Vector2(1429,700)]],
	[District.MARINA,10.5,[Vector2(966,805),Vector2(1045,869),Vector2(1127,905),Vector2(1228,950),Vector2(1300,974),Vector2(1380,1020)]],
	[District.MARINA,11.9,[Vector2(1380,1020),Vector2(1297,1060),Vector2(1182,1078),Vector2(1080,1150)]],
	[District.OCEAN,10.6,[Vector2(1227,554),Vector2(1217,605),Vector2(1199,657),Vector2(1178,808),Vector2(1127,905)]],
	[District.OCEAN,10.1,[Vector2(1310,602),Vector2(1289,708),Vector2(1270,802),Vector2(1268,867),Vector2(1300,974)]],
	[District.MARINA,9.6,[Vector2(1076,795),Vector2(1096,737),Vector2(1124,634),Vector2(1152,535)]],
	[District.MARINA,9.6,[Vector2(1045,869),Vector2(1011,928),Vector2(1060,1013),Vector2(1182,1078)]],
	[District.MARINA,9.3,[Vector2(1228,950),Vector2(1219,1020),Vector2(1182,1078)]],
	[District.MARINA,9.3,[Vector2(1358,787),Vector2(1351,886),Vector2(1402,925),Vector2(1380,1020)]],
	[District.OCEAN,9.2,[Vector2(977,705),Vector2(908,697),Vector2(853,733),Vector2(820,800)]],
	[District.OCEAN,9.2,[Vector2(1299,445),Vector2(1261,489),Vector2(1227,554)]],
]
const CIVIC_PLAZA := [
	Vector2(-1219,-368),Vector2(-1158,-369),Vector2(-1143,-358),Vector2(-1139,-309),
	Vector2(-1208,-303),Vector2(-1224,-328)
]
const OLD_MARKET := [
	Vector2(-1431,-294),Vector2(-1398,-292),Vector2(-1376,-264),Vector2(-1391,-223),Vector2(-1429,-237)
]
const PLATFORM := [
	Vector2(-1248,-170),Vector2(-1196,-188),Vector2(-1181,-139),Vector2(-1192,-100),Vector2(-1239,-105)
]
const PROMENADE := [
	Vector2(1088,1088),Vector2(1160,1091),Vector2(1241,1076),Vector2(1347,1037),Vector2(1429,1010),
	Vector2(1439,1029),Vector2(1358,1051),Vector2(1241,1096),Vector2(1163,1109),Vector2(1085,1106)
]
const CANAL_MARKET := [
	Vector2(-315,701),Vector2(-268,706),Vector2(-226,746),Vector2(-257,792),Vector2(-308,778)
]

const WEST_TOWERS := [
	[Vector2(-1167,-506),Vector2(40,38),174.0,.10,1],
	[Vector2(-1132,-505),Vector2(25,27),118.0,.29,5],
	[Vector2(-1190,-483),Vector2(32,34),137.0,.43,4],
	[Vector2(-1124,-551),Vector2(30,27),107.0,.57,3],
	[Vector2(-1204,-560),Vector2(34,40),86.0,-.28,5],
	[Vector2(-1252,-556),Vector2(26,35),108.0,.34,2],
	[Vector2(-1280,-530),Vector2(32,23),79.0,.31,3],
	[Vector2(-1286,-494),Vector2(28,27),89.0,.21,1],
	[Vector2(-1257,-475),Vector2(37,32),121.0,.48,5],
	[Vector2(-1249,-440),Vector2(24,22),94.0,.32,0],
	[Vector2(-1294,-426),Vector2(30,35),67.0,-.18,2],
	[Vector2(-1340,-429),Vector2(25,29),71.0,-.25,4],
	[Vector2(-1373,-475),Vector2(33,26),63.0,.14,3],
	[Vector2(-1398,-523),Vector2(27,30),51.0,.19,1],
	[Vector2(-1314,-590),Vector2(36,31),65.0,-.36,5],
	[Vector2(-1260,-613),Vector2(28,31),60.0,-.35,2],
	[Vector2(-1194,-607),Vector2(29,34),71.0,.54,4],
	[Vector2(-1120,-628),Vector2(32,30),64.0,.32,0],
	[Vector2(-1057,-596),Vector2(36,31),88.0,.19,5],
	[Vector2(-1022,-572),Vector2(35,34),76.0,.12,3],
	[Vector2(-1060,-538),Vector2(35,26),98.0,.63,2],
	[Vector2(-1050,-470),Vector2(31,35),126.0,.62,1],
	[Vector2(-1099,-423),Vector2(34,28),111.0,.40,4],
	[Vector2(-1165,-427),Vector2(35,33),91.0,.17,3],
	[Vector2(-1174,-399),Vector2(30,21),61.0,.32,0],
	[Vector2(-1110,-397),Vector2(30,19),52.0,-.20,2],
	[Vector2(-1065,-369),Vector2(30,26),71.0,.23,5],
	[Vector2(-1005,-406),Vector2(30,34),94.0,.18,2],
	[Vector2(-966,-454),Vector2(33,27),84.0,.54,4],
	[Vector2(-956,-511),Vector2(27,29),68.0,.23,3],
	[Vector2(-920,-551),Vector2(38,33),59.0,.42,0],
	[Vector2(-885,-510),Vector2(34,32),58.0,-.31,1],
	[Vector2(-875,-422),Vector2(28,30),70.0,.49,2],
	[Vector2(-838,-390),Vector2(28,26),62.0,.27,4],
	[Vector2(-791,-313),Vector2(31,28),57.0,.63,3],
	[Vector2(-726,-298),Vector2(37,29),48.0,.11,4],
	[Vector2(-853,-304),Vector2(28,25),63.0,-.37,5],
	[Vector2(-943,-352),Vector2(33,29),72.0,.47,0],
	[Vector2(-979,-254),Vector2(34,29),55.0,.17,2],
	[Vector2(-1014,-311),Vector2(28,25),56.0,.21,4],
	[Vector2(-1091,-328),Vector2(31,31),53.0,.19,0],
	[Vector2(-1047,-240),Vector2(34,30),52.0,.19,1],
	[Vector2(-1160,-258),Vector2(28,31),49.0,-.40,5],
	[Vector2(-1231,-244),Vector2(33,34),48.0,.22,4],
	[Vector2(-1305,-262),Vector2(32,31),62.0,-.24,2],
	[Vector2(-1260,-324),Vector2(25,26),63.0,.36,5],
	[Vector2(-1352,-362),Vector2(27,31),61.0,-.34,0],
	[Vector2(-1383,-300),Vector2(24,32),52.0,.42,4],
	[Vector2(-1409,-387),Vector2(24,29),52.0,.46,1],
	[Vector2(-1466,-502),Vector2(23,28),53.0,-.40,4],
	[Vector2(-1299,-214),Vector2(26,38),39.0,-.39,3],
	[Vector2(-1265,-190),Vector2(26,29),45.0,.42,2],
]
const EAST_TOWERS := [
	[Vector2(1170,691),Vector2(39,37),107.0,.52,1],
	[Vector2(1148,729),Vector2(31,30),91.0,.30,4],
	[Vector2(1096,680),Vector2(29,28),74.0,.14,2],
	[Vector2(1053,714),Vector2(30,26),66.0,-.24,3],
	[Vector2(1043,759),Vector2(31,25),79.0,.43,1],
	[Vector2(1121,766),Vector2(34,31),110.0,-.20,5],
	[Vector2(1164,765),Vector2(25,28),89.0,.27,3],
	[Vector2(1218,692),Vector2(31,28),87.0,.66,2],
	[Vector2(1261,735),Vector2(31,30),95.0,.03,1],
	[Vector2(1225,769),Vector2(27,29),77.0,.54,5],
	[Vector2(1319,741),Vector2(32,32),82.0,.36,0],
	[Vector2(1391,741),Vector2(35,34),91.0,-.25,4],
	[Vector2(1350,662),Vector2(47,32),67.0,-.16,2],
	[Vector2(1359,644),Vector2(32,31),38.0,.16,3],
	[Vector2(1330,572),Vector2(35,37),59.0,.35,1],
	[Vector2(1284,557),Vector2(32,28),64.0,.73,5],
	[Vector2(1253,600),Vector2(37,36),71.0,.47,3],
	[Vector2(1162,580),Vector2(34,30),65.0,-.24,4],
	[Vector2(1197,602),Vector2(26,26),77.0,.48,2],
	[Vector2(1091,591),Vector2(27,29),46.0,-.16,5],
	[Vector2(1144,839),Vector2(29,25),78.0,.52,1],
	[Vector2(1202,864),Vector2(26,32),89.0,.43,3],
	[Vector2(1230,835),Vector2(31,31),91.0,.73,5],
	[Vector2(1312,838),Vector2(32,29),84.0,-.44,4],
	[Vector2(1377,845),Vector2(29,34),93.0,.41,1],
	[Vector2(1415,867),Vector2(32,31),72.0,-.17,5],
	[Vector2(1450,907),Vector2(35,30),75.0,.31,2],
	[Vector2(1384,944),Vector2(33,36),74.0,.23,0],
	[Vector2(1332,922),Vector2(34,31),63.0,.56,4],
	[Vector2(1332,875),Vector2(26,25),70.0,.24,1],
	[Vector2(1406,974),Vector2(34,29),58.0,.91,3],
	[Vector2(1321,1009),Vector2(28,27),47.0,.74,2],
	[Vector2(1264,994),Vector2(27,27),50.0,.18,4],
	[Vector2(1253,916),Vector2(37,36),76.0,.33,1],
	[Vector2(1171,896),Vector2(33,30),62.0,.36,5],
	[Vector2(1039,833),Vector2(32,27),61.0,.22,2],
]

func layout_district_streets() -> void:
	metro_rng.seed = 931145
	for entry in WEST_STREETS+MARINA_STREETS:
		register_city_street(entry[2],entry[1],entry[0])
		flush()

func register_city_street(points: Array,width: float,district: int) -> void:
	var route := smooth_route(points,false)
	add_regional_road(route,width)
	metro_roads.append(route)
	street_groups.append({"path":route,"width":width,"district":district})

func reserve_court(points: PackedVector2Array) -> void:
	var bounds := Rect2(points[0],Vector2.ZERO)
	for p in points:
		bounds = bounds.expand(p)
	reserved_lots.append(bounds.grow(1.0))

func downtown() -> void:
	civic_place()
	public_market(Vector2(-1403,-260),-.29,OLD_MARKET,District.MARKET)
	west_station()
	for i in WEST_TOWERS.size():
		var entry: Array = WEST_TOWERS[i]
		var point: Vector2 = entry[0]
		var dims: Vector2 = entry[1]
		var yaw: float = entry[3]
		var accepted := find_parcel(point,dims,yaw,12.2,i)
		if accepted.is_finite():
			tower_profile(at(accepted),dims,entry[2],yaw,District.FINANCIAL,entry[4])
		if i%6==0:
			flush()
	place_open_shopfronts([
		[Vector2(-1210,-315),.18,District.CIVIC,1],
		[Vector2(-1419,-240),.43,District.MARKET,2],
		[Vector2(-1374,-251),-1.42,District.MARKET,3],
		[Vector2(-1452,-383),.58,District.MARKET,0],
		[Vector2(-1248,-104),1.2,District.RAIL,4],
		[Vector2(-1179,-115),1.32,District.RAIL,1],
		[Vector2(-905,-384),-.62,District.FINANCIAL,3],
		[Vector2(-701,-296),-1.44,District.MARKET,1],
		[Vector2(-754,-522),-.35,District.CANAL,5],
	])
	for ward in [District.MARKET,District.RAIL,District.CIVIC,District.FINANCIAL,District.CANAL]:
		fill_street_group(ward,false)
	flush()

func marina() -> void:
	north_marina_promenade()
	for i in EAST_TOWERS.size():
		var entry: Array = EAST_TOWERS[i]
		var point: Vector2 = entry[0]
		var dimensions: Vector2 = entry[1]
		var turn: float = entry[3]
		var accepted := find_parcel(point,dimensions,turn,14.5,i)
		if accepted.is_finite():
			tower_profile(at(accepted),dimensions,entry[2],turn, District.OCEAN if i%4!=3 else District.MARINA,entry[4])
		if i%5==0:
			flush()
	place_open_shopfronts([
		[Vector2(1114,1035),2.85,District.OCEAN,0],
		[Vector2(1146,1044),2.89,District.OCEAN,3],
		[Vector2(1270,1051),2.43,District.MARINA,1],
		[Vector2(1300,1033),2.51,District.OCEAN,1],
		[Vector2(1354,1005),2.26,District.MARINA,3],
		[Vector2(976,863),.89,District.MARINA,4],
		[Vector2(1052,554),.33,District.OCEAN,2],
		[Vector2(1291,549),.61,District.OCEAN,4],
	])
	fill_street_group(District.OCEAN,true)
	fill_street_group(District.MARINA,true)
	flush()

func civic_place() -> void:
	reserve_court(CIVIC_PLAZA)
	metro_paving_polygon(CIVIC_PLAZA,.116,METRO_PAVERS)
	var p := Vector3(-1178,1.52,-326)
	fountain(p+Vector3(-2,.07,0))
	bank(Vector3(-1157,1.59,-349))
	box_collision(Vector3(-1157,4.35,-352),Vector3(19,5.63,10))
	landmark(p+Vector3(-29,0,-13),"PIAZZA DELLE MAREE",9)
	for pos in [Vector2(-1212,-359),Vector2(-1195,-355),Vector2(-1174,-363),Vector2(-1211,-311),Vector2(-1154,-311)]:
		var tree := at(pos)+Vector3.UP*.13
		flower_box(tree,Vector2(3.55,2.77),0)
		broadleaf(tree+Vector3(2.5,0,.98),1.42)
		bench(tree+Vector3(-2.31,.11,.21))
	for i in 4:
		var pos := Vector3(-1204+i*13,1.53,-369)
		lamp(pos)
		crown_banner(pos+Vector3(1.61,0,1.35))
	record("Piazza triangolare delle Maree",&"struttura",p)
	flush()

func public_market(p: Vector2,angle: float,polygon: PackedVector2Array,district: int) -> void:
	reserve_court(polygon)
	metro_paving_polygon(polygon,.126,METRO_PAVERS)
	var base := at(p)+Vector3.UP*.14
	var frame := Basis(Vector3.UP,angle)
	var t := Transform3D(frame,base)
	var enamel := Color("#365c5d")
	var brass := Color("#bd9057")
	for x in [-9.0,9.0]:
		for z in [-9.0,-2.5,4.0,10.1]:
			box(t*Vector3(x,2.90,z),Vector3(.32,5.80,.36),METRO_DEEP,true,angle)
			# Paint the steel foot, collar and capital without widening the collision.
			box(t*Vector3(x,.13,z),Vector3(.46,.26,.48),METRO_STONE,false,angle)
			box(t*Vector3(x,.42,z),Vector3(.354,.09,.394),brass,false,angle)
			box(t*Vector3(x,5.36,z),Vector3(.46,.18,.47),enamel,false,angle)
		box(t*Vector3(x,5.62,0),Vector3(.46,.93,21.2),METRO_DEEP,false,angle)
	# Match the seven roof panels to the same crown curve as the cross-frames.
	var roof_height := [6.60,6.70,6.77,6.80,6.77,6.70,6.60]
	for i in 7:
		var side := (i-3)*2.65
		var tilt := (i-3)*.10
		piece(cube,t*Vector3(side,roof_height[i],0),Vector3(2.72,.24,21.7),
			METRO_LIGHT if i%3==0 else Color("#7299a0"),frame*Basis(Vector3.BACK,-tilt))
	for z in [-9.0,-2.5,4.0,10.1]:
		for i in 6:
			beam(t*Vector3((i-3)*2.65,roof_height[i]-.16,z),
				t*Vector3((i-2)*2.65,roof_height[i+1]-.16,z),.14,enamel)
		for edge in [-1,1]:
			beam(t*Vector3(edge*9.0,5.61,z),t*Vector3(edge*7.7,6.45,z),.16,enamel)
	# Signs face both real approaches, and the lintels reach the existing posts.
	for edge in [-1,1]:
		var z: float = -9.0 if edge<0 else 10.1
		var facing := angle+PI if edge<0 else angle
		box(t*Vector3(0,5.15,z),Vector3(18.14,.20,.245),enamel,false,angle)
		box(t*Vector3(0,5.64,z),Vector3(11.9,.83,.30),enamel,false,angle)
		box(t*Vector3(0,5.20,z),Vector3(12.1,.10,.35),brass,false,angle)
		beam(t*Vector3(-4.75,5.93,z),t*Vector3(-4.75,6.63,z),.096,METRO_DEEP)
		beam(t*Vector3(4.75,5.93,z),t*Vector3(4.75,6.63,z),.096,METRO_DEEP)
		lettering("MERCATO COPERTO",t*Vector3(0,5.65,z+edge*.174),.58,WHITE,facing)
	market_aisle(t)
	var stall_labels := ["ORTO","FORNO","FIORI","AGRUMI","SPEZIE","PANE"]
	var vendor_names := ["ORTO DEL BORGO","FORNO DEL MERCATO","FIORI DI RIVA","AGRUMI DEL SOLE","SPEZIE DEL PORTO","PANE E PASTA"]
	for x in [-6.4,6.4]:
		for n in 3:
			var spot := t*Vector3(x,.065,-5.7+n*5.7)
			var facing := angle+(PI*.5 if x<0 else -PI*.5)
			var style := n+(0 if x<0 else 3)
			market_stall(spot,facing,district,style,vendor_names[style])
			# Service stock stays outside the counters, never in the walking corridor.
			var palettes := [Color("#8c684e"),Color("#bd9163"),Color("#a27b56")]
			var side := -1.0 if x<0 else 1.0
			box(t*Vector3(x+side*1.21,.32,-5.7+n*5.7+.71),Vector3(.67,.48,.78),palettes[n],false,angle)
			box(t*Vector3(x+side*1.21,.58,-5.7+n*5.7+.71),Vector3(.70,.067,.815),palettes[n].lightened(.20),false,angle)
			if n!=2:
				box(t*Vector3(x+side*1.26,.80,-5.7+n*5.7+.70),Vector3(.49,.39,.59),palettes[2-n],false,angle)
			# Products identify what each stall sells from the aisle; the original retailer name stays on the canopy.
			var badge := Transform3D(Basis(Vector3.UP,facing),spot)
			box(badge*Vector3(-.72,.68,.67),Vector3(1.13,.37,.075),enamel,false,facing)
			lettering(stall_labels[style],badge*Vector3(-.72,.68,.719),.19,WHITE,facing)
	record("Mercato pubblico con corridoio percorribile",&"struttura",base)
	flush()

func market_aisle(t: Transform3D) -> void:
	# Two bays of terracotta and a flush threshold, rendered in the same colour-batched ground mesh.
	# Short quads sample the same terrain as the walking surface; no raised walk or collision is added.
	var tile := Color("#ad8067")
	var mortar := Color("#dbb89a")
	var inset := Color("#546c69")
	for x in [-2.96,2.96]:
		for i in 14:
			var z := -11.2+i*1.61
			market_floor_quad(t,Vector2(x-.28,z),Vector2(x+.28,z+1.57),tile)
			market_floor_quad(t,Vector2(x-.28,z+1.57),Vector2(x+.28,z+1.61),mortar)
		for i in 14:
			var z := -11.2+i*1.61
			var edge: float = x-.37 if x<0 else x+.31
			market_floor_quad(t,Vector2(edge,z),Vector2(edge+.06,z+1.61),inset)
	for z in [-10.32,10.75]:
		for i in 8:
			var x := -3.2+i*.80
			market_floor_quad(t,Vector2(x,z-.24),Vector2(x+.77,z+.24),tile)
		# The center diamond marks each entrance without an obstacle or arrow in the road.
		var corners := PackedVector2Array()
		for q in [Vector2(-.37,z),Vector2(0,z-.36),Vector2(.37,z),Vector2(0,z+.36)]:
			corners.append(planar(t*Vector3(q.x,0,q.y)))
		ground_patch(corners,.183,inset)

func market_floor_quad(t: Transform3D,lo: Vector2,hi: Vector2,color: Color) -> void:
	var points := PackedVector2Array()
	for q in [lo,Vector2(hi.x,lo.y),hi,Vector2(lo.x,hi.y)]:
		points.append(planar(t*Vector3(q.x,0,q.y)))
	ground_patch(points,.169,color)

func market_stall(p: Vector3,yaw: float,district: int,style: int,vendor_name := "") -> void:
	var frame := Basis(Vector3.UP,yaw)
	var t := Transform3D(frame,p)
	var accent: Color = RETAIL_COLORS[(district+style*3)%RETAIL_COLORS.size()]
	box(t*Vector3(0,.60,0),Vector3(3.65,1.15,1.28),WOOD,true,yaw)
	box(t*Vector3(0,1.19,.06),Vector3(3.79,.16,1.42),METRO_LIGHT,false,yaw)
	for x in [-1.66,1.66]:
		box(t*Vector3(x,1.76,-.55),Vector3(.14,1.02,.16),METRO_DEEP,false,yaw)
	awning(t*Vector3(0,2.38,.29),3.94,yaw,accent,true)
	var produce_palette := [Color("#78a750"),Color("#c79761"),Color("#c16f83"),
		Color("#e7a24f"),Color("#b86f4a"),Color("#c9a061")]
	var produce: Color = accent if vendor_name.is_empty() else produce_palette[style%6]
	for j in 5:
		box(t*Vector3((j-2.0)*.62,1.39,.18),Vector3(.54,.24,.68),METRO_BRONZE,false,yaw)
		for k in 3:
			var product := t*Vector3((j-2.0)*.62+(k-1)*.12,1.57,.14+.07*k)
			var tint := produce.lightened(.11*k)
			if not vendor_name.is_empty() and style in [1,5]:
				blob(product,Vector3(.19,.17,.39),tint,yaw+.25*k)
			else:
				blob(product,Vector3(.19,.20,.205),tint,.44*k)
	var name_value := shop_name(district,style) if vendor_name.is_empty() else vendor_name
	lettering(name_value,t*Vector3(0,2.40,1.04),.26,WHITE,yaw)
	shopfronts.append({"name":name_value,"district":district,"position":p})
	record("Banco "+name_value,&"negozio",p)

func west_station() -> void:
	reserve_court(PLATFORM)
	metro_paving_polygon(PLATFORM,.13,METRO_PAVERS)
	var p := at(Vector2(-1216,-142))+Vector3.UP*.12
	station(p,"PACIFIC / TERMINAL")
	for i in 4:
		var origin := p+Vector3(-17.5+i*10.4,.02,16)
		lamp(origin)
		bench(origin+Vector3(.41,.07,-.95))
		if i%2==0:
			bicycle_racks(origin+Vector3(1.88,.03,4.24),0)
	var taxi := p+Vector3(21,.06,-4)
	for k in 3:
		box(taxi+Vector3(-1.32,.012,k*5.8),Vector3(.08,.02,4.34),METRO_LIGHT)
	path([Vector2(-1248,-157),Vector2(-1241,-144),Vector2(-1226,-136),Vector2(-1196,-136),Vector2(-1180,-133)],3.7,METRO_LIGHT)

func north_marina_promenade() -> void:
	metro_paving_polygon(PROMENADE,.148,METRO_PAVERS)
	var curve := [Vector2(1090,1094),Vector2(1180,1090),Vector2(1292,1062),Vector2(1360,1045),Vector2(1430,1017)]
	path(curve,6.7,METRO_LIGHT)
	var rail := smooth_route(curve,false)
	# Reserve the occupied promenade along its curve so shopfronts and
	# adjoining blocks can occupy the triangular space behind it.
	for i in range(0,rail.size(),3):
		reserved_lots.append(Rect2(rail[i]-Vector2(4.5,5.25),Vector2(9.0,10.5)))
	for i in range(1,rail.size(),4):
		var origin := at(rail[i])+Vector3(1.0,.13,2.4)
		if origin.y<.34:
			continue
		palm(origin,1.42)
		bench(origin+Vector3(1.80,.08,1.66),PI)
		if i%3==1:
			cafe_chairs(origin+Vector3(-.69,.06,-4.41),PI*.5,2,PASTELS[(i/4)%4])
		if i%4==1:
			crown_banner(origin+Vector3(3.51,0,3.8))
		if i%5<2:
			var hedge := origin+Vector3(-1.32,.08,4.2)
			flower_box(hedge,Vector2(4.05,1.58),.13)
			bollard(origin+Vector3(1.55,0,-1.47))
	var dock_center := Vector3(1479,-1.15,1144)
	for j in 4:
		var q := dock_center+Vector3(j*18,0,-j*4)
		box(q,Vector3(3.8,.48,46),WOOD,true,-.48)
		for offset in [-1,1]:
			sailboat(q+Vector3(offset*5.2,SEA_LEVEL-q.y,-4+offset*9.5))
		record("Pontile della marina e ormeggi",&"struttura",q)
	for i in 3:
		var p := at(Vector2(1116+i*30,1066+i*2))
		if p.y>.4:
			pavilion(p,1.95,District.MARINA,i)
	flush()

func find_parcel(point: Vector2, dimensions: Vector2, yaw: float, limit: float, salt: int) -> Vector2:
	if city_lot(point,dimensions.x,dimensions.y,yaw):
		return point
	for i in 12:
		var distance := limit*(.39+.61*float(i/4)/2.0)
		var heading := i*TAU/4+salt*.683+float(i/4)*.43
		var attempt := point+Vector2.from_angle(heading)*distance
		if city_lot(attempt,dimensions.x,dimensions.y,yaw):
			return attempt
	return Vector2.INF

func fill_street_group(ward: int,coastal: bool) -> void:
	for street in street_groups:
		if street.district!=ward:
			continue
		var route: PackedVector2Array = street.path
		var width: float = street.width
		var travelled := 0.0
		var next_at := 18.0
		var cluster_index := 0
		for i in range(1,route.size()-1):
			travelled += route[i].distance_to(route[i-1])
			if travelled<next_at or i>route.size()-5:
				continue
			var p := route[i]
			var forward := route[i-1].direction_to(route[i+1])
			var normal := forward.orthogonal()
			for sign_value in [-1,1]:
				var side: Vector2 = normal*sign_value
				var turn := atan2(-side.x,-side.y)
				var lot_width := metro_rng.randf_range(12.4,23.5)
				var lot_depth := metro_rng.randf_range(12.0,20.0)
				var offset := 3.8+metro_rng.randf_range(.8,2.4)
				var center := p+side*(width*.5+lot_depth*.5+offset)+forward*metro_rng.randf_range(-1.9,1.9)
				if not city_lot(center,lot_width,lot_depth,turn):
					if cluster_index%4==0:
						street_corner(p+side*(width*.5+3.45),turn,ward,cluster_index)
					continue
				var h := metro_rng.randi_range(2,5)
				if ward in [District.CIVIC,District.FINANCIAL]:
					h += metro_rng.randi_range(1,2)
				elif ward in [District.RAIL,District.MARINA]:
					h = metro_rng.randi_range(2,5)
				elif coastal and cluster_index%5==1:
					h += 2
				var style := metro_rng.randi_range(0,51)
				var count := maxi(2,floori(lot_width/5.5))
				if cluster_index%3==0:
					count -= 1
				street_building(at(center),Vector2(lot_width,lot_depth),h,turn,ward,style,count)
				frontage_apron(p+side*(width*.5+1.65),center,forward,lot_width*.90)
				if cluster_index%2==0:
					street_corner(p+side*(width*.5+2.36)+forward*2.35,turn,ward,cluster_index+sign_value)
			cluster_index += 1
			next_at = travelled+metro_rng.randf_range(15.3,25.9)
			if cluster_index%5==0:
				flush()
		pavements_for_city(route,width,ward)
		flush()

func flush_city_pavement(points: PackedVector2Array,place: int) -> void:
	if points.size()>1:
		regional_strip(points,3.10,.118,PlaceLanguage.PAVING[place],false)

func pavements_for_city(route: PackedVector2Array,width: float,ward: int) -> void:
	for side in [-1,1]:
		var inner := PackedVector2Array()
		var former := 0
		var distance := 0.0
		for i in range(1,route.size()-1,2):
			var heading := route[i-1].direction_to(route[i+1])
			var normal: Vector2 = side*heading.orthogonal()
			var center := route[i]+normal*(width*.5+1.65)
			var place := PlaceLanguage.kind(ward,center)
			if ground(center)<.84 or is_road_lane(center,.23) or not away_from_road(center,5.25):
				flush_city_pavement(inner,former)
				inner.clear()
				continue
			if place!=former and not inner.is_empty():
				var seam:=inner[-1].lerp(center,.50)
				inner.append(seam)
				flush_city_pavement(inner,former)
				inner=PackedVector2Array([seam])
			former=place
			if not inner.is_empty():
				distance+=inner[-1].distance_to(center)
			inner.append(center)
			# One cross joint in the paving and an inset border match the
			# whole neighborhood. No separate curb blocks drifting apart.
			if distance>=4.2:
				var pos := at(center)
				var turn := atan2(heading.x,heading.y)
				var pigment: Color=PlaceLanguage.EDGE[place]
				box(pos+Vector3.UP*.127,Vector3(2.94,.014,.038),pigment,false,turn)
				var lip := at(center-normal*1.39)
				if not is_road_lane(Vector2(lip.x,lip.z),.14):
					box(lip+Vector3.UP*.136,Vector3(.126,.043,2.1),pigment,false,turn)
				distance=0.0
		flush_city_pavement(inner,former)

func street_corner(p: Vector2,yaw: float,ward: int,index: int) -> void:
	if point_reserved(p,1.1) or not away_from_road(p,7.25) or ground(p)<.88:
		return
	var origin := at(p)+Vector3.UP*.104
	var frame := Basis(Vector3.UP,yaw)
	if index%3==0:
		lamp(origin,yaw+PI*.5)
		var tree := origin+frame*Vector3(2.85,0,1.21)
		var tree_point := Vector2(tree.x,tree.z)
		if not point_reserved(tree_point,1) and away_from_road(tree_point,7.8):
			if ward in [District.OCEAN,District.MARINA,District.CIVIC,District.LIDO]:
				palm(tree,1.02)
			else:
				broadleaf(tree,1.06)
			box(tree-Vector3.UP*.014,Vector3(1.38,.096,1.31),METRO_LEAF,false,yaw)
	if index%5==2:
		bench(origin+frame*Vector3(-1.89,.01,-.32),yaw)
		flower_box(origin+frame*Vector3(.86,.03,.68),Vector2(1.68,1.13),yaw)
	if index%7==3:
		bicycle_racks(origin+frame*Vector3(0,0,.81),yaw)
		var bin := origin+frame*Vector3(2.2,0,.22)
		column(bin+Vector3.UP*.39,.27,.25,.78,METRO_DEEP,10)
		column(bin+Vector3.UP*.78,.29,.26,.12,METRO_DEEP,10)
	if index%11==5 and not lean_rendering:
		var t := Transform3D(frame,origin)
		for x in [-1.6,1.6]:
			box(t*Vector3(x,1.21,-.78),Vector3(.105,2.43,.103),METRO_DEEP,false,yaw)
		box(t*Vector3(0,2.49,-.33),Vector3(3.57,.246,1.54),METRO_DEEP,false,yaw)
		box(t*Vector3(0,1.37,-.76),Vector3(3.08,1.78,.11),Color("#6a828b"),false,yaw)
		bench(t*Vector3(0,.05,-.42),yaw)
		box(t*Vector3(1.19,1.73,-.69),Vector3(.61,.91,.021),Color("#f3dfa9"),false,yaw)
		lettering("BUS",t*Vector3(1.19,2.07,-.66),.14,METRO_DEEP,yaw)
		record("Fermata con seduta e mappa",&"arredo",origin)

func place_open_shopfronts(shops: Array) -> void:
	for entry in shops:
		var point: Vector2 = entry[0]
		var angle: float = entry[1]
		var district: int = entry[2]
		var style: int = entry[3]
		var dimensions := Vector2(11.6,8.8)
		var accepted := find_parcel(point,dimensions,angle,22.0,style+district)
		if accepted.is_finite():
			var p := at(accepted)+Vector3.UP*.02
			open_store(p,angle,district,style,dimensions.x,dimensions.y)
			var frame := Basis(Vector3.UP,angle)
			var a := p+frame*Vector3(0,0,5.04)
			var b := p+frame*Vector3(0,0,8.94)
			var edge := frame*Vector3(4.09,0,0)
			ground_patch(PackedVector2Array([planar(a-edge),planar(a+edge),planar(b+edge),planar(b-edge)]),.137,METRO_PAVERS)
	flush()

func planar(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

func metro_paving_polygon(points: PackedVector2Array,lift: float,color: Color) -> void:
	var triangles := Geometry2D.triangulate_polygon(points)
	if triangles.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in triangles:
		var p := points[i]
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(p.x,ground(p)+lift,p.y))
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/island_paving.gdshader")
	material.set_shader_parameter("finish_library",FINISH_LIBRARY)
	material.set_shader_parameter("finish_detail",SCENERY_DETAIL)
	material.set_shader_parameter("base_color",color)
	material.set_shader_parameter("tile_size",Vector2(1.20,.95))
	material.set_shader_parameter("joints",.24)
	var paving_mesh := surface(st.commit(),material)
	paving_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func bicycle_racks(p: Vector3,yaw: float) -> void:
	var t := Transform3D(Basis(Vector3.UP,yaw),p)
	for i in 3:
		var x := i*.65
		var a := t*Vector3(x,0,-.30)
		var b := t*Vector3(x,.66,-.24)
		var c := t*Vector3(x,.66,.24)
		var d := t*Vector3(x,0,.30)
		beam(a,b,.06,METRO_DEEP)
		beam(b,c,.06,METRO_DEEP)
		beam(c,d,.06,METRO_DEEP)

func pavilion(p: Vector3,yaw: float,district: int,style: int) -> void:
	var color: Color = RETAIL_COLORS[(district+style*2)%RETAIL_COLORS.size()]
	var t := Transform3D(Basis(Vector3.UP,yaw),p)
	for x in [-3.35,3.35]:
		for z in [-2.7,2.7]:
			box(t*Vector3(x,1.61,z),Vector3(.25,3.24,.25),METRO_LIGHT,true,yaw)
	box(t*Vector3(0,3.28,0),Vector3(7.5,.51,6.12),color,false,yaw)
	box(t*Vector3(0,3.58,0),Vector3(6.88,.18,5.81),METRO_LIGHT,false,yaw)
	for x in [-1.8,1.8]:
		bench(t*Vector3(x,.08,-1.7),yaw)
		outdoor_table(t*Vector3(x,.06,1.23),yaw,color)
	var name_value := shop_name(district,style)
	lettering(name_value,t*Vector3(0,3.23,3.10),.41,WHITE,yaw)
	record("Padiglione "+name_value,&"struttura",p)

func layout_local_street(points: Array, mode: int) -> void:
	# Several routes from the previous density pass ran through what is now
	# contiguous urban fabric. The metro alignments replace those routes only.
	var claimed := 0
	for point: Vector2 in points:
		if in_metro(point):
			claimed += 1
	if claimed*2>=points.size():
		return
	super.layout_local_street(points,mode)

func in_metro(p: Vector2) -> bool:
	return ((p-Vector2(-1110,-382))/Vector2(450,344)).length_squared()<1.0 or (
			(p-Vector2(1184,745))/Vector2(365,362)).length_squared()<1.0

func enclosed_block(center: Vector2, axis: Vector2, yaw: float, mode: int) -> void:
	if in_metro(center):
		return
	super.enclosed_block(center,axis,yaw,mode)
